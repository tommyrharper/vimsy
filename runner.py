"""Runs a player's Python file against a puzzle's checks and prints the verdict as JSON.

Usage: python3 runner.py spec.json
Works on Python 3.8 and newer, with the standard library only.
"""
import ast
import io
import json
import os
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
ALIGN = "`else` and `elif` line up with their `if`: as many spaces before them as before the `if`."
EQUALS = "One `=` stores a value. Two `==` asks whether things are equal."
TIPS = [
    ("TooLong", "", "Your program ran for too long. Is there a loop that never ends, or a lock never given back?"),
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
    ("TypeError", "can only concatenate str", "`+` glues two texts or adds two numbers, not one of each. `str(n)` makes a number text, "
     "`int(t)` makes text a number."),
    ("TypeError", "unsupported operand", "Those two things cannot be combined like that. Is one text and the other a number?"),
    ("TypeError", "positional argument", "The function was called with the wrong number of values in the brackets."),
    ("TypeError", "not callable", "Brackets `()` call a function, but that name is not a function."),
    ("TypeError", "not subscriptable", "Square brackets `[]` only work on lists, text and dictionaries."),
    ("TypeError", "keyword argument", EQUALS),
    ("TypeError", "not iterable", "A `for` loop needs something to walk through: a list, text or `range(n)`."),
    ("TypeError", "", "A value has the wrong type here, like text where a number is needed."),
    ("ZeroDivisionError", "", "Nothing can be divided by zero."),
    ("IndexError", "", "That position is past the end. The first item is number 0, the last is `len(x) - 1`."),
    ("KeyError", "", "The dictionary has no such key. Check the spelling and the quotes."),
    ("ValueError", "invalid literal for int", "That text is not a whole number, so `int()` cannot convert it."),
    ("ValueError", "", "The value has the right type but cannot be used here."),
    ("AttributeError", "", "That thing has nothing by that name after the dot. Check the spelling."),
    ("RecursionError", "", "The function keeps calling itself and never stops. It needs a case that returns straight away."),
    ("EOFError", "", "`input()` asked for a line, but none is left. Each `input()` takes one line: "
     "is one too many, or in a loop that does not stop?"),
    ("ModuleNotFoundError", "", "Python has no module by that name. Check the spelling."),
    ("UnboundLocalError", "", "Inside the function this name is used before it is given a value."),
]


def guess(exc):
    """What the line itself gives away. Python 3.9 and older say only "invalid syntax"."""
    text = (exc.text or "").strip()
    if text.startswith("else if "):
        return "Python writes `else if` as one word: `elif`."
    if exc.msg != "invalid syntax":
        return None
    if text.startswith(("if ", "elif ", "else", "for ", "while ", "def ")) and not text.endswith(":"):
        return COLON
    if text.startswith(("if ", "elif ", "while ")) and re.search(r"[^=!<>]=[^=]", text):
        return EQUALS
    if text.startswith(("elif ", "else")):
        return ALIGN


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
    if kind == "SyntaxError":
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


def letters(text):
    return re.sub(r"""[\s.,:;!?'"()]""", "", text)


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
                return {"want": where + (b or "(an empty line)"), "got": "(nothing: a line is missing)"}
            if b is None:
                return {"want": "(only %d lines)" % len(w), "got": where + (a or "(an empty line)")}
            if a.lower() == b.lower():
                note = "  (check the capital letters)"
            elif a.replace(" ", "") == b.replace(" ", ""):
                note = "  (check the spaces)"
            elif letters(a) and letters(a) == letters(b):
                note = "  (check the punctuation)"
            return {"want": where + (b or "(nothing)"), "got": (a or "(nothing)") + note}
    return None


def code_only(src):
    """The source without its comments and docstrings: what they say is not code."""
    lines = src.splitlines(True)
    said, fresh = [], True
    tokens = [t for t in tokenize.generate_tokens(io.StringIO(src).readline) if t.type != tokenize.NL]
    for t, after in zip(tokens, tokens[1:] + tokens[-1:]):
        if t.type == tokenize.COMMENT:
            said.append(t)
        elif t.type == tokenize.STRING and fresh and after.type in (tokenize.NEWLINE, tokenize.COMMENT):
            said.append(t)
        if t.type != tokenize.COMMENT:
            fresh = t.type in (tokenize.NEWLINE, tokenize.INDENT, tokenize.DEDENT)
    for t in reversed(said):
        (top, left), (end, right) = t.start, t.end
        lines[top - 1:end] = [lines[top - 1][:left] + lines[end - 1][right:]]
    return "".join(lines)


def uses(word, src):
    """Is `word` in the source? Spaces do not count; a word that ends in one is a whole word."""
    squeeze = re.compile(r"(?<!\w)[ \t]+|[ \t]+(?!\w)")
    find = re.escape(squeeze.sub("", word))
    return re.search((r"(?<!\w)" if re.match(r"\w", word) else "") + find + (r"(?!\w)" if word[-1] == " " else ""),
                     squeeze.sub("", src)) is not None


