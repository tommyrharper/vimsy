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

r = run("print(nmae)\n", [])
assert not r["ok"] and r["error"], r
r = run('print("a" + 1)\n', [])
assert "str(n)" in json.dumps(r["error"]), r
r = run("for i in range(3)\n    print(i)\n", [])
assert "colon" in json.dumps(r["error"]), r
r = run("n = 3\nif n = 3:\n    print(n)\n", [])
assert "Two `==`" in json.dumps(r["error"]), r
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
