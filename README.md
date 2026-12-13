# averagechris.github.io

Fleet release tooling and the operational registry now live in
[`averagechris/fleet`](https://github.com/averagechris/fleet). This flake pins
that repository and temporarily forwards its `lib` output so existing consumers
of `lib.fleet.core`, `lib.fleet.presets.rust`, and `lib.mkFleetApps` keep working.
The website retains only `fleet-site.toml`, the acquisition fields needed to
render project pages.

The root homepage for <https://averagechris.github.io/>: an about-me plus a
directory of my projects, each linking to its downloads page at
`https://averagechris.github.io/<project>/`.

## Architecture

This repo is the single publisher for the whole site. Fleet project releases
provide durable release tags, assets, and repo files through the provider in
the fleet registry. `build-pages`
renders the root homepage plus project pages from those sources, and
`refresh-pages` builds a candidate for the GitHub Pages deploy job. Zola (`renderers/zola/`) is the sole renderer,
materialized from canonical `site-data/` plus `generated/fleet.json`. See
[docs/architecture.md](docs/architecture.md) for repo-internal implementation
details and [docs/site-rendering-plan.md](docs/site-rendering-plan.md) for
milestone status.

## Usage

```sh
# add a new project card
nix run .#add-project -- my-project --description "What it does"

# create and manage notes
nix run .#note -- new "Title"
nix run .#note -- distill
nix run .#note -- publish <draft>

# build from fleet tags/artifacts with Zola and pack dist/pages.tar.gz
nix run .#build-pages

nix run .#serve  # preview dist/site at http://localhost:8000

# compare current main with live state and build a candidate without deploying
nix run .#refresh-pages
```

Games are enrolled manually in checked `site-data/games.toml`. The central
publisher resolves the newest semver tag, verifies and safely extracts its web
artifact, and gives the extracted bundle ownership of `/games/<slug>/`.
`/games/` itself and its navigation entry remain site-owned.

The site still reads historical SourceHut tag artifacts and Palabra's web
bundle. These are public downloads, not publishing credentials or CI jobs.
Keep them available until their replacements have been verified.

Project bootstrap and tracker audits are provided by `averagechris/fleet`.

Pushes to `main`, an hourly schedule, and manual dispatch run
`.github/workflows/pages.yml`. Only its deploy job publishes `dist/site`.

## Files

- `site-data/site.toml` — site metadata (about, links, domain)
- `site-data/projects.toml` — public project presentation and routing
- `fleet-site.toml` — generated site-facing acquisition projection from `averagechris/fleet`
- `site-data/games.toml` — browser-game registry and immutable web artifact contract
- `site-data/pages/` — root-owned page TOML sidecars + Markdown/HTML bodies rendered to `/<slug>/`
- `site-data/notes/` — published note TOML sidecars + bodies rendered to `/notes/<slug>/`
- `site-data/notes/_drafts/` — unpublished note drafts; the checked loader refuses to publish them
- `release-dates.toml` — cache of release tag dates used by CI builds
- `scripts/averagechris_site/` — internal Python package for site data,
  fleet acquisition, building, Zola materialization, and tree comparison
- `python3 -m averagechris_site.build` (or compatibility wrapper
  `scripts/build_pages.py`) — build fleet pages + generate homepage/tools + tar
- `scripts/refresh_pages.py` — race-safe fingerprint check and candidate build
- `python3 -m averagechris_site.data` (or compatibility wrapper
  `scripts/site_data.py`) — validate canonical `site-data/` (`PYTHONPATH=scripts python3 -m averagechris_site.data --check`)
- `scripts/add_project.py` — append a project entry to `site-data/projects.toml`
- `scripts/note.py` — create, distill, list, and publish notes
