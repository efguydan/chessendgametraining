# ADR 0004: The website is plain files on Cloudflare Workers

## Status

Accepted (2026-12-27)

## Context

The App Store asks for a privacy policy and a support address, so the app needs a small public website before its release. It has only a few pages, and they rarely change. The domain's DNS is already at Cloudflare. The app contacts as few others as it can and has no trackers, and the website should be the same. The [website plan](../plans/website.md) has the pages and the design.

## Decision

- The site is HTML and CSS written by hand, in `mobile/website/public`. There is no framework and no build step. What is in the folder is what visitors get.
- Cloudflare Workers serves the folder as [static assets](https://developers.cloudflare.com/workers/static-assets/), without any code of ours on the server. `wrangler.jsonc` holds the address and the rules for unknown pages.
- Cloudflare's Git integration deploys every change on `master` that touches the site. Work lands on `develop` first, and `master` has what is live.
- Everything comes from our own address: the font, the pictures and the one script. The headers in `_headers` make browsers refuse anything else.
- The site stands in this repository, next to the app it describes. A test can then compare the privacy page with the policy in the app.

[Website](../architecture/website.md) describes the files and the settings.

## Consequences

- Nothing to install or update, apart from the version of the deploy tool, which is pinned.
- Requests for static files are [free and unlimited](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/).
- The header, the footer and the `<head>` are repeated by hand in every page. A test keeps the header and the footer the same.
- Without a build step, file names do not change with their content. Browsers ask each time whether a file is still current, except for the font, which has its version in its name.
- A change is live a moment after `develop` is merged into `master`. That can wait for the version of the app that has what the pages describe.
- The build settings are in Cloudflare's dashboard and not in the repository, so the documentation has to repeat them.

## Alternatives considered

- **GitHub Pages.** No other service needed, but it cannot send our own headers, so the strict rules for browsers would be lost. From a branch it publishes the root of the repository or `docs/`, and upstream's build deletes that folder, so it would need a workflow of its own.
- **Cloudflare Pages.** Nearly the same, and it reads the same `_headers` file. Cloudflare itself [recommends Workers](https://developers.cloudflare.com/pages/) for new sites.
- **A site generator**, such as Astro or Eleventy. It would write the header and the footer once, but adds dependencies and a build to maintain for a few pages.
