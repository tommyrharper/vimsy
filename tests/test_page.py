"""python3 tests/test_page.py [--shots DIR]: the server's pages in a real browser, as a visitor, a player, a guest and the keeper.

Needs uv (for playwright) and a Chromium: the one on PATH, or playwright's own.
With --shots, every screen is also saved at phone and desktop width.
"""

from __future__ import annotations

import json
import os
import shutil
import sys
import tempfile
import threading
import urllib.error
import urllib.request
from pathlib import Path

try:
    from playwright.sync_api import Page, expect, sync_playwright
except ImportError:
    os.execvp("uv", ["uv", "run", "--no-project", "--with", "playwright", "python", *sys.argv])

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "server"))
import server as S  # noqa: E402

SIZES = {"phone": (390, 844), "desktop": (1280, 900)}
SHOTS = Path(sys.argv[sys.argv.index("--shots") + 1]) if "--shots" in sys.argv else None


def call(url: str, path: str, token: str = "", body: dict | None = None) -> dict:
    headers = {"Authorization": f"Bearer {token}"} if token else {}
    data = None if body is None else json.dumps(body).encode()
    with urllib.request.urlopen(urllib.request.Request(url + path, data, headers), timeout=10) as r:
        return json.loads(r.read())


def start(state: Path, **kw: str) -> tuple[S.App, str]:
    app = S.App(state, **kw)
    server = S.serve(app, "127.0.0.1", 0)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return app, "http://127.0.0.1:%d" % server.server_address[1]


def news(page: Page) -> None:
    """Have the page look for news now, as it does when its tab comes back to the front."""
    page.evaluate("document.dispatchEvent(new Event('visibilitychange'))")


