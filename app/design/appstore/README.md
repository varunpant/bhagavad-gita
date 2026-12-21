# App Store media — the brief

One home for store media, and this is it. There were two: an art-direction brief
at `app/design/media/README.md` that planned three platform sets and produced
none, and this folder, which has a pipeline and ships the files. The brief's
plan was to fold this folder into that one; it has gone the other way, because
this is the half that runs. Everything worth keeping from it is below.

Everything here is **captured from the running app**. No mock-ups, no invented
screens, no text the app cannot actually show. The only things composed are the
ground, the caption and the device frame.

| Set | Canvas | Shot on | State |
| --- | --- | --- | --- |
| iPhone 6.9" | 1290 × 2796 | iPhone 18 Pro Max simulator | **built** — `iphone-6.9/` |
| iPhone 6.5" | 1284 × 2778 | composed from the same captures | **built** — `iphone-6.5/` |
| iPad 13" | 2064 × 2752 portrait | iPad Pro 13-inch (M5) simulator | **built** — `ipad-13/` |
| iPhone Duo, closed | 1398 × 2034 | iPhone Duo simulator, folded | **built** — `duo-outer/` |
| iPhone Duo, open | 2853 × 2007 landscape | iPhone Duo simulator, open | **built** — `duo-inner/` |
| Preview video | 886 × 1920, ≤30s | iPhone 16 Pro Max simulator | **built** — `video/preview.mp4` |
| Header art (iOS 27) | 3840 × 1646, safe 1646 × 661 | `raw/creative/`, rendered by the appstore-creative skill from `creative-v6.json` | **built** — `creative/v6/{en,hi}/final/` |
| Search results art (iOS 27) | 3840 × 2560, safe 2168 × 1030 | same | **built** — `creative/v6/{en,hi}/final/` |
| Mac | 2880 × 1800 | the Mac app's own window, composed | **not built** |

**Portrait on iPad, not landscape.** The plan was landscape, for the one frame a
phone cannot show — rail, panel and reader together. The iPhone is locked to
portrait (`e4df93e`) and the iPad is not — it takes all four orientations, which
is what makes it a full-screen iPad app rather than a letterboxed phone one. The
set is portrait anyway: it is the shape the store shows a tablet in, and the
side-by-side story is tellable in portrait with the panel over the page.

The Mac canvas cannot be a screen grab: the display here is 2560 × 1080
ultrawide and App Store Connect wants 16:10. The window is captured and placed.

---

## The through-line

A reader opening the store page has one question — *is this a serious edition of
the Gita, or another quote app?* Every panel answers it the same way: by showing
the text, set properly, with the app's own furniture around it.

So the first panel of every set is the scripture itself, large, in Devanagari.
Nothing sells this app better than the shloka does.

The order after that is the same argument in every set:

1. **It is the real text.** Devanagari, the original.
2. **You will understand it.** English, word by word.
3. **You can find anything in it.** Search, instant, offline.
4. **It knows where you are.** Progress, streaks, goals.
5. **It is yours to keep and to give.** Bookmarks, share cards, widgets.

Platform sets differ in what they *emphasise*, never in what they claim:

- **iPhone** — the book in a pocket. One column, one verse, a thumb's reach.
- **iPad** — the whole book at once. The rail, a panel and the reader together.
- **Mac** — a desk edition. A window among windows, with room for the commentary.

---

## The panel design

One system across every set, so the listing reads as one product.

- **Ground.** The brand ramp, imported from `tools/make_brand.py` rather than
  repeated — yellow → amber → orange → deep vermillion, top to bottom. Never
  pink, never at the edge.
- **Caption.** Two lines, Georgia Bold, deep brown `#632206` with a pale lift
  beneath. Deep brown rather than white: the caption sits on the yellow end of
  the ramp, which is the one place white loses its contrast at carousel size.
  Two lines because three is a paragraph and nobody reads a paragraph here.
- **Device.** Rounded frame, soft warm shadow, running off the bottom edge of
  the panel. The screenshot is inset, never stretched. Frame width and corner
  radius are parameters — a 13" screen in a phone-shaped frame with phone-round
  corners reads as a stretched iPhone.
