"""Runs a player's Python file against a puzzle's checks and prints the verdict as JSON.

Usage: python3 runner.py spec.json
Works on Python 3.8 and newer, with the standard library only.
"""
import io
import json
import re
import signal
import sys
import time
import tokenize
import traceback


class TooLong(BaseException):
    pass


class TooLoud(BaseException):
    pass


class Out(io.StringIO):
    def write(self, s):
        if self.tell() > 200000:
            raise TooLoud()
        return super().write(s)


COLON = "Lines that start a block (`if`, `else`, `for`, `while`, `def`) end with a colon `:`."
EQUALS = "One `=` stores a value. Two `==` asks whether things are equal."
TIPS = [
    ("TooLong", "", "Your program ran for too long. Is there a loop that never ends?"),
    ("TooLoud", "", "Your program printed far too much. Is there a loop that never ends?"),
    ("IndentationError", "", "Python cares about the spaces at the start of a line. Lines inside a block "
     "(after a line ending in `:`) start with 4 spaces. Other lines start with none."),
    ("TabError", "", "This line mixes tabs and spaces. Use 4 spaces."),
    ("SyntaxError", "EOL while scanning", 'Text needs a quote at both ends: `"like this"`.'),
    ("SyntaxError", "unterminated string", 'Text needs a quote at both ends: `"like this"`.'),
    ("SyntaxError", "never closed", "A bracket was opened but never closed. Count your `(` and `)`."),
    ("SyntaxError", "unexpected EOF", "A bracket was opened but never closed. Count your `(` and `)`."),
    ("SyntaxError", "expected ':'", COLON),
    ("SyntaxError", "Missing parentheses", 'print needs brackets: `print("hi")`.'),
    ("SyntaxError", "Maybe you meant '=='", EQUALS),
    ("SyntaxError", "", "Python could not read this line. Look for a missing `)`, quote or `:` here or on the line above."),
    ("NameError", "", "Python does not know that name. Check the spelling, check it was made on an earlier "
     "line, and remember that text needs quotes."),
    ("TypeError", "can only concatenate str", "You are gluing text to something that is not text. Make it text first: `str(n)`."),
    ("TypeError", "unsupported operand", "Those two things cannot be combined like that. Is one text and the other a number?"),
    ("TypeError", "positional argument", "The function was called with the wrong number of values in the brackets."),
    ("TypeError", "not callable", "Brackets `()` call a function, but that name is not a function."),
    ("TypeError", "not subscriptable", "Square brackets `[]` only work on lists, text and dictionaries."),
    ("TypeError", "not iterable", "A `for` loop needs something to walk through: a list, text or `range(n)`."),
    ("TypeError", "", "A value has the wrong type here, like text where a number is needed."),
    ("ZeroDivisionError", "", "Nothing can be divided by zero."),
    ("IndexError", "", "That position is past the end. The first item is number 0, the last is `len(x) - 1`."),
    ("KeyError", "", "The dictionary has no such key. Check the spelling and the quotes."),
    ("ValueError", "invalid literal for int", "That text is not a whole number, so `int()` cannot convert it."),
    ("ValueError", "", "The value has the right type but cannot be used here."),
    ("AttributeError", "", "That thing has nothing by that name after the dot. Check the spelling."),
    ("RecursionError", "", "The function keeps calling itself and never stops. It needs a case that returns straight away."),
    ("EOFError", "", "`input()` waits for typing, but this puzzle runs by itself. Use the values you were given."),
    ("ModuleNotFoundError", "", "Python has no module by that name. Check the spelling."),
    ("UnboundLocalError", "", "Inside the function this name is used before it is given a value."),
]


def guess(exc):
    """Python 3.9 and older say only "invalid syntax": read the line ourselves."""
    text = (exc.text or "").strip()
    if text.startswith(("if ", "elif ", "else", "for ", "while ", "def ")) and not text.endswith(":"):
        return COLON
    if text.startswith(("if ", "elif ", "while ")) and re.search(r"[^=!<>]=[^=]", text):
        return EQUALS


def explain(exc, path):
    kind = type(exc).__name__
    msg = str(exc)
    line = None
    if isinstance(exc, SyntaxError):
        line, msg = exc.lineno, exc.msg
    else:
        for frame in traceback.extract_tb(exc.__traceback__):
            if frame.filename == path:
                line = frame.lineno
    tip = None
    for name, needle, text in TIPS:
        if name == kind and needle in str(exc):
            tip = text
            break
    if kind == "SyntaxError" and msg == "invalid syntax":
        tip = guess(exc) or tip
    if kind in ("TooLong", "TooLoud"):
        return {"kind": "Stopped", "line": line, "msg": tip, "tip": None}
    return {"kind": kind, "line": line, "msg": msg or kind, "tip": tip}


def lines(text):
    return [part.rstrip() for part in text.strip("\n").split("\n")]


def plain(value):
    if isinstance(value, tuple):
        return [plain(v) for v in value]
    if isinstance(value, list):
        return [plain(v) for v in value]
    if isinstance(value, dict):
        return {k: plain(v) for k, v in value.items()}
    return value


def compare_output(got, want):
    g, w = lines(got), lines(want)
    if g == w:
        return None
    for i in range(max(len(g), len(w))):
        a = g[i] if i < len(g) else None
        b = w[i] if i < len(w) else None
        if a != b:
            where = "line %d: " % (i + 1) if max(len(g), len(w)) > 1 else ""
            note = ""
            if a is None:
                return {"want": where + b, "got": "(nothing: a line is missing)"}
            if b is None:
                return {"want": "(only %d lines)" % len(w), "got": where + a}
            if a.lower() == b.lower():
                note = "  (check the capital letters)"
            elif a.replace(" ", "") == b.replace(" ", ""):
                note = "  (check the spaces)"
            elif "".join(c for c in a if c.isalnum()) == "".join(c for c in b if c.isalnum()):
                note = "  (check the punctuation)"
            return {"want": where + b, "got": a + note}
    return None


