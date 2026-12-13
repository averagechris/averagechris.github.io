# Website agent guide

This repository is the single Pages publisher for
<https://averagechris.github.io/>. It owns project presentation, remote artifact
acquisition, caches/state, Zola rendering, refresh logic, and publication.

Fleet release policy, the full operational registry, audits, templates, and
bootstrap tooling live in <https://github.com/averagechris/fleet>. This repo's
`fleet-site.toml` is a generated projection containing only fields required for
site acquisition. Do not add local checkout paths, quirks, tracker policy, or
other operational fields. The flake temporarily forwards the pinned fleet
input's `lib` output for compatibility.

Only the GitHub Actions deploy job publishes GitHub Pages. Do not submit
builds, trigger releases, activate Pages, or publish unless explicitly
requested. Keep read-only SourceHut acquisition for historical downloads and
Palabra, including its user-agent and retry behavior.

Use jj for version control. Validate site data with
`PYTHONPATH=scripts python3 -m averagechris_site.data --check` and run the Python
tests. Changes affecting rendered output require the structural comparison
described in `docs/architecture.md`.

Zola is the sole renderer. `generated/fleet.json`, `dist/`, artifact caches,
`release-artifacts.toml`, and `release-dates.toml` remain website concerns.
Website apps (`build-pages`, `refresh-pages`, `serve`) are
excluded from the generic cache closure, so force-build an edited app locally.
Never publish notes; leave drafts for review.