- **Everything is a fraction of the panel.** Type size, bezel, blur and offsets
  all scale with the canvas. They were once pixel constants tuned to a 1290-wide
  panel, and on a 2064-wide iPad panel the same numbers made a headline into a
  label.
- **Status bar.** 9:41, full bars, charged, on every shot — Apple's convention,
  and it stops two runs differing only in the clock.
- **Seeded state.** Progress shots use `-seedProgress`: chapter 1 finished, most
  of chapter 2, 85 verses read, a six-day streak. Plausible, and identical every
  run.
- **iPad is shot at extra-large reading size.** The column is capped at 680pt so
  a line never runs the width of the screen, which is right for reading and
  wrong for a store panel: at default size the page is a small block of text
  adrift in white. The size is a real setting, not a mock-up.

### What must never appear

- A Devanagari heading over an English subtitle, or the reverse. Every shot is
  wholly in one script — the app's own rule (`app/CLAUDE.md`, *Language
  consistency*), and the fastest way to look unfinished.
- The system share sheet. It is Apple's UI, not this app's; the share card is
  rendered directly from `ShareCard` instead.
- An empty progress panel, an empty bookmarks list, or a search with no results.
- Any verse the corpus does not contain, or a translation the app cannot show.

---

## Release 1.2 — ten panels per device, English and Hindi

