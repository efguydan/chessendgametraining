# Website

## Goal

A small public site at `chessendgames.efedaniel.me` that the App Store listing can link to. It has to be live before the app is released, because Apple asks for a privacy policy and a support address.

## Current state

- The site is built, in `mobile/website`, and online. The rest of `efedaniel.me` is used for other things.
- The page for beta testers is online, and its public link takes testers since 28 December 2026.
- The app is in the App Store since 31 December 2026, and Home leads there.
- The app has a privacy policy (`PrivacyPolicy.swift`), and "Report a problem" opens the repository's GitHub issues.
- The app's look is settled: see [the iOS app plan](ios-app.md).

## Approach

- Plain HTML and CSS in `mobile/website/public`, with no framework and no build step. One small script switches between light and dark.
- Cloudflare Workers static assets serve it, set up in `mobile/website/wrangler.jsonc`. Fonts are our own copies, and the headers are strict. Nothing on the site loads from another domain.
- The site uses the app's Slate theme, Figtree and real screenshots.

| Page | What it holds |
| --- | --- |
| `/` | What the app does, screenshots, a button to the App Store, a small link to the beta, the source code |
| `/iosbeta` | How to join the beta on TestFlight, in three steps, and how to send feedback |
| `/privacy` | The app's privacy policy, with the same words as in the app |
| `/support` | Common questions, and how to report a problem |
| 404 | A way back |

## Stages

1. Mockups for desktop and phone, light and dark, reviewed by the owner before anything is built. Done.
2. The pages, [an ADR for the hosting](../adrs/0004-website-on-cloudflare-workers.md), and [the Cloudflare settings](../architecture/website.md#deployment). Done.
3. Connected in the Cloudflare dashboard by the owner, then checked at the real address. Done.
4. The page for beta testers. The owner has approved the design. Done, with the [public link](release.md#testers-from-outside).

## Testing

- Every page at phone and desktop widths, in light and dark, with reduced motion, with the keyboard, and without JavaScript.
- A test compares the privacy page with `PrivacyPolicy.swift`, so the two cannot drift apart. It also finds broken links, anything from another host, and headers or footers that differ. CI runs it.

## Decisions

- The site uses the app's name, which is ours in App Store Connect. If it changes after all, change it on every page and in `link-preview.png`. Upstream has [agreed](https://github.com/supertorpe/chessendgametraining/issues/102) to the app, and asked for a link to their project. The site does not say how many positions there are or where they come from, and gives no release date.
- The answers on Support open softly in browsers that can do that with CSS alone. A press on the switch fades the theme. This is not a view transition, because in Safari on iPhone that leaves out the page behind the bars.
- No previews on `workers.dev`, so no old version of the privacy policy stays readable there.
- No analytics, no cookies and no email address.
- The beta page has one column, like Support, and only what a tester needs to join. It promises nothing about results from the beta in the App Store version, because Apple does not promise that they stay.
- The beta page stays after the release, for those who want new versions early. Home leads to the App Store first, and so does the beta page for everybody who only wants the app.
- UK English, like the app.
- The upstream project, Stockfish and GPL-3.0 are credited on every page, and the site says that the app is not upstream's.

## Open questions

- An email address for support, once mail on the domain is set up.
