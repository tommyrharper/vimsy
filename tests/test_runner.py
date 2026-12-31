"""The Python puzzle runner: verdicts, tips and limits. Run: python3 tests/test_runner.py"""
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def run(src, checks, **spec):
    with tempfile.TemporaryDirectory() as d:
        path = os.path.join(d, "play.py")
        open(path, "w").write(src)
        spec.update(file=path, checks=checks)
        json.dump(spec, open(os.path.join(d, "spec.json"), "w"))
        out = subprocess.run([sys.executable, os.path.join(ROOT, "runner.py"), os.path.join(d, "spec.json")],
                             capture_output=True, text=True, timeout=30)
        assert out.returncode == 0, out.stderr
        return json.loads(out.stdout)


r = run('print("Hello")\n', [{"kind": "stdout", "want": "Hello"}])
assert r["ok"] and r["out"] == "Hello\n", r

r = run('print("hello")\n', [{"kind": "stdout", "want": "Hello"}])
assert not r["ok"] and "capital" in r["tests"][0]["got"], r

for got, want, note in (("1", "-1", ""), ("## ##", "####", "spaces"), ("#  ##", "###   #", ""), ("Hi Bo", "Hi, Bo!", "punctuation")):
    r = run("print(%r)\n" % got, [{"kind": "stdout", "want": want}])
    assert not r["ok"] and (note in r["tests"][0]["got"] if note else "check" not in r["tests"][0]["got"]), r
r = run('print("a")\n', [{"kind": "stdout", "want": "a\nb"}])
assert not r["ok"] and "missing" in r["tests"][0]["got"], r

# A named check is one line on screen, however many words it looks for.
r = run("for i in range(3):\n    print(i)\n", [{"kind": "src", "has": ["for ", "range"], "lacks": ["while"], "say": "uses a loop"}])
assert r["ok"] and [t["say"] for t in r["tests"]] == ["uses a loop"], r
r = run("print(0)\n", [{"kind": "src", "has": ["for ", "range"], "say": "uses a loop"}])
assert not r["ok"] and len(r["tests"]) == 1, r
r = run("print(0)\n", [{"kind": "src", "has": ["for ", "range"]}])
assert [t["say"] for t in r["tests"]] == ["uses for", "uses range"], r
# What a comment says is not code. A `#` in a string is no comment.
for code, ok in (("# for\nprint(0)  # range\n", False), ("s = '#'; [print(i) for i in range(3)]\n", True)):
    assert run(code, [{"kind": "src", "has": ["for ", "range"]}])["ok"] is ok, code
    assert run(code, [{"kind": "src", "lacks": ["for ", "range"]}])["ok"] is not ok, code
# Nor is a docstring, but a text the program uses is.
DOC = '"""for range"""\ndef f():\n    """for\n    range"""  # why\n    return 1\n'
assert run(DOC, [{"kind": "src", "lacks": ["for ", "range"], "has": ["return 1"]}])["ok"]
assert not run('s = """for"""\n', [{"kind": "src", "lacks": ["for "]}])["ok"]
# Spaces do not count, and a word is not found inside another.
for code, word, ok in (("x = int (3)", "int(", True), ("x = pow( 2,3 )", "pow(2, 3)", True), ("if(1): pass", "if ", True),
                       ("elif_ = 1", "if ", False), ("to_bin(3)", "bin(", False), ("iffy = 1", "if ", False), ("x = 128", "28", False)):
    assert run("def to_bin(n): pass\n" + code + "\n", [{"kind": "src", "has": [word]}])["ok"] is ok, code
r = run('print("a b")\n', [{"kind": "has", "want": ["a", "b"], "say": "prints both"}])
assert r["ok"] and len(r["tests"]) == 1, r
r = run('print("a")\n', [{"kind": "has", "want": ["a", "b"]}])
assert [t["ok"] for t in r["tests"]] == [True, False], r

r = run("n = 3\nname = 'Ada'\n", [{"kind": "vars", "vars": {"n": "3", "name": "'Ada'"}}])
assert r["ok"], r
r = run("n = '3'\n", [{"kind": "vars", "vars": {"n": "3"}}])
assert not r["ok"], r
r = run("x = 1\n", [{"kind": "vars", "vars": {"n": "3"}}])
assert "no variable called n" in r["tests"][0]["got"], r

r = run("def double(n):\n    return n * 2\n", [{"kind": "call", "fn": "double", "cases": [["2", "4"], ["0", "0"]]}])
assert r["ok"] and len(r["tests"]) == 2, r
for body, says in (("n * 2", ["doubles any number"]), ("4", ["double(2) gives 4", "double(0)"])):  # named: one line, or the cases
    r = run("def double(n):\n    return %s\n" % body, [{"kind": "call", "fn": "double", "cases": [["2", "4"], ["0", "0"]], "say": "doubles any number"}])
    assert [t["say"] for t in r["tests"]] == says, r
# Any of several right answers will do, and the first is the one shown.
for body, ok in (("[1, 2]", True), ("[2, 1]", True), ("[1]", False)):
    r = run("def f():\n    return %s\n" % body, [{"kind": "call", "fn": "f", "cases": [["", "[1, 2]", "[2, 1]"]]}])
    assert r["ok"] is ok and r["tests"][0]["want"] == "[1, 2]", r
