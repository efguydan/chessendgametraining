# Website

The app's public website, in `mobile/website`: four pages of plain HTML and CSS at `chessendgames.efedaniel.me`. The [plan](../plans/website.md) says what it is for, and [ADR 0004](../adrs/0004-website-on-cloudflare-workers.md) why it is built this way.

## Files

| File | What it holds |
| --- | --- |
| `public/index.html`, `privacy.html`, `support.html`, `404.html` | The pages. Cloudflare serves them without `.html`, so link to `/support` |
| `public/styles.css` | All styles. The sizes for tablets and phones are at the end |
| `public/site.js` | The switch between light and dark |
| `public/_headers` | What Cloudflare adds to every answer. It is not served itself |
| `public/images`, `public/fonts` | Screenshots of the app, and Figtree with its licence |
| `wrangler.jsonc` | The settings for Cloudflare that belong to the site |
| `test_site.py` | The test |

- **Header and footer** are repeated in every page. Change them in all four.
- **Addresses** start with `/`, because the 404 page is shown at any depth.
- **Pictures** have their real size in `width` and `height`, so nothing moves while they load. Screenshots come in a dark and a light version, and the browser loads only the one it shows.
- **Figtree** is the Latin part of the variable font, version 2.002, as Google Fonts serves it. The version is in the file name. A new version gets a new name, in `styles.css`, in `_headers` and in the `<head>` of every page.
- **`link-preview.png`** is what other sites show next to a link to ours. It is a picture of the icon, the name and the board, 1200 by 630 pixels.

## Theme

- The page follows the system, with CSS alone. The switch sets `data-theme` on `<html>` and remembers the choice in the browser's `localStorage`. From then on the choice wins.
- `site.js` is loaded in the `<head>` without `defer`, so the page never appears in the wrong theme first.
- The switch is a button named "Dark colours" that is pressed or not. Without JavaScript it is not shown, and the rest works.
- The dark colours are twice in `styles.css`: for a dark system, and for a visitor who chose dark. Keep both the same.

## Headers

- The Content-Security-Policy allows files from our own address and nothing else. Inline scripts and styles do not work, not even a `style` attribute.
- Browsers send no referrer when a visitor follows a link, and other sites cannot show ours in a frame.
- Only the font is cached for a long time, because its name changes when it does. For everything else browsers ask first, which is Cloudflare's default.

## Test

```bash
python3 mobile/website/test_site.py
```

It needs nothing but Python 3, and [CI](ci.md) runs it. It fails when:

- the privacy page and `PrivacyPolicy.swift` differ in a text, a heading or a link. "This website" at the end of the page is not in the app.
- a link leads to a page or a file that does not exist.
- a page loads something from another host, or has a script or a style in it.
- the header or the footer differs between pages, apart from the mark on the current page.

Nothing checks the other texts. When the app changes, look at the home page and the questions on Support too.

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
| Git branch (production) | `develop` |
| Root directory | `mobile/website` |
| Build command | none |
| Deploy command | `npx wrangler@4.177.0 deploy` |
| Preview command | `npx wrangler@4.177.0 preview` |
| Build watch paths, include | `mobile/website/*` |
| Build watch paths, exclude | none |

- **The watch paths** start at the root of the repository, and `*` also matches folders below. A push that only touches the app does not deploy. Cloudflare ignores the paths for a push with 20 commits or more, or with 3,000 files or more. That deploys the same site again and does no harm.
- **The wrangler version** is written out, because there is no `package.json` to pin it. Raise it here and in the dashboard together.
- **The address** comes from `wrangler.jsonc`. With the first deployment Cloudflare makes the DNS record and the certificate for `chessendgames.efedaniel.me`. No other name on the domain is touched. It fails if that name already has a CNAME record.
- **Previews of other branches** are optional: **Enable Preview Builds** under **Branch control**. A branch that changes the site then gets an address of its own on `workers.dev`, and Cloudflare writes it in the pull request. These addresses are public, and search engines are told to leave them out. Cloudflare calls the preview command an open beta.

After a deployment, look at the real address: every page, an address that does not exist, and the headers (`curl -I`). Also check that `http://` leads to `https://`, and that Cloudflare adds nothing to the pages. Both are settings of the whole domain.
