# CLAUDE.md

This repository is the **native app** and the **content pipeline** behind it.

| | Where | What |
| --- | --- | --- |
| Native app | `app/` | SwiftUI reader for iPhone, iPad and Mac. **See `app/CLAUDE.md`**, the authority on how that code is written |
| Content | `srimad.csv`, `enriched.sqlite`, `data/chapters.toml` | Scraped verse text, the Gemini enrichment, chapter names |
| Tooling | `tools/` | Builds the app's database and its store media |
| Redirects | `docs/` | The old bhagwadgita.info, now only sending visitors on (below) |

## The website is gone from here

The Hugo website moved in December 2026 to the **`vedapuran.com`** repo
(`~/Github/APPS/vedapuran.com`, folder `bhagwadgita/`) and is served at
**https://vedapuran.com/bhagwadgita/**. Its source, theme, `main.py` content
generator and share-card generator were deleted from this repo. Do website work
there, not here, and don't bring a site back here.

`bhagwadgita.info` is not being renewed. Until it lapses, GitHub Pages still
serves `master` / `docs/` at that domain, and `docs/` holds only redirect stubs:

- One `index.html` per old page (home, 18 chapters, 701 verses). Each has an
  instant meta refresh, `rel=canonical` and `location.replace` to the same path
  under `vedapuran.com/bhagwadgita/`. Google reads an instant meta refresh as a
  permanent redirect, so the old pages hand their ranking to the new ones.
- `404.html` redirects any other path (old share-card images, feeds) the same
  way, by path.
- `sitemap.xml` is the old site's, listing the old URLs on purpose so crawlers
  revisit them and find the redirects. `robots.txt` allows everything.
- `CNAME` keeps the domain attached until it expires.

These are static and finished. Nothing regenerates them, so leave them alone.
Once the domain has lapsed, `docs/` can be deleted and Pages turned off.

The app does not link to any website. Shared verses use `gita://` links.

## Shared with the website

`srimad.csv`, `enriched.sqlite` and `tools/build_db.py` also exist as **copies**
in the vedapuran.com repo, whose `main.py` reads them to generate the verse
pages. When the enrichment here grows, copy `enriched.sqlite` there and rerun
its `main.py`. `build_db.normalize` and `align_transliteration` are the repairs
both products apply to a verse. Copy the file over rather than letting the two
drift apart.

## Tooling (`tools/`)

| Script | Reads | Writes |
| --- | --- | --- |
| `build_db.py` | `srimad.csv`, `data/chapters.toml`, `enriched.sqlite` | `app/.../gita.sqlite` |
| `enrich.py` | `gita.sqlite` | `enriched.sqlite` (calls the Gemini API) |
| `make_appstore_media.py`, `make_brand.py`, `make_welcome_art.py` | app captures and art | store and in-app media |

`build_db.py` is the one to rerun after any content change. It is
deterministic, takes seconds, and rewrites the app's bundled database from
scratch. It also normalises the shlokas: strips every danda and the trailing
`।।chapter.verse।।` marker, splits speaker attributions onto their own line, and
joins lines with `\n`. Punctuation is presentation and is added back by the app.

`enrich.py` **costs money**. Read the header before running it:

- Default model is the cheapest that does the job, and `--thinking low` is the
  default. A Pro run must be asked for explicitly.
- Reasoning tokens are billed at the output rate but are **not** in
  `candidates_token_count`. Budgeting from visible tokens alone under-reports
  real spend several-fold: chapters 1-5 cost £10 against a reported ~£2. The
  script now counts `thoughts_token_count` and prints an estimated cost.
- It is resumable: finished verses are skipped, so an interrupted run loses
  nothing. Always test on `--limit 1` and inspect with `--show C S` first.
- Model availability differs per API project. `models.list()` advertises models a
  given key cannot actually call. The only honest check is a real request.

## Working on this repository

- **Never run a command that produces no console output.** A silent
  `xcodebuild`, test run or script cannot be distinguished from a hung one. Pipe
  through something that streams progress, and if nothing has appeared in a
  minute, check whether the process is alive (`ps aux`, and whether the log file
  is still growing) rather than waiting.
- `timeout` does not exist on macOS. A command prefixed with it fails with
  `command not found` and never runs, while looking like a success from the
  shell's point of view.
- Run the app's tests before committing, not alongside committing. Chaining
  `test && commit` has already produced one commit with a red suite.