r = run("x = 1\n", [{"kind": "expr", "cases": [["x", "2"]], "say": "x is two"}])
assert not r["ok"] and r["tests"][0]["say"] == "x is two", r
r = run("def double(n):\n    print(n * 2)\n", [{"kind": "call", "fn": "double", "cases": [["2", "4"]]}])
assert not r["ok"] and "return" in r["tests"][0]["got"], r
# What the function printed on the way is shown with the case that failed, not as the program's own output.
assert r["tests"][0]["say"] == "double(2)" and r["tests"][0]["printed"] == "4" and r["out"] == "", r
r = run("x = 1\n", [{"kind": "call", "fn": "double", "cases": [["2", "4"], ["3", "6"]]}])
assert not r["ok"] and len(r["tests"]) == 1 and "def double" in r["tests"][0]["got"], r
r = run("def f(n):\n    return 1 / n\n", [{"kind": "call", "fn": "f", "cases": [["0", "1"]]}])
assert "ZeroDivisionError" in r["tests"][0]["got"], r

r = run("print(input())\n", [{"kind": "stdout", "want": "tide"}], stdin="tide\n")
assert r["ok"], r

r = run('print(input("Name? "))\n', [{"kind": "stdout", "want": "Ada"}], stdin="Ada\n")
assert r["ok"], r

# The program once more, with other values and other typing.
AGAIN = [{"kind": "again", "cases": [{"set": {"n": "3"}, "want": "big\n"}, {"set": {"n": "2"}, "want": ""}]}]
r = run("n = 9\nif n > 2:\n    print('big')\n", AGAIN)
assert r["ok"] and [t["say"] for t in r["tests"]] == ["with n = 3", "with n = 2"] and r["out"] == "big\n", r
r = run("n = 9\nif n >= 2:\n    print('big')\n", AGAIN)
assert [t["ok"] for t in r["tests"]] == [True, False], r
assert r["tests"][1]["want"] == "(nothing)" and r["tests"][1]["got"] == "big", r
r = run("n = 9\nprint('hm')\nprint()\nprint(n)\n", [{"kind": "again", "cases": [{"set": {"n": "3"}, "want": "3", "ends": True}, {"set": {"n": "3"}, "want": "4", "ends": True}]}])
assert [t["ok"] for t in r["tests"]] == [True, False] and r["tests"][1]["got"] == "3", r
r = run("n = 9\nprint('hm')\nprint(n)\nprint('ha')\n", [{"kind": "again", "cases": [{"set": {"n": "3"}, "want": "3\nha", "has": True}, {"set": {"n": "3"}, "want": "4", "has": True}]}])
assert [t["ok"] for t in r["tests"]] == [True, False], r
# The first `n = ...`, wherever it is: beside another, in a function, but the top level goes first.
for src in ("m, n = 1, 9\nif n > 2:\n    print('big')\n",
            "def main():\n    n = 9\n    if n > 2:\n        print('big')\nmain()\n",
            "def f():\n    n = 0\n    return n\nn = 9\nif n > 2:\n    print('big')\n"):
    r = run(src, AGAIN)
    assert r["ok"], r
r = run("print(input())\n", [{"kind": "again", "cases": [{"stdin": "oak: 3 nuts\nelm\n", "want": "oak: 3 nuts"}]}], stdin="b\n")
assert r["tests"][0]["say"] == "with oak: 3 nuts, elm typed in", r
r = run("print('big')\n", AGAIN)
assert not r["ok"] and "no variable called n" in r["tests"][0]["got"], r
r = run("n = [\n    1,\n    2,\n]\nprint(1 / len(n))\n", [{"kind": "again", "cases": [{"set": {"n": "[]"}, "want": "x"}]}])
assert "ZeroDivisionError" in r["tests"][0]["got"], r
r = run("print(input())\n", [{"kind": "again", "say": "echoes", "cases": [{"stdin": "a\n", "want": "a"}]}], stdin="b\n")
assert r["ok"] and [t["say"] for t in r["tests"]] == ["echoes"], r

FACT = "def f(n):\n    return %s\n"
for body, ok in (("n and f(n - 1)", True), ("0", False), ("1 / 0", False)):
    assert run(FACT % body, [{"kind": "calls", "fn": "f", "run": "f(2)", "least": 3, "say": "calls itself"}])["ok"] is ok, body

r = run("print(nmae)\n", [])
assert not r["ok"] and r["error"], r
r = run('print("a" + 1)\n', [])
assert "str(n)" in json.dumps(r["error"]), r
r = run("for i in range(3)\n    print(i)\n", [])
assert "colon" in json.dumps(r["error"]), r
r = run("n = 3\nif n = 3:\n    print(n)\n", [])
assert "Two `==`" in json.dumps(r["error"]), r
r = run("n = 3\nprint(n = 3)\n", [])
assert "Two `==`" in json.dumps(r["error"]), r
r = run("if 0:\n    pass\nelse if 1:\n    pass\n", [])
assert "`elif`" in json.dumps(r["error"]), r
r = run("if 0:\n    pass\n    else:\n    pass\n", [])
assert "line up" in json.dumps(r["error"]), r
r = run("import threading\nk = threading.Lock()\nk.acquire()\nt = threading.Thread(target=k.acquire)\nt.start()\nt.join()\n", [], limit=0.3)
assert "lock" in json.dumps(r["error"]), r
r = run("while True:\n    pass\n", [], limit=0.3)
assert "too long" in json.dumps(r["error"]), r
# A function that never ends is stopped once, not once per case and check.
r = run("def f(n):\n    while True:\n        pass\n", [{"kind": "call", "fn": "f", "cases": [["1", "1"], ["2", "2"]]},
                                                          {"kind": "call", "fn": "f", "cases": [["3", "3"]]}], limit=0.3)
assert not r["ok"] and [t["got"] for t in r["tests"]] == ["it never finished"] * 2, r

r = run('while True:\n    print("x" * 1000)\n', [], limit=3)
assert "too much" in json.dumps(r["error"]), r
r = run("import sys\nsys.exit(0)\n", [])
assert r["ok"], r

print("ok   runner")