`release-1.2/` is what gets uploaded for 1.2. One size per device (App Store
Connect scales it down to that device's smaller sizes):

| Folder | Size | Slot |
| --- | --- | --- |
| `release-1.2/iphone/{en,hi}/` | 1206 × 2622 | iPhone 6.3" (the 6.9" and 6.5" rows can use their own sets below) |
| `release-1.2/ipad/{en,hi}/` | 2064 × 2752 | iPad 13" |
| `release-1.2/duo/{en,hi}/` | 2007 × 2853 | iPhone Duo, open, upright (its opener is the open Duo on its side, two pages) |
| `release-1.2/video/` | 886 × 1920, 1200 × 1600 | the previews: iPhone and iPad carried over unchanged, plus `preview-duo.mp4` |

`preview-duo.mp4` (886 × 1920, the size App Store Connect takes for the Duo)
is the Duo through its three postures: closed on the front screen, half open
on its side as a two-page book, open flat. `--duo-video` makes it on the
simulator alone: it presses Device Hub's own Closed / Partially Open / Open
buttons through System Events while `testDuoTour` turns pages, and records
each screen in turn. Needs Device Hub showing the booted Duo, and the
terminal allowed under Privacy > Accessibility. Two simulator quirks it
works round: only one recording at a time per simulator (a stuck one clears
on reboot), and no frames at all while a screen is off.

**Caveat:** the two pages depend on the simulator being on its side. Neither
Device Hub's rotation nor XCUIDevice turned the app reliably; the take used
was recorded with the device left in landscape by an earlier run. If a new
take comes out upright, turn the Duo to Landscape Left in Device Hub first.

The panels, in order: the opener (iPhone: RigVeda's shared "Turn it sideways"
landing; iPad and Duo their own), all 700 verses in Sanskrit, Sanskrit and
English side by side, word by word in transliteration, transliteration beside
Hindi, translation and meaning (2.63), the contents, the share card, Progress,
badges. Every screen is the light theme. The grounds are the old set's five,
ordered so that no two neighbours match. Hindi captions are in the app's own
Noto Sans Devanagari.

    # captures: testReleaseCaptures on the iPhone, the iPad, and the open Duo
    #   (upright), into raw/release/<device>/
    # landing:  (RigVeda) design/store-template: node landing.mjs gita-release-en gita-release-hi
    .venv/bin/python tools/make_appstore_media.py --release

## iPhone — five panels

What is built, and the caption each carries:

| File | Caption | Screen |
| --- | --- | --- |
| `0-landing` | Turn it sideways. / Read it like a book. | Shared with RigVeda: the phone on its side showing 2.47 as two pages (`raw/6-spread-sanskrit.png`) over the same verse upright. Rendered by RigVeda's `design/store-template/landing.mjs`, at 6.9" and 6.5" |
| `1-sanskrit` | All 700 verses, / in the original Sanskrit | Reader at **2.47** in Devanagari — the verse the whole Gita is quoted for |
| `2-english` | Every word rendered / in English | The same 2.47 in English: transliteration, translation, meaning. Deliberately the same verse, so the pair reads as one page turned |
| `3-search` | Search the whole Gita / in an instant | Search overlay, `karma`, results filling the screen, keyboard dismissed |
| `4-progress` | See how far / you have come | The 12% ring over 85/701, the three figures, the first chapter cards |
| `5-card` | Share any verse / as a card | The 1080² share card, rendered by `ShareCard` itself — square, so it gets no device frame |

**One panel the brief asked for and this does not build:** a widgets panel —
the daily-verse and progress widgets arranged on the brand ground. It would
replace or follow `5-card`. Widget renders cannot be screenshotted out of the
extension, so it means drawing them, which is what `WelcomeDaily` already does
for the guide.

## iPad — the same five, shot on the tablet

Not the phone's captures scaled: the layout genuinely differs — the progress
panel goes to three chapter columns on a regular size class, and that different
picture is the argument for the iPad edition.

## iPhone Duo — two sets, one per screen

App Store Connect treats the Duo's two screens as two screenshot sizes.
Optional today; required from April 2027 for builds on the iOS 27.1 SDK.

- **Closed** (`duo-outer/`) is a phone, and gets the phone's five panels shot on
  its outer screen. The strip down the right edge is the system's own bar
  column, which the closed Duo really shows; it is not cropped away.
- **Open** (`duo-inner/`) leads with the reason the set exists: the reader as an
  open book, the shloka on one page and its meaning on the other, laid around
  the hinge. Shot on its side — the open Duo's natural way up — at
  extra-large text, for the same reason the iPad is. The first two captions
  are its own (`DUO_INNER_CAPTIONS`); the rest are the shared ones.

The fold has no `simctl` command. Set the pose in Device Hub (the three
buttons under the device: closed, book, open), then run the matching flag.
In a UI test `XCUIScreen.main` is the *outer* screen even while the Duo is
open, which is why captures go through `XCUIScreen.showing(app)`.

The Duo's runtime is a separate download from the ordinary iOS one — build
`24B91016s` for 27.2 — and an iPhone Duo device cannot be created on the
plain runtime ("Incompatible device").

## Mac — not built

Five panels planned: reader, contents beside the reader, search, progress, and
the share card beside the window. The window with rounded corners and a soft
warm shadow, floating on the brand ramp with the caption above it. Not
full-bleed: a Mac app is a *window*, and the frame is what says so. Nothing
captures a Mac window yet — `make_appstore_media.py` drives simulators.

---

## Making them

```bash
.venv/bin/python tools/make_appstore_media.py                 # stills + video
.venv/bin/python tools/make_appstore_media.py --stills-only
.venv/bin/python tools/make_appstore_media.py --ipad          # the 13" set
.venv/bin/python tools/make_appstore_media.py --duo-outer     # Duo, folded first
.venv/bin/python tools/make_appstore_media.py --duo-inner     # Duo, opened first
.venv/bin/python tools/make_appstore_media.py --compose-only  # redraw panels
.venv/bin/python tools/make_appstore_media.py --captions-only # redraw the video's captions
```

The capture recipes are all existing launch arguments — `-resetSettings`,
`-skipSplash`, `-startInEnglish`, `-immersive`, `-seedProgress`, `-forceTheme`,
`-forceTextSize`, `-showWordByWord`, `-openSearch`, `-openMenu`,
`-openContentsPanel`, `-openProgressPanel`, `-openBookmarksPanel` — so a new
panel needs no new debug surface in the app.

The captures themselves live in `GitaUITests/ScreenshotUITests`, which is **not**
part of the test suite: it drives the app and writes files. Read it first if a
panel is showing the wrong screen.

The preview video has its own shot list, in `video/preview-script.md`.

Guide art for the in-app welcome is a different job with a different pipeline —
`tools/make_welcome_art.py`, shooting into `app/design/media/welcome/`. It is not
store media and does not belong here.
