# Header and Search Results art — plan

iOS 27 / iPadOS 27 add two optional creative assets to the product page
(App Store Connect → version → Product Page Information → **Header and Search
Results**). Without them the store falls back to the screenshots. This is the
plan for Gita's, before anything is drawn.

**Format** from Art Tracer's V3 set (`~/Github/APPS/tracer/resources/generated/V3/creative/`,
built by `tracer/scripts/appstore_creative.py`): one idea in the middle, real
devices at the edges. **Look** from RigVeda's store template
(`~/Github/APPS/RigVeda/design/store-template/landing.html`), which Gita's
panels already follow. Art Tracer's pastel field, stars and squiggle are that
app's playfulness and are not carried over.

## The two canvases

| Placement | Size | Safe area (key art inside) | File |
| --- | --- | --- | --- |
| Product page header | 3840 × 1646, 21:9 | 1646 × 661 at (1097, 493) | `creative/Gita_header_3840x1646.png` |
| Search results | 3840 × 2560, 3:2 | 2168 × 1030 at (836, 765) | `creative/Gita_search_3840x2560.png` |

PNG, no alpha. Headline, mark and every device *screen* stay inside the safe
area. The ground and the devices' outer edges may run to the canvas edge, and
the store crops there on smaller screens.

## The RigVeda look, in Gita's values

| Element | RigVeda template | Gita value (already in `tools/`) |
| --- | --- | --- |
| Ground | linear ramp + a radial glow from the top | `PANEL_GROUNDS`, plus the same glow |
| Mark | app tile beside spaced caps name | `make_brand.compose` + "BHAGAVAD GITA", tracked 0.2em |
| Rule | short accent bar above the headline | 56 × 2pt saffron, as on `0-landing` |
| Headline | serif, two lines, 2nd line in accent | Georgia Bold; line 2 saffron `#FFA21C` → `#E8451E` |
| Subline | quiet, ink-soft | Georgia, one line, at most 8 words |
| Devices | real captures in a plain bezel | `raw/` captures through the existing frame code |

**Ground: ink, dark.** Recommended for both: `2-english`, `#2A221C` → `#14100C`,
cream type. It is RigVeda's own hero choice (dark ground, gold second line).
The header sits at the very top of the page with five light screenshots under
it, and a dark band separates it from them. In search results it stands out
on the store's white list. The alternative is parchment (`1-sanskrit`), which is
calmer but blends into the screenshots.

## Header (21:9)

```
 ┌────────────────────────────────────────────────────────────────────────┐
 │ ╱iPhone╲          [ग]  BHAGAVAD GITA                    ┌─ open Duo ─┐ │
 │ │ १.४७  │               ────                            │ shloka│mean│ │
 │ │Sanskrit│        All 700 verses,                       │       │ing │ │
 │ │ reader │        in the original Sanskrit.             │       │    │ │
 │ ╲tilted ╱         Translation, meaning, every word.     └────────────┘ │
 └────────────────────────────────────────────────────────────────────────┘
   auxiliary, may crop      ← safe area 1646 × 661 →         auxiliary
```

- **Middle (safe area):** the mark, rule and headline, with the subline under
  them. Nothing else.
- **Left:** iPhone, upright, tilted −8°, on verse 2.47 in Devanagari
  (`raw/1-sanskrit.png`).
- **Right:** the open iPhone Duo on its side showing the two-page book
  (`raw/duo-inner/1-sanskrit.png`): the one thing no other Gita app shows. Tilted +6°.
- Both devices are bled off their edges so a crop trims bezel, not text.

Headline options, one idea each (pick one):

1. **All 700 verses, / in the original Sanskrit.** The panels' opening caption, so the page reads as one argument.
2. **The Bhagavad Gita, / verse by verse.** The plainest.
3. **Read it like a book. / On any screen.** Leads with the two-page reader.

## Search results (3:2)

```
 ┌──────────────────────────────────────────────────────────┐
 │                 [ग]  BHAGAVAD GITA                        │
 │        All 700 verses, in the original Sanskrit           │
 │    ┌──────┐   ┌───────────────────┐   ┌──────┐            │
 │    │Sansk.│   │  open Duo / iPad  │   │Search│            │
 │    │reader│   │ shloka │ meaning  │   │karma │            │
 │    └──────┘   └───────────────────┘   └──────┘            │
 └──────────────────────────────────────────────────────────┘
```

- The headline is on one line, at the top of the safe area.
- Three devices across the safe area, as in Art Tracer:
  - iPhone reader (Sanskrit), the book;
  - open Duo two-page spread in the middle, the largest, the reading;
  - iPhone search for "karma" (`raw/3-search.png`), finding.
- Only the device *bottoms* may pass the safe area's lower edge.
- At thumbnail size the headline must still read. Check it at 25%
  (960 × 640).

## Rules (Apple's, and this folder's)

- Captured from the running app only: no mock screens and no invented text.
- No prices, ratings, awards, Apple badges, URLs or other platforms. Suitable
  for 4+.
- English headline, because the store page's locale is English. Devanagari
  appears only on the device screens, where the app really shows it.

## Build

- A `--creative` flag on `tools/make_appstore_media.py`, reusing `ground()`,
  `brand_mark`, the caption face and the device frame code already there, so
  nothing is drawn twice.
- Port Art Tracer's `check_safe` to print each canvas and its safe area, and to
  fail if headline or screen boxes leave it.
- Output goes to `app/design/appstore/creative/`, and a row for each asset goes
  in the table in `README.md`.
- Inputs are the existing `raw/` captures, so nothing needs re-shooting except
  where the Duo's front screen changed (see `duo-outer/`).

## Decisions taken

1. Headline 1, "All 700 verses, / in the original Sanskrit."
2. Ink ground.
3. The open Duo on the header's right.

Built by `.venv/bin/python tools/make_appstore_media.py --creative`.
