# Website

The app's public website, in `mobile/website`: a few pages of plain HTML and CSS at `chessendgames.efedaniel.me`. The [plan](../plans/website.md) says what it is for, and [ADR 0004](../adrs/0004-website-on-cloudflare-workers.md) why it is built this way.

## Files

| File | What it holds |
| --- | --- |
| `public/index.html`, `iosbeta.html`, `privacy.html`, `support.html`, `404.html` | The pages. Cloudflare serves them without `.html`, so link to `/support` |
| `public/styles.css` | All styles. The sizes for tablets and phones are at the end |
| `public/site.js` | The switch between light and dark |
| `public/_headers` | What Cloudflare adds to every answer. It is not served itself |
| `public/images`, `public/fonts` | Screenshots of the app, and Figtree with its licence |
| `wrangler.jsonc` | The settings for Cloudflare that belong to the site |
| `test_site.py` | The test |

- **Header and footer** are repeated in every page. Change them in all.
- **Addresses** start with `/`, because the 404 page is shown at any depth.
- **Pictures** have their real size in `width` and `height`, so nothing moves while they load. Screenshots come in a dark and a light version, and the browser loads only the one it shows. A press on the switch loads the other one too. In view, the dark one is laid over the light one for the fade. The rest just change file.
- **Figtree** is the Latin part of the variable font, version 2.002, as Google Fonts serves it. The version is in the file name. A new version gets a new name, in `styles.css`, in `_headers` and in the `<head>` of every page.
- **`link-preview.png`** is what other sites show next to a link to ours. It is a picture of the icon, the name and the board, 1200 by 630 pixels.

## The iOS beta

`/iosbeta` tells testers how to join on TestFlight, and Home has a small link to it. The button on Home leads to the App Store. Testers join with the public link of a group in App Store Connect. The [release plan](../plans/release.md#testers-from-outside) says how to get one.

- **The link is in `iosbeta.html` only.** Without it the [test](#test) fails. Do not merge while it does: GitHub does not stop a merge when a check is red.
- **What Apple shares about testers** is in the privacy policy, under TestFlight. The page links to that heading.
- **The line about trademarks** is there because Apple's [guidelines](https://www.apple.com/legal/intellectual-property/guidelinesfor3rdparties.html) ask for one. They allow no logo of Apple.

## Theme

- The page follows the system, with CSS alone. The switch sets `data-theme` on `<html>` and remembers the choice in the browser's `localStorage`. From then on the choice wins.
- `site.js` is loaded in the `<head>` without `defer`, so the page never appears in the wrong theme first.
- The switch is a button named "Dark colours" that is pressed or not. Without JavaScript it is not shown, and the rest works.
- Only a press on the switch fades the page, in a quarter of a second, and not with reduced motion. The values of the theme fade on `<html>` and everything follows them, so a new value also needs an `@property` and a place in `.fading`.
- The dark colours are twice in `styles.css`: for a dark system, and for a visitor who chose dark. Keep both the same. They are for screens only, so pages always print dark on white.

## Text size

Font sizes are in `rem`, and the widths where the layout changes in `em`. Both follow the text size that a visitor set in the browser. At the usual 16 pixels they are the sizes of the design.

## Headers

- The Content-Security-Policy allows files from our own address and nothing else. Inline scripts and styles do not work, not even a `style` attribute.
- Browsers that have been here once use only `https://` for this address, for a year. This says nothing about other names on the domain.
- Browsers send no referrer when a visitor follows a link, and other sites cannot show ours in a frame.
- Only the font is cached for a long time, because its name changes when it does. For everything else browsers ask first, which is Cloudflare's default.

## Test

```bash
python3 mobile/website/test_site.py
```

It needs nothing but Python 3, and [CI](ci.md) runs it. It fails when:

- the privacy page and `PrivacyPolicy.swift` differ in a text, a heading or a link. "This website" at the end of the page is not in the app.
- a link leads to a page, a file or a heading that does not exist.
- the beta page has no invitation to TestFlight, or still has the placeholder.
- Home, the beta page or Support has no link to our app in the App Store, by the number in `AppInfo.swift`.
- a page loads something from another host, or has a script or a style in it, or the Content-Security-Policy no longer forbids that.
- the two sets of dark colours differ, or a value in them does not fade.
- the header or the footer differs between pages, apart from the mark on the current page.

Nothing checks the other texts. When the app changes, look at the home page, the beta page and the questions on Support too.

## Preview

```bash
cd mobile/website
npx wrangler@4.177.0 dev
```

This applies the headers and shows the 404 page, as Cloudflare does. It needs Node 22.19 or later, and no Cloudflare account.

## Deployment

Cloudflare builds from GitHub ([Workers Builds](https://developers.cloudflare.com/workers/ci-cd/builds/)). These settings are in its dashboard, under **Settings** > **Build** of the Worker `chess-endgames-website`. The Worker must have that name, because it is the one in `wrangler.jsonc`.

| Setting | Value |
| --- | --- |
| Git repository | `efguydan/chessendgametraining` |
| Git branch (production) | `master` |
| Root directory | `mobile/website` |
| Build command | none |
| Deploy command | `npx wrangler@4.177.0 deploy` |
| Enable Preview Builds | off |
| Build watch paths, include | `mobile/website/*` |
| Build watch paths, exclude | none |

- **Going live** is a pull request from `develop` into `master`. Merge it with a merge commit, not squashed, so that both branches keep one history and the next one has no conflicts.
- **The watch paths** start at the root of the repository, and `*` also matches folders below. A push that only touches the app does not deploy. Cloudflare ignores the paths for a push with 20 commits or more, or with 3,000 files or more. That deploys the same site again and does no harm.
- **The wrangler version** is written out, because there is no `package.json` to pin it. Raise it here and in the dashboard together.
- **The address** comes from `wrangler.jsonc`. With the first deployment Cloudflare makes the DNS record and the certificate for `chessendgames.efedaniel.me`. No other name on the domain is touched. It fails if that name already has a CNAME record.
- **Nothing is on `workers.dev`.** `wrangler.jsonc` turns off the second copy there, and the addresses that Cloudflare would give to every version. Otherwise old versions of the privacy policy would stay readable. So there are no previews of other branches either. Look at them locally.

After the first deployment, look at every page at the real address, and at one that does not exist. Then check what the settings of the whole domain do to it:

- `http://` leads to `https://`.
- No answer has a `Set-Cookie` header. Bot Fight Mode sets a cookie, and the privacy page says that there are none.
- No page has a script from `static.cloudflareinsights.com`. The automatic Web Analytics adds one. Our Content-Security-Policy would block it, but it should not be there.
- The headers `nel` and `report-to` may be there. With them, a browser reports a page that did not load to Cloudflare. The privacy page says so.
