"""Finds mistakes on the website that are easy to miss when you look at it.

Run it with: python3 mobile/website/test_site.py
"""

import re
import unittest
from html.parser import HTMLParser
from pathlib import Path

WEBSITE = Path(__file__).resolve().parent
PUBLIC = WEBSITE / "public"
ABOUT = WEBSITE.parent / "iosApp/iosApp/Settings/About"
HOST = "https://chessendgames.efedaniel.me"


def served_at(file):
    """The address of a file. Cloudflare serves support.html at /support, and index.html at /."""
    return re.sub(r"(index)?\.html$", "", f"/{file.relative_to(PUBLIC).as_posix()}")


ADDRESSES = {served_at(file) for file in PUBLIC.rglob("*") if file.is_file() and file.name != "_headers"}
PAGES = {served_at(file): file.read_text(encoding="utf-8") for file in PUBLIC.glob("*.html")}
STYLES = (PUBLIC / "styles.css").read_text(encoding="utf-8")
HEADERS = (PUBLIC / "_headers").read_text(encoding="utf-8")


class Tags(HTMLParser):
    """Every tag of a piece of HTML: its name, its attributes and the text in it. A link's text counts for its parent."""

    def __init__(self, source):
        super().__init__()
        self.found = []
        self.feed(source)

    def handle_starttag(self, tag, attributes):
        self.found.append({"tag": tag, "attributes": dict(attributes), "text": ""})

    def handle_data(self, data):
        parents = [tag for tag in self.found if tag["tag"] != "a"]
        if parents:
            parents[-1]["text"] += data


def addresses(tag):
    """The addresses in a tag, and whether the browser loads them by itself."""
    name, attributes = tag["tag"], tag["attributes"]
    loads = name != "a" and attributes.get("rel") != "canonical"
    for attribute in ("href", "src", "poster", "data", "action"):
        if attribute in attributes:
            yield attributes[attribute], loads
    for candidate in attributes.get("srcset", "").split(","):
        if candidate.strip():
            yield candidate.split()[0], loads
    if name == "meta" and "://" in attributes.get("content", ""):
        yield attributes["content"], False


def policy_in_the_app():
    """PrivacyPolicy.swift as (tag, text, link), the way the page should show it."""
    info = (ABOUT / "AppInfo.swift").read_text(encoding="utf-8")
    source = re.search(r'let source = URL\(string: "(.+?)"\)', info)[1]
    issues = source + "/" + re.search(r'let issues = source\.appending\(path: "(.+?)"\)', info)[1]

    swift = (ABOUT / "PrivacyPolicy.swift").read_text(encoding="utf-8").replace("AppInfo.issues", f'"{issues}"')
    swift = re.search(r"\[TextPage\.Block\] = \[\n(.*?)\n    \]\n", swift, re.DOTALL)[1]
    block = re.compile(r"^ {8}\.(text|heading|link)\((.*?)\),?$", re.DOTALL | re.MULTILINE)
    if rest := block.sub("", swift).strip():
        raise ValueError(f"PrivacyPolicy.swift has more than plain blocks, which this test cannot read: {rest}")
    blocks = []
    for kind, content in block.findall(swift):
        strings = re.findall(r'"((?:[^"\\]|\\.)*)"', content)
        strings = [re.sub(r"\\u\{(\w+)\}", lambda code: chr(int(code[1], 16)), string) for string in strings]
        link = strings.pop() if kind == "link" else None
        blocks.append(({"heading": "h2", "text": "p", "link": "p"}[kind], "".join(strings), link))
    return blocks


def policy_on_the_page():
    """The same from privacy.html, without its title and what comes after "This website"."""
    main = re.search(r"<main.*?</main>", PAGES["/privacy"], re.DOTALL)[0]
    blocks = []
    for tag in Tags(main).found[2:]:
        text = " ".join(tag["text"].split())
        if text == "This website":
            break
        if tag["tag"] == "a":
            blocks[-1] = (*blocks[-1][:2], tag["attributes"]["href"])
        else:
            blocks.append((tag["tag"], text, None))
    return blocks