def without_comments(src):
    lines = src.splitlines(True)
    for t in tokenize.generate_tokens(io.StringIO(src).readline):
        if t.type == tokenize.COMMENT:
            row, col = t.start
            lines[row - 1] = lines[row - 1][:col] + "\n"
    return "".join(lines)


def check(c, ns, out, src):
    kind = c.get("kind")
    tests = []
    if kind == "stdout":
        diff = compare_output(out, c["want"])
        t = {"ok": diff is None, "say": c.get("say") or "prints the right thing"}
        if diff:
            t.update(diff)
        tests.append(t)
    elif kind == "has":
        wants = c["want"] if isinstance(c["want"], list) else [c["want"]]
        if c.get("say"):
            tests.append({"ok": all(w in out for w in wants), "say": c["say"]})
        else:
            tests += [{"ok": w in out, "say": "prints " + w} for w in wants]
    elif kind == "lines":
        n = len([part for part in out.split("\n") if part.strip()])
        tests.append({"ok": n == c["n"], "say": c.get("say") or "prints %d lines" % c["n"],
                      "want": "%d lines" % c["n"], "got": "%d lines" % n})
    elif kind == "src":
        has, lacks = c.get("has", []), c.get("lacks", [])
        if c.get("say"):  # one line on screen, however many words it looks for
            tests.append({"ok": all(w in src for w in has) and not any(w in src for w in lacks), "say": c["say"]})
        else:
            tests += [{"ok": w in src, "say": "uses " + w.strip()} for w in has]
            tests += [{"ok": w not in src, "say": "does not use " + w.strip()} for w in lacks]
    elif kind == "vars":
        for name in sorted(c["vars"]):
            want = eval(c["vars"][name], {})
            if name not in ns:
                tests.append({"ok": False, "say": name + " exists", "want": name + " = " + repr(want),
                              "got": "no variable called " + name})
            else:
                ok = plain(ns[name]) == plain(want) and type(ns[name]) is type(want)
                tests.append({"ok": ok, "say": "%s is %r" % (name, want) if ok else name, "want": repr(want), "got": repr(ns[name])})
    elif kind in ("expr", "call"):
        for case in c["cases"]:
            expr = "%s(%s)" % (c["fn"], case[0]) if kind == "call" else case[0]
            wants = [eval(w, {}) for w in case[1:]]  # any of them is right, the first is the one shown
            want = wants[0]
            t = {"say": expr, "want": repr(want)}  # a row that failed says the rest below: wanted, got
            if kind == "expr" and len(c["cases"]) == 1 and c.get("say"):
                t["say"] = c["say"]
            printed = sys.stdout.tell()
            if kind == "call" and not callable(ns.get(c["fn"])):
                t.update(ok=False, got="no function called %s. Start it with: def %s(...):" % (c["fn"], c["fn"]))
                tests.append(t)
                break
            try:
                got = eval(expr, ns)
                t.update(ok=any(plain(got) == plain(w) and isinstance(got, bool) == isinstance(w, bool) for w in wants), got=repr(got))
                if t["ok"]:
                    t["say"] = "%s gives %r" % (expr, got)
                elif got is None and want is not None:
                    t["got"] = "None  (did the function `return` its answer?)"
            except TooLong:
                t.update(ok=False, got="it never finished")
                tests.append(t)
                break  # the time is spent: the next case would never end either
            except Exception as exc:  # the player's code may raise anything
                t.update(ok=False, got="%s: %s" % (type(exc).__name__, exc))
            said = sys.stdout.getvalue()[printed:].strip()
            if said and not t["ok"]:
                t["printed"] = said[:200]
            tests.append(t)
        if c.get("say") and all(t["ok"] for t in tests):  # one line for all the cases
            tests = [{"ok": True, "say": c["say"]}]
    return tests


def main():
    spec = json.load(open(sys.argv[1]))
    path = spec["file"]
    src = open(path).read()
    real_out, out = sys.stdout, Out()
    ns = {"__name__": "__main__", "__file__": path}
    result = {"error": None, "tests": []}

    def alarm(*_):
        raise TooLong()

    signal.signal(signal.SIGALRM, alarm)
    sys.stdout = out
    sys.stdin = io.StringIO(spec.get("stdin") or "")
    try:
        signal.setitimer(signal.ITIMER_REAL, spec.get("limit", 4))
        exec(compile(src, path, "exec"), ns)
    except BaseException as exc:  # SystemExit, KeyboardInterrupt and our own stops included
        if not isinstance(exc, SystemExit):
            result["error"] = explain(exc, path)
    finally:
        signal.setitimer(signal.ITIMER_REAL, 0)
    result["out"] = out.getvalue()[:20000]
    if not result["error"]:
        sys.stdout = Out()
        code = without_comments(src)
        try:
            end = time.monotonic() + spec.get("limit", 4)
            for c in spec.get("checks", []):
                # The timer rings once: a check after one that ran out gets a moment of its own.
                signal.setitimer(signal.ITIMER_REAL, max(0.2, end - time.monotonic()))
                result["tests"].extend(check(c, ns, result["out"], code))
        except TooLong:
            result["error"] = explain(TooLong(), path)
        finally:
            signal.setitimer(signal.ITIMER_REAL, 0)
    sys.stdout = real_out
    result["ok"] = not result["error"] and all(t["ok"] for t in result["tests"])
    json.dump(result, real_out)


if __name__ == "__main__":
    main()