def swap(tree, name, value):
    """Gives `value` to the first `name = ...`, the top level before what is inside a block or function."""
    for node in ast.walk(tree):
        if not isinstance(node, (ast.Assign, ast.AnnAssign)):
            continue
        for target in node.targets if isinstance(node, ast.Assign) else [node.target]:
            if getattr(target, "id", None) == name:
                node.value = value
                return True
            if isinstance(target, ast.Tuple) and isinstance(node.value, ast.Tuple):  # a, b = 1, 2
                for i, part in enumerate(target.elts):
                    if getattr(part, "id", None) == name and len(target.elts) == len(node.value.elts):
                        node.value.elts[i] = value
                        return True
    return False


def again(src, path, case):
    """Runs the program once more, with other values and other typing, and compares what it prints."""
    tree = ast.parse(src, path)
    for name, value in case.get("set", {}).items():
        if not swap(tree, name, ast.parse(value, mode="eval").body):
            return {"want": name + " = ...", "got": "no variable called " + name}
    want = " / ".join(lines(case["want"]))
    out, was = Out(), (sys.stdout, sys.stdin)
    sys.stdout, sys.stdin = out, io.StringIO(case.get("stdin") or "")
    try:
        exec(compile(tree, path, "exec"), names(path))
    except SystemExit:
        pass
    except (TooLong, TooLoud):
        return {"want": want, "got": "it never finished"}
    except Exception as exc:  # the player's code may raise anything
        return {"want": want, "got": "%s: %s" % (type(exc).__name__, exc)}
    finally:
        sys.stdout, sys.stdin = was
    if case.get("has") and case["want"] in out.getvalue():
        return None
    said = lines(out.getvalue())
    if case.get("ends"):
        said = said[-len(lines(case["want"])):]
    return compare_output("\n".join(said), case["want"])


def label(case):
    parts = ["%s = %s" % (k, v if len(v) <= 40 else "something else") for k, v in sorted(case.get("set", {}).items())]
    typed = (case.get("stdin") or "").splitlines()
    return "with " + ", ".join(parts) if parts else "with %s typed in" % ", ".join(typed)


def names(path):
    # What `input` asks is not what the program prints.
    return {"__name__": "__main__", "__file__": path, "input": lambda prompt="": input()}


def check(c, ns, out, src, path):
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
            tests.append({"ok": all(uses(w, src) for w in has) and not any(uses(w, src) for w in lacks), "say": c["say"]})
        else:
            tests += [{"ok": uses(w, src), "say": "uses " + w.strip()} for w in has]
            tests += [{"ok": not uses(w, src), "say": "does not use " + w.strip()} for w in lacks]
    elif kind == "vars":
        for name in sorted(c["vars"]):
            want = eval(c["vars"][name], {})
            if name not in ns:
                tests.append({"ok": False, "say": name + " exists", "want": name + " = " + repr(want),
                              "got": "no variable called " + name})
            else:
                ok = plain(ns[name]) == plain(want) and type(ns[name]) is type(want)
                tests.append({"ok": ok, "say": "%s is %r" % (name, want) if ok else name, "want": repr(want), "got": repr(ns[name])})
    elif kind == "again":
        for case in c["cases"]:
            diff = again(src, path, case)
            tests.append(dict({"ok": diff is None, "say": label(case)}, **(diff or {})))
        if c.get("say") and all(t["ok"] for t in tests):
            tests = [{"ok": True, "say": c["say"]}]
    elif kind == "calls":
        count, real = [], ns.get(c["fn"])

        def counted(*args, **named):
            count.append(1)
            return real(*args, **named)

        ns[c["fn"]] = counted
        try:
            eval(c["run"], ns)
        except (TooLong, TooLoud, Exception):  # the player's code may raise anything
            count = []
        finally:
            ns[c["fn"]] = real
        tests.append({"ok": len(count) >= c.get("least", 1), "say": c["say"]})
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
                elif got is None and want is not None and not uses("return None", src):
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
    ns = names(path)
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
        code = code_only(src)
        try:
            end = time.monotonic() + spec.get("limit", 4)
            for c in spec.get("checks", []):
                # The timer rings once: a check after one that ran out gets a moment of its own.
                signal.setitimer(signal.ITIMER_REAL, max(0.2, end - time.monotonic()))
                result["tests"].extend(check(c, ns, result["out"], code, path))
        except TooLong:
            result["error"] = explain(TooLong(), path)
        finally:
            signal.setitimer(signal.ITIMER_REAL, 0)
    sys.stdout = real_out
    result["ok"] = not result["error"] and all(t["ok"] for t in result["tests"])
    json.dump(result, real_out)
    real_out.flush()
    os._exit(0)  # a thread the player left waiting would keep Python here for ever


if __name__ == "__main__":
    main()