class SiteTest(unittest.TestCase):
    maxDiff = None

    def test_the_privacy_policy_is_the_one_in_the_app(self):
        self.assertEqual(policy_on_the_page(), policy_in_the_app())

    def test_links_lead_somewhere(self):
        for page, source in PAGES.items():
            for tag in Tags(source).found:
                for address, _ in addresses(tag):
                    with self.subTest(page=page, address=address):
                        # Not "support": the 404 page is shown at any address, however deep.
                        self.assertRegex(address, r"^(/|#|https://)")
                        path, _, anchor = address.removeprefix(HOST).partition("#")
                        if path.startswith("/"):
                            self.assertIn(path, ADDRESSES)
                        if anchor and (not path or path in PAGES):
                            self.assertIn(f'id="{anchor}"', PAGES[path or page])
        for path in re.findall(r'url\("?(.+?)"?\)', STYLES) + re.findall(r"^(/[^*\s]+)$", HEADERS, re.MULTILINE):
            self.assertIn(path, ADDRESSES)

    def test_the_beta_page_has_its_invitation(self):
        links = [tag["attributes"].get("href", "") for tag in Tags(PAGES["/iosbeta"]).found if tag["tag"] == "a"]
        invitations = [link for link in links if link.startswith("https://testflight.apple.com/")]
        self.assertEqual(len(invitations), 1, "iosbeta.html needs one link to TestFlight's invitation.")
        self.assertRegex(
            invitations[0],
            r"^https://testflight\.apple\.com/join/[A-Za-z0-9]+$",
            "Do not merge or deploy yet: iosbeta.html still has the placeholder for TestFlight's invitation. Replace "
            "it with the public link from App Store Connect, https://testflight.apple.com/join/ and a code.",
        )

    def test_links_to_the_app_store_lead_to_our_app(self):
        number = re.search(r'let appStoreID = "(\d+)"', (ABOUT / "AppInfo.swift").read_text(encoding="utf-8"))[1]
        for page in ("/", "/iosbeta", "/support"):
            links = [tag["attributes"].get("href", "") for tag in Tags(PAGES[page]).found if tag["tag"] == "a"]
            with self.subTest(page=page):
                self.assertIn(f"https://apps.apple.com/app/id{number}", links)

    def test_nothing_comes_from_another_host_or_is_inline(self):
        for page, source in PAGES.items():
            for tag in Tags(source).found:
                with self.subTest(page=page, tag=tag["tag"], attributes=tag["attributes"]):
                    self.assertNotEqual(tag["tag"], "style")
                    if tag["tag"] == "script":
                        self.assertIn("src", tag["attributes"])
                    for attribute in tag["attributes"]:
                        self.assertNotRegex(attribute, r"^(style$|on)")
                    for address, loads in addresses(tag):
                        if loads:
                            self.assertRegex(address, r"^/(?!/)")
        self.assertNotIn("@import", STYLES)
        for address in re.findall(r'url\("?(.+?)"?\)', STYLES):
            self.assertRegex(address, r"^/(?!/)")
        # The headers make browsers refuse the rest, such as a request from site.js.
        policy = re.search(r"^/\*\n  Content-Security-Policy: (.+)$", HEADERS, re.MULTILINE)[1]
        policy = dict(rule.split(" ", 1) for rule in policy.split("; "))
        for rule in ("default-src", "base-uri", "form-action", "frame-ancestors"):
            self.assertEqual(policy.pop(rule, None), "'none'", rule)
        self.assertEqual(set(policy.values()), {"'self'"})

    def test_both_dark_themes_are_the_same(self):
        system, chosen = re.findall(r"\{([^{}]*color-scheme: dark;[^{}]*)\}", STYLES)
        self.assertEqual(system.split(), chosen.split())

    def test_everything_in_a_theme_fades(self):
        dark = re.search(r'\[data-theme="dark"\] \{(.*?)\}', STYLES, re.DOTALL)[1]
        theme = sorted(re.findall(r"--[\w-]+(?=:)", dark))
        self.assertEqual(sorted(re.findall(r"@property (--[\w-]+)", STYLES)), theme)
        self.assertEqual(sorted(re.search(r"transition-property: (--.+);", STYLES)[1].split(", ")), theme)

    def test_header_and_footer_are_the_same_on_every_page(self):
        for part in ("header", "footer"):
            for page, source in PAGES.items():
                with self.subTest(part=part, page=page):
                    # The page itself is marked in the menu, and nothing else is.
                    first, this = (re.search(f"<{part}.*?</{part}>", s, re.DOTALL)[0] for s in (PAGES["/"], source))
                    self.assertEqual(this, first.replace(f'<a href="{page}">', f'<a href="{page}" aria-current="page">'))


if __name__ == "__main__":
    unittest.main()
