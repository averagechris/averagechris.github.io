# Site rendering plan

This site should stay static on GitHub Pages while becoming easier to make
weird, polished, and interactive. The durable source of truth is site data and
content; renderers are adapters that can be replaced.

## Hard requirements

- The published artifact is static files only: HTML, CSS, JS, WASM, JSON,
  images, downloads, and `state.json`.
- There is no runtime server logic on GitHub Pages: no Axum server, no
  Leptos server functions, no dynamic API endpoints, and no database-backed
  requests.
- The site must remain fast without JavaScript. JavaScript and WASM enhance
  pages; they do not provide the only usable rendering of core content.
- Treat third-party runtime resources as
  unavailable: no CDN scripts, remote stylesheets, hosted fonts, or cross-origin
  fetch dependencies. Same-origin static assets may be used only after QA proves
  they load under the live Pages headers.
- The fleet publisher remains responsible for release inputs:
  latest semver tags, tag artifacts, docs copied from pinned fleet SHAs,
  release fingerprints, and race-safe refresh/publish behavior.
- Canonical content and metadata must outlive any renderer. Replacing Zola with
  Hugo, full Leptos, or a custom renderer should not require rewriting project
  metadata, note metadata, release metadata, or page bodies.

## Decisions

- Use **Zola** as the static rendering adapter for the site shell, templates,
  layouts, shared header/footer/navigation, and ordinary pages.
- Use **Leptos islands** for interactive pieces that benefit from Rust/WASM:
  dashboards, search/filtering, install command builders, timelines, graphs, and
  browser-local tools.
- Do not render the whole Zola site inside a Leptos island. Zola renders the
  static HTML first; islands mount into explicit placeholders after the page is
  already useful.
- Page bodies may be HTML, Markdown, TOML-backed structured blocks, or a mix.
  Pick the representation that makes a page easiest to maintain. HTML is fine
  for bespoke pages.
- Shared visual chrome belongs to renderer components. In Zola this means
  templates, macros, and includes. Portable repeated content should be promoted
  into renderer-agnostic data blocks rather than copied as layout HTML.
- Add a small progressive navigation enhancer for the “almost SPA” feel only
  after static rendering is stable. It should intercept same-origin page links,
  fetch the target HTML, replace the main content region, update title/history,
  and keep persistent chrome in place. It must fall back to normal navigation
  and must not block first paint.
- QA is local-first: validate refactor builds with a local dev server that
  checks MIME types and 404 behavior. There is no staging publish step.

## Historical SourceHut observations (2026-07-05, not GitHub Pages constraints)

A minimal Leptos CSR island (`spike/wasm-pages-test/`) was published under the
production domain at `/labs/wasm-test/` and verified with browser automation:

- `.wasm` is served with `Content-Type: application/wasm`, so
  `WebAssembly.instantiateStreaming` works without a fallback path.
- `.json` is served as `application/json`; same-origin `fetch()` works.
- The island mounted, reactivity worked (click handlers), and the fetch
  completed under the live CSP. Bundle size: ~210 KB wasm + ~34 KB JS glue.
- The live `Content-Security-Policy` header (capture with
  `curl -sI https://averagechris.srht.site/ | grep -i content-security-policy`):

  ```text
  default-src 'self' data: blob:; script-src 'self' 'unsafe-eval'
  'unsafe-inline'; style-src 'self' 'unsafe-inline'; worker-src 'self'
  'unsafe-eval' 'unsafe-inline' data: blob:; frame-src https:; img-src data:
  https:; media-src https:; object-src 'none'; sandbox allow-downloads
  allow-forms allow-modals allow-pointer-lock allow-popups allow-presentation
  allow-same-origin allow-scripts;
  ```

## Canonical data model milestone

**Status: DONE (2026-07-05).** Canonical `site-data/` + checked loader
(`PYTHONPATH=scripts python3 -m averagechris_site.data --check`) landed; Python builder output verified
byte-identical during migration.

Tasks:

- Define the renderer-agnostic site data directories and file naming rules.
- Split durable data from renderer-specific templates. Suggested shape:

  ```text
  site-data/
    site.toml
    projects.toml
    pages/
      now.toml
      now.html
    notes/
      2026-07-03-sccache-rust-ate-my-mac.toml
      2026-07-03-sccache-rust-ate-my-mac.html

  generated/
    fleet.json
    project-artifacts.json
    release-state.json

  renderers/
    zola/
      config.toml
      templates/
      static/
  ```

- Decide the minimal metadata required for every page: slug, title,
  description, date where relevant, listed/draft status, and body format.
- Decide the minimal metadata required for every project: path, name,
  description, repo, tier, downloads flag, extra links, and any future card
  presentation hints.
- Keep `averagechris/fleet` authoritative for release-tier behavior. Do not
  duplicate release mechanics into Zola front matter.
- Write a schema document or checked loader that rejects ambiguous/missing
  required metadata before rendering.

Requirements:

- A renderer adapter can materialize Zola input from canonical data without
  making Zola front matter the source of truth.
- Content may contain raw HTML, but full page chrome is not embedded in page
  bodies.
- Draft/unlisted content cannot be published accidentally.

