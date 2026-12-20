# Header and Search Results art — plan

> **v2 (20 Dec 2026), replacing v1 below.** v1 is built (`creative/`, ink
> ground, reader screens with no menu). v2 changes three things, as asked:
> the ground is the **side menu's own colour**, every screen shows the **side
> menu open**, and the reader screens are in **word-by-word** mode.

## v2 — the rail's colour, the rail open, the words explained

### Ground: the rail's ramp

The rail is `Brand.gradient`: `#FFD24A → #FFA21C → #FF6F17 → #E8451E`, top to
bottom, with white glyphs. It is also the icon and the splash, so the store
page would open on the same saffron the app opens on.

On a 21:9 canvas a top-to-bottom ramp is a thin band of each colour, so it is
laid **radially**: yellow in the middle behind the words, vermillion at the
edges behind the devices.

- **The words sit on the yellow,** where dark type reads: deep brown
  `#3D1C04` (the ink already used on the saffron `3-search` panel). White on
  `#FF6F17` is under 3:1, so the type is never white.
- **Line 2 is in vermillion `#B8451E`,** not saffron. That keeps RigVeda's two
  tones, the second line in the accent, but on a saffron ground the accent has
  to be the darker end of the ramp.
- **The mark:** the ग tile would vanish into a saffron ground, so the tile gets
  a 6px cream rim (`#F6ECD8`) and a soft vermillion shadow. "BHAGAVAD GITA" is
  in deep brown, tracked as before.
- **The devices carry the contrast:** dark bezels with a deep vermillion
  shadow (`#7E2412`), so a saffron rail inside a screen still separates from
  a saffron ground: dark frame, then white page, then saffron rail.
- **A faint cloth texture,** from the existing `textured()`, so the ramp reads
  as dyed cloth rather than a software gradient.

Risk: the screenshot panel right under the header, `3-search`, is also
saffron. In the store the header is wide and the panel is a narrow card, and
the header's vermillion edges differ from the panel's flat saffron. Check this
in the Connect preview before upload. If it smears, `3-search` moves to the
sepia ground.

### New captures (none of the current `raw/` shots show the rail)

All captures come from the running app via a new `testCreativeCaptures` in
`ScreenshotUITests`, writing to `raw/creative/`. They use existing launch
flags only (`-openMenu`, `-showWordByWord`, `-resetSettings`, `-skipSplash`),
so the app does not change.

| File | Device | Screen |
| --- | --- | --- |
| `iphone-words-sa.png` | iPhone 18 Pro Max, upright | 2.47 in Sanskrit, word-by-word on, **rail open**, scrolled so the shloka is at the top and the first word pairs below it |
| `duo-words-sa.png` | iPhone Duo, open (hinge set by the test, as `DuoUITests` does) | the two-page spread: shloka, translation and meaning on the left page, **word-by-word on the right page** (the app's own split), rail open over the left page |
| `iphone-search.png` | iPhone 18 Pro Max | search for "karma" with the **rail open** beside the overlay (the rail stays while searching, see `RailUITests`) |

On the iPhone, word-by-word comes after the translation and meaning, so the
rule "words visible" is met in one of two ways (decision 2 below):

- **(a)** turn translation and meaning off in Settings for that shot, so the
  page is shloka, then words. That is a real reader setting.
- **(b)** leave them on and scroll until the shloka's last line is at the top,
  with the words below.

### Header (21:9) v2

```
 ┌───────────────────────────────────────────────────────────────────────┐
 │▓vermillion▓       ░░░░░ yellow ░░░░░                    ▓vermillion▓  │
 │ ╱rail│shloka╲     [ग] BHAGAVAD GITA                   ┌rail│shloka│words┐
 │ │rail│ कर्मणि │          ────                          │    │      │ कर्मणि │
 │ │rail│ words │     Every word of the Gita,             │    │      │ फलेषु │
 │ ╲rail│ ...  ╱      explained.            (vermillion)  └──────────────────┘
 └───────────────────────────────────────────────────────────────────────┘
```

- **Left:** iPhone, tilted −8°: rail, shloka, word pairs.
- **Right:** open Duo, tilted +6°, cropped so the **words page** is the part
  that shows, not the rail side.
- **Headline:** it should now say what the screens show (decision 1):
  1. **Every word of the Gita, / explained.** (recommended: the words are the
     new thing in the art)
  2. **All 700 verses, / word by word.**
  3. **All 700 verses, / in the original Sanskrit.** (v1's, kept)
- **Subline** (one line, Georgia, deep brown at 70%): "Sanskrit, translation,
  and the meaning of every word."

### Search results (3:2) v2

```
 ┌──────────────────────────────────────────────────────────┐
 │               [ग] BHAGAVAD GITA                           │
 │       Every word of the Gita, explained.                  │
 │   ┌rail│words┐  ┌rail│shloka │ words ┐  ┌rail│karma┐     │
 │   │    │     │  │    │       │       │  │    │     │     │
 │   └──────────┘  └──────────────────────┘  └──────────┘    │
 └──────────────────────────────────────────────────────────┘
```

- The same three-device layout as v1, now with the rail open on all three.
  The Duo is in the middle and largest.
- v1 left the top third empty, because the safe area sits low. v2 lets the
  ramp's yellow centre sit high, behind the headline, so the top is lit ground
  rather than dead space. The devices also grow about 15%, still kept inside
  the safe width.

### Build (v2)

1. Add `testCreativeCaptures` and run it on the iPhone 18 Pro Max and the Duo
   simulator. This is a UI test, so it is asked for first, and it writes into
   the repo only.
2. In `make_appstore_media.py`, replace `ink_ground` with `ramp_ground` (radial
   `GROUND_LIGHT`, plus `textured`), ink colours as above, and point
   `compose_creative` at `raw/creative/`. `check_safe` stays.
3. Re-render `creative/Gita_header_3840x1646.png` and
   `creative/Gita_search_3840x2560.png`, check the search tile at 25%
   (960 × 640), and compare against v1 before replacing it.

### Decisions for v2

1. **Headline:** "Every word of the Gita, explained." (recommended), "All 700
   verses, word by word.", or keep v1's.
2. **iPhone shot:** (a) translation and meaning off, so the words come right
   under the shloka (recommended: cleaner, and the words are the point), or (b)
   everything on, scrolled.
3. **Script on the screens:** Sanskrit with Hindi word meanings (recommended:
   the Devanagari is what no other app shows), or English with transliteration
   and English word meanings (readable by the English-speaking store).

---

## v1 (built)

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