def played(c: dict, zones: int, name: str, xp: int, pets: int, room: str = "") -> dict:
    """A game's state some way into the course: the last of its zones half done."""
    done, gems = {}, []
    for i, z in enumerate(c["zones"][:zones]):
        last = i == zones - 1
        for j, ch in enumerate(z["challenges"]):
            if not last or j < max(1, len(z["challenges"]) // 2):
                done[ch["id"]] = 1 + (i + 2 * j) % 3
        gems += [g["id"] for g in c["gems"] if g["zone"] == z["id"]][: 4 if last else None]
    return {
        "v": "0.4.0",
        "name": name,
        "xp": xp,
        "done": done,
        "gems": gems,
        "pets": [p["id"] for p in c["pets"][:pets]],
        "badges": [b["id"] for b in c["badges"][: zones * 2]],
        "pet": c["pets"][pets - 1]["id"] if pets else "",
        "streak": 4,
        "best": 4,
        "room": room or c["zones"][zones - 1]["id"] + ".start",
        "secs": 4000,
    }


class Screens:
    def __init__(self, browser):
        self.browser, self.errors = browser, []

    def open(self, url: str, size: str = "phone", **kw) -> Page:
        w, h = SIZES[size]
        ctx = self.browser.new_context(
            viewport={"width": w, "height": h},
            device_scale_factor=2,
            is_mobile=size == "phone",
            has_touch=size == "phone",
            accept_downloads=True,
            permissions=["clipboard-read", "clipboard-write"],
            **kw,
        )
        page = ctx.new_page()
        page.on("pageerror", lambda e: self.errors.append(str(e)))
        refused = "Failed to load resource"  # the browser's own word on an answer the test made fail
        page.on("console", lambda m: self.errors.append(m.text) if m.type == "error" and not m.text.startswith(refused) else None)
        page.goto(url)
        return page

    def fits(self, page: Page, name: str) -> None:
        """Nothing runs off the side, at either width; and a picture of it when asked."""
        for size, (w, h) in SIZES.items():
            page.set_viewport_size({"width": w, "height": h})
            page.wait_for_timeout(150)
            page.evaluate("document.querySelectorAll('img').forEach(i => (i.loading = 'eager'))")
            over = page.evaluate(
                "() => [...document.querySelectorAll('main *')].filter(e => e.getBoundingClientRect().right > innerWidth + 1 && !e.closest('.cmd, .shot'))"
                ".map(e => e.tagName + '.' + e.className)"
            )
            assert not over, (name, size, over)
            assert page.evaluate("() => document.documentElement.scrollWidth <= innerWidth"), (name, size)
            if SHOTS:
                SHOTS.mkdir(parents=True, exist_ok=True)
                page.screenshot(path=str(SHOTS / f"{name}-{size}.png"), full_page=True)


WALK = "5l 5l 2k 3l k j 4l 2j j h j 7h 3j 9h 17l 3l"  # past all five shards and the pet to the goal


def visitor(s: Screens, app: S.App, url: str) -> None:
    """The front page: a world to try, the line to paste, the scoreboard."""
    page = s.open(url + "/", "desktop")
    line = f"curl -fsSL {url}/i | sh"
    expect(page.locator("#line")).to_have_text(line)
    expect(page.locator(".phone")).to_be_hidden()
    page.locator("#play").get_by_role("button", name="Copy").click()
    assert page.evaluate("navigator.clipboard.readText()") == line
    expect(page.locator(".board .free")).to_have_count(5)
    s.fits(page, "site-new")

    page.set_viewport_size(dict(zip(("width", "height"), SIZES["desktop"], strict=True)))
    said, found = page.locator("#say"), page.locator("#found")
    expect(said).to_contain_text("Press l to walk right")
    page.locator("h1").click()  # the keys work wherever the page was clicked
    page.keyboard.press("h")
    page.keyboard.press("h")
    expect(said).to_contain_text("Bonk")
    page.keyboard.type("l")
    for n, keys in enumerate(WALK.split()):
        page.keyboard.type(keys)
        if n == 0:
            expect(found).to_have_text("◆ 1 / 5")
    expect(found).to_have_text("◆ 5 / 5")
    won = page.locator(".won")
    expect(won).to_contain_text("Perfect!")
    expect(won.locator(".stars")).to_have_text("★★★")
    s.fits(page, "site-won")
    won.get_by_role("button", name="Copy the line").click()
    assert page.evaluate("navigator.clipboard.readText()") == line
    won.get_by_role("button", name="Again").click()
    expect(won).to_have_count(0)
    expect(found).to_have_text("◆ 0 / 5")

    # who plays shows up, best first, with nothing of who stays off it
    names = ["Ada", "Grace", "Linus", "Katherine", "Margaret", "Dennis", "<b>Bobby</b>"]
    for i, name in enumerate(names):
        token = call(url, "/api/v1/join", body={"public": True})["token"]
        call(url, "/api/v1/sync", token, played(app.content, 3, name, 900 - 100 * i, 1))
    call(url, "/api/v1/sync", call(url, "/api/v1/join", body={"label": "someone.example"})["token"], played(app.content, 3, "Shy", 950, 1))
    news(page)
    rows = page.locator(".board li")
    expect(rows).to_have_count(5)
    expect(rows.first).to_contain_text("Ada")
    page.get_by_role("button", name="More").click()
    expect(rows).to_have_count(7)
    expect(rows.last.locator(".name")).to_have_text("bBobbyb")  # a name is text, and holds no markup
    expect(page.locator(".board")).not_to_contain_text("Shy")
    s.fits(page, "site")
    broken = page.evaluate("[...document.images].filter(i => !i.complete || !i.naturalWidth).map(i => i.src)")
    assert not broken, broken
    page.context.close()

    page = s.open(url + "/")  # a phone: keys to tap
    expect(page.locator(".phone")).to_contain_text("On a computer, open 127.0.0.1")
    for _ in range(5):
        page.get_by_role("button", name="l, right").tap()
    expect(page.locator("#found")).to_have_text("◆ 1 / 5")
    page.context.close()


def player(s: Screens, app: S.App, url: str) -> None:
    c = app.content
    dan = app.add("Dan", invited=True)
    page = s.open(url + "/me#key=" + dan["token"], "desktop")
    expect(page.locator("#play .cmd")).to_have_text(f"curl -fsSL {url}/i | sh -s -- {dan['token']}")
    assert "key" not in page.url  # the key leaves the address
    for part in ("#hero", "#chest"):  # not played yet
        expect(page.locator(part)).to_be_hidden()
    s.fits(page, "player-new")

    call(url, "/api/v1/sync", dan["token"], played(c, 1, "Dan", 400, 2))
    news(page)
    expect(page.locator("#hero h1")).to_have_text("Dan")
    expect(page.locator("#hero .rank")).to_have_text("Lv 4 " + c["titles"][3])
    expect(page.locator("#hero .bar .on")).to_have_count(24 * (400 - 360) // (600 - 360))
    expect(page.locator(".board .me")).to_contain_text("Dan")
    expect(page.locator(".board .me")).to_contain_text("private")
    expect(page.locator(".map li").first.locator(".at")).to_be_visible()
    expect(page.locator("#play")).to_contain_text("In Terminal, type vimsy")
    expect(page.locator("#play .cmd")).to_be_hidden()  # folded away under New computer

    # cards turn, tiles speak
    card = page.locator(".card").first
    card.click()
    expect(card).to_have_class("card flip")
    pet = page.locator(".byte.have").first
    pet.click()
    expect(pet.locator(".say")).to_be_visible()
    expect(pet).to_have_attribute("aria-expanded", "true")
    shy = page.locator(".byte:not(.have)").first
    expect(shy).to_contain_text("???")
    shy.click()
    expect(shy.locator(".say")).to_be_visible()
    shy.click()
    expect(shy.locator(".say")).to_be_hidden()
    badge = page.locator(".badge.have").first
    badge.click()
    expect(badge.locator(".say")).to_be_visible()
    page.locator("#play summary").click()
    expect(page.locator("#play .cmd")).to_be_visible()

    # news arrives: only what changed is redrawn
    call(url, "/api/v1/sync", dan["token"], played(c, 1, "Dan", 590, 3))
    news(page)
    expect(page.locator("#hero .xp")).to_have_text("590 / 600 xp")
    expect(card).to_have_class("card flip")
    expect(pet.locator(".say")).to_be_visible()
    expect(badge.locator(".say")).to_be_visible()
    expect(page.locator("#play .cmd")).to_be_visible()

    # the deck comes as a file
    with page.expect_download() as got:
        page.get_by_role("link", name="Anki deck").click()
    assert got.value.suggested_filename == "vimsy.apkg"
    assert Path(got.value.path()).read_bytes()[:2] == b"PK"

    # the server goes quiet: the page stays, and says so only by its cursor
    quiet = lambda r: r.abort()
    page.route("**/api/v1/view", quiet)
    news(page)
    expect(page.locator("#tag")).to_have_class("tag off")
    expect(page.locator("#hero h1")).to_have_text("Dan")
    page.unroute("**/api/v1/view", quiet)
    page.reload()  # the key is kept for the next visit
    expect(page.locator("#hero h1")).to_have_text("Dan")
    expect(page.locator("#tag")).to_have_class("tag")
    s.fits(page, "player")
    page.context.close()

    page = s.open(url + "/me")
    expect(page.locator(".note")).to_contain_text("Your page opens from inside the game")
    s.fits(page, "player-locked")
    page.context.close()


def keeper(s: Screens, app: S.App, url: str) -> None:
    page = s.open(url + "/admin#key=" + app.key, "desktop")
    row = lambda name: page.locator(".who li", has_text=name)
    one = lambda label: next(p for p in app.players.values() if p["label"] == label)
    saved = lambda what: page.wait_for_function("() => !sending") and what()
    chip = lambda name: page.locator(".chips").get_by_role("button", name=name)
    expect(row("you")).to_be_visible()
    assert "key" not in page.url
    before = len(app.players)
    expect(page.locator("#players .tally")).to_have_text(str(before))

    # add a player: there at once, their line below, and the field is ready for the next
    name = page.get_by_placeholder("Name")
    name.fill("Robin")
    page.locator("#let").click()
    name.press("Enter")
    expect(row("Robin")).to_contain_text("Not started")
    expect(name).to_have_value("")
    assert saved(lambda: one("Robin")["lighthouse"] and one("Robin")["invited"] and not one("Robin")["public"])
    line = f"curl -fsSL {url}/i | sh -s -- {one('Robin')['token']}"
    expect(page.locator(".fresh .cmd")).to_have_text(line)
    row("Robin").get_by_role("button", name="Copy install").click()
    assert page.evaluate("navigator.clipboard.readText()") == line
    expect(row("Robin").get_by_role("button", name="Copied")).to_be_visible()
    row("Robin").get_by_role("button", name="Copy link").click()
    assert page.evaluate("navigator.clipboard.readText()") == f"vimsy lighthouse {url} {one('Robin')['token']}"

    # a refusal is said, and what was shown too early goes
    refuse = lambda r: r.fulfill(status=409, content_type="application/json", body='{"error": "The game is full."}')
    page.route("**/admin/api/players", refuse)
    name.fill("Zed")
    page.get_by_role("button", name="Add").click()
    expect(page.locator(".error")).to_have_text("The game is full.")
    expect(row("Zed")).to_have_count(0)
    page.unroute("**/admin/api/players", refuse)

    # visitors came by themselves: off the scoreboard with one press, to the Lighthouse only after a question
    chip("Visitors").click()
    expect(page.locator(".who li")).to_have_count(8)
    assert page.url.endswith("/admin#visitors")
    ada = next(p for p in app.players.values() if (p["state"] or {}).get("name") == "Ada")
    row("Ada").get_by_role("switch", name="Scoreboard").click()
    assert saved(lambda: not ada["public"])
    light = row("Ada").get_by_role("switch", name="Lighthouse")
    page.once("dialog", lambda d: d.dismiss())
    light.click()
    expect(light).not_to_be_checked()
    assert not ada["lighthouse"]
    page.once("dialog", lambda d: d.accept())
    light.click()
    expect(row("Ada")).to_have_count(0)  # a friend now
    assert saved(lambda: ada["lighthouse"] and ada["invited"] and ada["user"] == "ada")

    # removing takes two presses, and the first one wears off
    grace = row("Grace")
    grace.get_by_role("button", name="Remove").click()
    expect(grace.get_by_role("button", name="Sure?")).to_be_visible()
    expect(grace.get_by_role("button", name="Remove")).to_be_visible(timeout=5000)
    assert len(app.players) == before + 1
    grace.get_by_role("button", name="Remove").click()
    grace.get_by_role("button", name="Sure?").click()
    expect(grace).to_have_count(0)
    assert saved(lambda: len(app.players) == before)

    # finding and sorting; news takes nothing out of hand
    page.get_by_label("Sort").select_option("name")
    expect(page.locator(".who li").first).to_contain_text("<b>Bobby</b>")
    find = page.get_by_label("Find a player")
    find.fill("lin")
    expect(page.locator(".who li")).to_have_count(1)
    call(url, "/api/v1/sync", ada["token"], played(app.content, 4, "Ada", 1200, 3))
    news(page)
    chip("Friends").click()
    find.fill("ad")
    expect(row("Ada")).to_contain_text("1200 xp")
    news(page)
    expect(find).to_have_value("ad")
    expect(find).to_be_focused()
    find.fill("nobody at all")
    expect(page.locator(".none")).to_be_visible()
    find.fill("")
    chip("All").click()
    s.fits(page, "admin")

    # the door shuts and opens
    door = page.get_by_role("switch", name="New visitors")
    door.click()
    try:
        saved(lambda: call(url, "/api/v1/join", body={"public": True}))
        raise AssertionError("joined through a shut door")
    except urllib.error.HTTPError as e:
        assert e.code == 403
    door.click()
    assert saved(lambda: call(url, "/api/v1/join", body={"public": True}))
    news(page)
    expect(page.locator("#players .tally")).to_have_text(str(before + 1))

    # a crowd goes at once, out of a narrowed list only
    expect(page.locator(".after button")).to_have_count(0)
    chip("Visitors").click()
    page.get_by_role("button", name="Remove these").click()
    page.locator(".after").get_by_role("button", name="Sure?").click()
    expect(page.locator(".none")).to_be_visible()
    assert saved(lambda: all(p["invited"] for p in app.players.values()))

    # what the game teaches, at an address of its own
    page.get_by_role("button", name="Curriculum").click()
    assert page.url.endswith("/admin#curriculum")
    page.reload()
    zones = app.content["zones"]
    expect(page.locator("#course .zone")).to_have_count(sum(not z.get("island") for z in zones))
    expect(page.locator("#isles .zone")).to_have_count(sum(bool(z.get("island")) for z in zones))
    expect(page.locator("#players")).to_be_hidden()
    s.fits(page, "curriculum")
    river = page.locator(".zone", has_text="Word River")
    river.locator("summary").click()
    expect(river.locator(".tasks li")).to_have_count(len(zones[1]["challenges"]))
    expect(river).to_contain_text("start of the next word")
    news(page)
    expect(river.locator(".tasks")).to_be_visible()
    page.evaluate("document.querySelectorAll('.zone').forEach(z => (z.open = true))")
    s.fits(page, "curriculum-open")
    page.get_by_role("button", name="Players", exact=True).click()
    expect(page.locator("#players")).to_be_visible()
    expect(page.locator("#course")).to_be_hidden()
    page.context.close()

    page = s.open(url + "/admin")
    expect(page.locator(".note")).to_have_text("This page opens from the link in the server's log.")
    page.context.close()


def lifeos(s: Screens, state: Path) -> None:
    """Under LifeOS the login says who it is: the owner plays like anyone, and keeps the game at another address."""
    app, url = start(state, edge="127.0.0.1", box="http://127.0.0.1:9")
    call(url, "/api/v1/sync", app.owner["token"], played(app.content, 2, "Tom", 400, 2))
    me = {"X-LifeOS-User": "owner"}
    page = s.open(url + "/play", extra_http_headers=me)
    expect(page.locator("#hero h1")).to_have_text("Tom")
    with page.expect_download() as got:
        page.get_by_role("link", name="Anki deck").click()
    assert got.value.suggested_filename == "vimsy.apkg"
    page.context.close()
    page = s.open(url.replace("127.0.0.1", "vimsy-admin.localhost") + "/admin", extra_http_headers=me)
    expect(page.locator(".who li")).to_contain_text("Tom")
    expect(page.locator("#site")).to_contain_text("Lighthouse dark")
    page.context.close()


def guest(s: Screens, app: S.App, url: str, state: Path) -> None:
    """A satellite: a player of its own from the first look, and off the public scoreboard."""
    me = {"X-LifeOS-User": "owner"}
    _, sat = start(state, own="http://guest.example", central=url, edge="127.0.0.1")
    page = s.open(sat + "/", extra_http_headers=me)
    assert page.url == sat + "/play"
    expect(page.locator("#play .cmd")).to_be_visible()
    seat = next(p for p in app.players.values() if p["label"] == "guest.example")
    expect(page.locator("#play .cmd")).to_have_text(f"curl -fsSL {url}/i | sh -s -- {seat['token']}")
    assert not seat["public"] and not seat["invited"]
    call(url, "/api/v1/sync", seat["token"], played(app.content, len(app.content["zones"]), "Robin", 9000, len(app.content["pets"])))
    news(page)
    expect(page.locator("#hero h1")).to_have_text("Robin")
    expect(page.locator(".byte.have")).to_have_count(len(app.content["pets"]))
    deck = page.get_by_role("link", name="Anki deck").evaluate("a => a.href")
    assert page.request.get(deck).body()[:2] == b"PK"  # the browser's own download goes without `me`
    s.fits(page, "guest")
    page.context.close()

    _, lost = start(state / "lost", own="http://lost.example", central="http://127.0.0.1:9", edge="127.0.0.1")
    page = s.open(lost + "/play", extra_http_headers=me)
    expect(page.locator(".note")).to_contain_text("The game is not answering.")
    s.fits(page, "offline")
    page.context.close()


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp, sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=shutil.which("chromium"))
        s = Screens(browser)
        app, url = start(Path(tmp) / "central", box="http://127.0.0.1:9")
        visitor(s, app, url)
        player(s, app, url)
        keeper(s, app, url)
        guest(s, app, url, Path(tmp) / "satellite")
        lifeos(s, Path(tmp) / "lifeos")
        browser.close()
        assert not s.errors, s.errors
    print("ok page")


if __name__ == "__main__":
    main()