## Zola renderer milestone

**Status: DONE (2026-07-05) — Zola is the sole renderer.** Full
structural parity proven with `averagechris_site.compare` plus a
pixel-identical homepage screenshot; the legacy Python renderer was later
retired after Zola baked successfully in production.

Tasks:

- Add Zola to the Nix build environment.
- Add a materialization step that reads `site-data/` plus generated fleet JSON
  and writes a temporary Zola site tree.
- Port the root homepage, content pages, notes index/detail pages, project cards,
  project downloads pages, tools page, and 404 page.
- Move shared chrome into Zola templates/macros: document shell, masthead,
  footer, project card, download table, note list, and shared metadata tags.
- Preserve current URLs unless a redirect/compatibility decision is documented.
- Keep `nix run .#build-pages` as the stable public build command.

Requirements:

- The generated `dist/site` can be served by `nix run .#serve` and uploaded by
  the GitHub Pages workflow.
- `state.json` keeps recording the exact durable fleet inputs used for the
  build.
- The Zola renderer is replaceable; canonical data remains outside
  renderer-owned files.

## Leptos islands milestone

**Status: NOT STARTED — fully de-risked.** Live-Pages WASM viability is
proven (see "Verified live constraints"); the spike crate at
`spike/wasm-pages-test/` is the seed for the island pipeline.

Tasks:

- Add a tiny island build pipeline that emits same-origin JS/WASM bundles into
  the static site output.
- Define an island manifest format so templates can mount islands by name,
  script path, WASM path, and static JSON input path.
- Build one first island, preferably a fleet/project widget with obvious value:
  release dashboard, project filter, install command builder, or artifact matrix.
- Ensure islands lazy-mount only when their placeholder exists on the current
  page.
- Ensure islands consume static JSON files generated at build time, not runtime
  server endpoints.
- Keep an inline-data fallback available for island inputs that are small enough
  to embed, in case a live Pages CSP/MIME quirk blocks a same-origin
  `fetch()` or WASM asset pattern.

Requirements:

- The site remains useful if JS/WASM fails or is disabled.
- Island assets are self-hosted under the published site; no CDN or Node runtime
  dependency is introduced.
- Islands do not require Leptos server functions.
- Islands do not depend on cross-origin `fetch()`. Any runtime `fetch()` must be
  same-origin and backed by static files in the published tarball.

## Progressive navigation milestone

**Status: NOT STARTED.** Blocked on islands pipeline by choice, not
necessity.

Tasks:

- Add stable page regions to templates, e.g. persistent chrome plus a
  replaceable `<main id="page-main">`.
- Add a small same-origin navigation enhancer after static pages are stable.
- On enhanced navigation, replace only the main content region, update
  `document.title`, maintain browser history, restore focus sensibly, and scroll
  like a normal page load unless the link requested an anchor.
- Re-run or remount page-specific enhancements and Leptos islands after a body
  swap.
- Respect `prefers-reduced-motion` and avoid heavy transition effects.

Requirements:

- Every link still works as a normal page load without JavaScript.
- The enhancer only handles safe same-origin HTML navigations. Downloads,
  external links, modified clicks, forms, and non-HTML resources use the
  browser default.
- Initial page load speed is more important than transition cleverness. The
  enhancer must be small, dependency-free or Rust/WASM only, and loaded after
  core content.

## Pages-alike local QA milestone

`nix run .#serve` serves `dist/site` with static MIME types (including WASM
and JSON), no directory listings, and `404.html` for missing paths. Check live
headers separately. Only GitHub Actions deploys production candidates.

## Validation milestone

**Status: ONGOING GATE.** Harness (`averagechris_site.compare`) and
pages-alike QA are in place and gated the Zola cutover; re-run for every
renderer-affecting change. Island/progressive-nav items pending those
milestones.

Full-page browser games are distinct from optional Leptos islands. A released
game bundle owns `/games/<slug>/` and may load its own relative JS, WASM, JSON,
images, audio, and other nested static assets; the Zola-owned `/games/` index
retains useful descriptions and source links without JavaScript. The existing
WASM spike proves the transport/CSP/MIME substrate, but the first Palabra
release must still be checked locally with `nix run .#serve` and immediately on
production for entrypoint loading, relative assets, WASM MIME, keyboard/touch
input, reduced motion, and a useful failure state when JS is disabled.

Tasks:

- Compare old and new rendered URL inventories before switching production.
- Check core pages in a no-JS browser mode.
- Check at least one Leptos island against the pages-alike local server,
  including JS/WASM loading under the emulated CSP; re-verify on production
  right after the first island publish. (The wasm spike already passed this
  live on 2026-07-05.)
- Verify release/download URLs and SHA files for every fleet project.
- Verify `state.json` fingerprints and refresh skip behavior.
- Verify asset-loading patterns against the live GitHub Pages headers.
- Keep `nix run .#build-pages` and `nix run .#serve` stable for callers.

Requirements:

- Production cutover only happens after local pages-alike QA has equivalent
  static coverage for existing pages and downloads.
- Any URL changes are deliberate and documented.
- Performance regressions are treated as refactor blockers, not follow-up polish.
