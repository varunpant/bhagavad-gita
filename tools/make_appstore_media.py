#!/usr/bin/env python3
"""Render the iPhone App Store media: five 6.9" panels and one preview video.

Nothing here is drawn by hand. The screens come out of the simulator, the share
card comes out of `ShareCard` itself, and this script only frames them:

    app/design/appstore/raw/          what the simulator and the renderer produced
    app/design/appstore/iphone-6.9/   the five 1290x2796 panels, ready to upload
    app/design/appstore/video/        preview.mp4, 886x1920

    .venv/bin/python tools/make_appstore_media.py

Stages, each skippable so a caption tweak does not mean a twelve-minute rerun:

    --skip-build     reuse the last test build
    --stills-only    capture and compose, no video
    --video-only     record the tour only
    --compose-only   just redraw the panels from what is already in raw/
    --ipad           the 13" iPad set instead
    --duo-outer      the iPhone Duo's closed screen, 1398x2034 (fold it first)
    --duo-inner      the iPhone Duo's open screen, 2853x2007 (open it first)
    --creative       the iOS 27 header and search-results art, from raw/

The capture itself lives in `app/Gita/GitaUITests/ScreenshotUITests.swift` —
read that first if a panel is showing the wrong screen. The brand ramp is
imported from `make_brand.py` rather than repeated, so the panels can never
drift from the icon.

Two sizes worth knowing:

  * iPhone 18 Pro Max is 1320x2868, and App Store Connect accepts that as 6.9".
    The panels are composed at 1290x2796 anyway — the other accepted 6.9" size,
    and the one the rest of this repository's notes use — because the shot is
    inset in a frame, so it is scaled either way.
  * 1290x2796 and 886x1920 are the same 0.4614 aspect, so the recording
    downscales to the preview size with no crop and no letterbox.
"""

from __future__ import annotations

import argparse
import base64
import os
import random
import re
import shutil
import signal
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_brand import GROUND_LIGHT, compose as brand_mark         # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
PROJECT = ROOT / "app" / "Gita"
OUT = ROOT / "app" / "design" / "appstore"
RAW = OUT / "raw"
PANELS = OUT / "iphone-6.9"
PANELS_65 = OUT / "iphone-6.5"
PANELS_IPAD = OUT / "ipad-13"
# The iPhone Duo's two screens are two separate screenshot sets in App Store
# Connect, each its own size. Closed, it is a phone; open, it is a book.
PANELS_DUO_OUTER = OUT / "duo-outer"
PANELS_DUO_INNER = OUT / "duo-inner"
VIDEO = OUT / "video"
# Outside the repository on purpose: a test build of this app is about a
# gigabyte, and the first version of this script put it under app/design/.
DERIVED = Path(tempfile.gettempdir()) / "gita-appstore-build"

# App Store Connect's 6.9" panel, and its preview video.
PANEL = (1290, 2796)
# The 6.5" set, for the row that predates it. Providing 6.9" is enough on its
# own — Connect scales it down for every smaller iPhone — but the 6.5" row is
# still on the page and refuses a 6.9" file, which reads as "the dimensions are
# wrong" rather than as "that is the wrong row". Composing both makes the
# question moot.
PANEL_65 = (1284, 2778)
# The 13" iPad panel. Required as soon as iPad stays in the app record, and the
# iPad Pro 13-inch (M4) simulator is exactly this many pixels in portrait, so
# the shot is placed rather than scaled.
PANEL_IPAD = (2064, 2752)
PREVIEW = (886, 1920)
# The Duo's panels: the outer screen upright, the inner one on its side —
# landscape is the open Duo's natural way up, and the two-page reader is the
# picture the set exists to show.
PANEL_DUO_OUTER = (1398, 2034)
PANEL_DUO_INNER = (2853, 2007)
# The iPad app preview. Same 0.75 aspect as the 13" simulator's portrait screen,
# so the recording downscales with no crop and no letterbox — the same luck the
# iPhone pair has.
PREVIEW_IPAD = (1200, 1600)

# The simulators to shoot on, newest runtime that has each.
DEVICE = "iPhone 18 Pro Max"
DEVICE_IPAD = "iPad Pro 13-inch (M5)"
DEVICE_DUO = "iPhone Duo"

SERIF_BOLD = "/System/Library/Fonts/Supplemental/Georgia Bold.ttf"
SERIF = "/System/Library/Fonts/Supplemental/Georgia.ttf"

# One panel per captured screen. The caption is the whole marketing message —
# two short lines, because three is a paragraph and nobody reads a paragraph in
# a store carousel.
# One panel per captured screen. The caption is the whole marketing message —
# two short lines, because three is a paragraph and nobody reads a paragraph in
# a store carousel.
STILLS = [
    ("1-sanskrit", "All 700 verses,\nin the original Sanskrit"),
    ("2-english", "Every word rendered\nin English"),
    ("3-search", "Search the whole Gita\nin an instant"),
    ("4-progress", "See how far\nyou have come"),
]

# A ground per panel, rather than the brand ramp five times.
#
# The ramp is the *app's* identity — the icon, the splash, the rail — and
# running it down every panel made the listing one long orange smear in which
# no single screen stood out. A carousel is read sideways, in a second, and it
# reads better as five distinct cards than as one repeated background.
#
# So each panel takes a ground from the book's own world instead: parchment,
# ink, saffron, vermillion, and the sepia the reader can actually choose. The
# brand still appears — it is one of the five, not all of them.
#
# Each entry is (top, bottom, ink), where ink is the caption colour, chosen for
# contrast against its own ground rather than one colour hoped to work on all.
CREAM = (0xF6, 0xEC, 0xD8)
DEEP_BROWN = (0x4A, 0x28, 0x0C)

PANEL_GROUNDS = {
    # The book itself: parchment, and the type that belongs on it.
    "1-sanskrit": ((0xF3, 0xE6, 0xCC), (0xE2, 0xCB, 0xA4), DEEP_BROWN),
    # Ink, for the page turned into English. The one dark panel in the set,
    # which is what stops five light ones reading as one.
    "2-english": ((0x2A, 0x22, 0x1C), (0x14, 0x10, 0x0C), CREAM),
    # Saffron: the brand, once.
    "3-search": ((0xF2, 0xA8, 0x3C), (0xD9, 0x6B, 0x15), (0x3D, 0x1C, 0x04)),
    # Vermillion, deeper than the ramp's end, for the panel about a long road.
    "4-progress": ((0xB8, 0x45, 0x1E), (0x7E, 0x24, 0x12), CREAM),
    # Sepia, which is a real setting in the app and the quietest of the five —
    # the right note for the card someone sends to a friend.
    "5-card": ((0xE8, 0xD9, 0xBE), (0xCF, 0xB8, 0x92), DEEP_BROWN),
}

CARD_PANEL = ("5-card", "Share any verse\nas a card")

# The open Duo leads with the book, so its first two captions say so. The rest
# of the argument is the same as on every other set.
DUO_INNER_CAPTIONS = {
    "1-sanskrit": "Unfold it, and read\nthe Gita like a book",
    "2-english": "The verse on one page,\nits meaning on the other",
}

# The preview's captions, one per beat of the tour, keyed by the name the tour
# records in `tour-timeline.json`. The copy lives here rather than in the test so
# it can be rewritten without rebuilding a test target — the test decides *when*
# a beat happens, this decides what it says. Two lines, same as the panels.
CAPTIONS = {
    "opening": "All 700 verses,\nin the original Sanskrit",
    "verse": "Translation, meaning,\nand every word explained",
    "language": "Read in Sanskrit\nor in English",
    "contents": "Every chapter, every verse —\nthe famous ones ringed in gold",
    "search": "Search by word, meaning\nor number — instantly, offline",
    "keep": "Keep a verse,\nor share it as a card",
    "progress": "Read at your own pace —\nthirty-five goals on the way",
}

# The closing card: the mark, the name, and the one line nothing else in the
# video says. Held long enough to survive being the poster frame and being what
# is on screen when the loop comes round again.
CARD_SECONDS = 2.4
CARD_LINES = ("No account. No ads. No tracking.", "Works offline.")

# App Store Connect takes 15-30s. The tour is paced for about 24s of app; this
# is the ceiling it is squeezed into if the simulator ran slow on the day.
FOOTAGE_MAX = 27.4
# Beyond this the squeeze is visible as hurry rather than as pace.
FASTEST = 1.25

# The caption band: clear of the frame's edges, and roomy around its own text.
CAPTION_MARGIN, CAPTION_PADDING = 40, 30


# --------------------------------------------------------------------- helpers


def run(command: list[str], **kwargs) -> subprocess.CompletedProcess:
    """Run a command, streaming nothing but keeping the output for diagnosis.

    Long silences are the failure mode this repository warns about, so every
    caller prints what it is about to do first.
    """
    return subprocess.run(command, capture_output=True, text=True, **kwargs)


def simulator(device: str = DEVICE) -> str:
    """The udid of the newest runtime installed for a named simulator."""
    listing = run(["xcrun", "simctl", "list", "devices", "available"]).stdout
    found = re.findall(rf"^\s+{re.escape(device)} \(([0-9A-F-]+)\)", listing, re.M)
    if not found:
        raise SystemExit(f"error: no {device} simulator installed")
    return found[-1]          # simctl lists runtimes oldest first


def boot(udid: str, device: str = DEVICE) -> None:
    print(f"booting {device} ({udid[:8]})")
    run(["xcrun", "simctl", "boot", udid])
    subprocess.run(["xcrun", "simctl", "bootstatus", udid, "-b"], check=False)
    # 9:41, full bars, charged. Apple's own convention, and it keeps two runs
    # from differing only in the clock.
    run([
        "xcrun", "simctl", "status_bar", udid, "override",
        "--time", "9:41",
        "--dataNetwork", "wifi", "--wifiMode", "active", "--wifiBars", "3",
        "--cellularMode", "active", "--cellularBars", "4",
        "--batteryState", "charged", "--batteryLevel", "100",
    ])


def xcodebuild(*arguments: str, env: dict | None = None) -> None:
    command = ["xcodebuild", "-scheme", "Gita", "-derivedDataPath", str(DERIVED), *arguments]
    print("  " + " ".join(command[:6]) + " …")
    result = subprocess.run(command, cwd=PROJECT, capture_output=True, text=True,
                            env={**os.environ, **(env or {})})
    if result.returncode != 0:
        tail = "\n".join(
            line for line in result.stdout.splitlines() if "error:" in line
        )[-4000:]
        raise SystemExit(f"error: xcodebuild failed\n{tail or result.stderr[-2000:]}")


# ------------------------------------------------------------------- capturing


def capture_stills(udid: str, landscape: bool = False) -> None:
    """All four screens in one run.

    Which theme each one is shot in is decided in the test itself, with
    `-forceTheme` — the app stores its own theme preference, so
    `simctl ui appearance` has no say once one has been written.
    """
    print("capturing screens" + (" in landscape" if landscape else ""))
    # `TEST_RUNNER_` variables reach the test process with the prefix taken
    # off; `ScreenshotUITests.setUp` turns the device to suit.
    xcodebuild("-destination", f"id={udid}", "test-without-building",
               *[f"-only-testing:GitaUITests/ScreenshotUITests/test{n}"
                 for n in ("1Sanskrit", "2English", "3Search", "4Progress")],
               env={"TEST_RUNNER_GITA_ORIENTATION": "landscape" if landscape else "portrait"})


def capture_card() -> None:
    """The share card, rendered by the app's own `ShareCard` on macOS.

    Tapping through to it in the simulator lands on the system share sheet,
    which is Apple's UI and not worth a panel. `ShareCardSampleTests` writes the
    real card to the test process's temporary directory and prints where.
    """
    print("rendering the share card")
    command = [
        "xcodebuild", "-scheme", "Gita", "-derivedDataPath", str(DERIVED),
        "-destination", "platform=macOS",
        "-only-testing:GitaTests/ShareCardSampleTests", "test",
    ]
    result = subprocess.run(command, cwd=PROJECT, capture_output=True, text=True)
    # Read off the log rather than from the file it names: the file is in the
    # test host's sandbox container, which macOS will not let a terminal open.
    english = re.findall(r"CARD_PNG english ([A-Za-z0-9+/=]+)", result.stdout)
    if not english:
        raise SystemExit("error: the share card was not rendered\n" + result.stdout[-2000:])
    (RAW / "5-card.png").write_bytes(base64.b64decode(english[-1]))


def app_appears(movie: Path) -> float:
    """The second at which the app takes the screen.

    Recording starts before the test harness has installed and launched
    anything, so every take opens on some seconds of Home Screen — a variable
    number of them, since it depends on how long the launch took. Trimming a
    fixed offset would drift.

    The splash is the brand ramp, and a full screen of saturated saffron happens
    nowhere else in the app or on the Home Screen, so the first frame that is
    overwhelmingly warm is the first frame of the app. Falls back to the start
    of the recording rather than guessing, if nothing matches.
    """
    step = 0.2
    frames = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(movie),
         "-vf", f"fps={1 / step},scale=32:64", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
        capture_output=True,
    ).stdout

    pixels = 32 * 64
    for index in range(len(frames) // (pixels * 3)):
        frame = frames[index * pixels * 3:(index + 1) * pixels * 3]
        red = sum(frame[0::3]) / pixels
        green = sum(frame[1::3]) / pixels
        blue = sum(frame[2::3]) / pixels
        if red > 200 and green > 110 and blue < 110:
            return index * step
    return 0.0


def record_video(udid: str, frame: tuple[int, int] = PREVIEW, name: str = "preview") -> None:
    """Record the scripted tour, then build the preview from it.

    `simctl io recordVideo` writes until it is interrupted, so it runs alongside
    the tour test and takes a SIGINT when the test is done — killing it outright
    leaves an unfinalised, unplayable file.
    """
    VIDEO.mkdir(parents=True, exist_ok=True)
    source = VIDEO / f"tour-{name}.mov"
    source.unlink(missing_ok=True)
    (RAW / "tour-timeline.json").unlink(missing_ok=True)

    print("recording the tour")
    recorder = subprocess.Popen(
        ["xcrun", "simctl", "io", udid, "recordVideo", "--codec", "h264",
         "--force", str(source)],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    try:
        xcodebuild("-destination", f"id={udid}",
                   "-only-testing:GitaUITests/ScreenshotUITests/test9Tour",
                   "test-without-building")
    finally:
        recorder.send_signal(signal.SIGINT)
        recorder.wait(timeout=60)

    build_preview(frame=frame, name=name)


def timeline() -> list[tuple[str, float, float]]:
    """The tour's beats as (name, start, end), in seconds from the app appearing.

    Written by the tour itself, because the sleeps in it are not the timings:
    every tap costs an animation and every query costs a layout pass, and by the
    last beat a guess made from the source is seconds out. The run measures
    itself and leaves the answer beside the recording.
    """
    written = RAW / "tour-timeline.json"
    if not written.exists():
        raise SystemExit(f"error: {written.relative_to(ROOT)} is missing — record first")

    import json
    entries = json.loads(written.read_text())
    beats = [(entry["name"], float(entry["at"]), float(entry.get("show", entry["at"])))
             for entry in entries]
    if len(beats) < 2 or beats[-1][0] != "end":
        raise SystemExit("error: the tour timeline is incomplete — the run did not finish")

    # A caption runs from its beat's payoff to the start of the next beat: the
    # taps that set a screen up are not what the caption is talking about.
    return [(name, show, beats[index + 1][1])
            for index, (name, _, show) in enumerate(beats[:-1])]


def build_preview(frame: tuple[int, int] = PREVIEW, name: str = "preview") -> None:
    """Trim, scale, caption, and hang the closing card off the end.

    Split from the recording on purpose: rewriting a caption is a fifteen-second
    job against the take already on disk, and re-shooting for it would be four
    minutes of simulator per word.
    """
    source = VIDEO / f"tour-{name}.mov"
    if not source.exists():
        raise SystemExit(f"error: {source.relative_to(ROOT)} is missing — record first")

    beats = timeline()
    start = app_appears(source)
    footage = beats[-1][2]

    # If the simulator ran slow, take the whole thing slightly faster rather
    # than cutting the last beat off. A tenth quicker reads as pace; a missing
    # progress screen reads as a shorter app.
    rate = max(1.0, footage / FOOTAGE_MAX)
    if rate > FASTEST:
        raise SystemExit(
            f"error: the tour ran {footage:.1f}s, which needs a {rate:.2f}x squeeze "
            f"to fit {FOOTAGE_MAX:.0f}s. Shorten the holds in test9Tour instead."
        )
    if rate > 1.0:
        print(f"  the tour ran {footage:.1f}s — taking it {rate:.2f}x faster")

    card = closing_card(frame=frame, name=f"closing-{name}")
    print(f"transcoding the preview, from {start:.1f}s "
          f"({footage / rate:.1f}s + {CARD_SECONDS:.1f}s card)")

    with tempfile.TemporaryDirectory() as scratch:
        bands: list[tuple[Path, float, float]] = []
        # Padded in at both ends, so a caption never straddles a transition.
        pad = 0.2
        # `beat`, not `name`: `name` is this function's own parameter — the one
        # the output file is named after — and reusing it here quietly renamed
        # the iPad preview after the last beat of the tour. It came out as
        # `progress.mp4`.
        for index, (beat, opens, closes) in enumerate(beats):
            text = CAPTIONS.get(beat)
            if text is None:
                continue
            band = caption_band(text, Path(scratch) / f"{index}.png", frame=frame)
            bands.append((band, opens / rate + pad,
                          max(closes / rate - pad, opens / rate + pad + 0.5)))

        length = footage / rate
        inputs = [
            "-ss", f"{start:.2f}", "-t", f"{footage:.2f}", "-i", str(source),
            "-loop", "1", "-t", f"{CARD_SECONDS}", "-i", str(card),
        ]
        for band, _, _ in bands:
            inputs += ["-loop", "1", "-t", f"{length:.2f}", "-i", str(band)]
        inputs += ["-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=44100"]

        steps = [
            f"[0:v]scale={frame[0]}:{frame[1]}:flags=lanczos,"
            f"setpts=PTS/{rate:.4f},fps=30,setsar=1[tour0]"
        ]
        for index, (_, opens, closes) in enumerate(bands):
            # The band sits clear of the home indicator, and clear of the top
            # third, where the verse reference and the rail live.
            steps.append(
                f"[tour{index}][{index + 2}:v]"
                f"overlay=x=(W-w)/2:y=H-h-150:"
                f"enable=between(t\\,{opens:.2f}\\,{closes:.2f})[tour{index + 1}]"
            )
        steps.append(f"[tour{len(bands)}]format=yuv420p[tour]")
        steps.append(
            f"[1:v]scale={frame[0]}:{frame[1]},fps=30,setsar=1,format=yuv420p[card]"
        )
        steps.append("[tour][card]concat=n=2:v=1:a=0[v]")

        # A silent stereo track is deliberate: App Store Connect rejects
        # previews with no audio stream at all.
        result = run([
            "ffmpeg", "-y", *inputs,
            "-filter_complex", ";".join(steps),
            "-map", "[v]", "-map", f"{len(bands) + 2}:a",
            "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p",
            "-b:v", "12M", "-c:a", "aac", "-b:a", "128k", "-shortest",
            "-movflags", "+faststart", str(VIDEO / f"{name}.mp4"),
        ])
    if result.returncode != 0:
        raise SystemExit("error: ffmpeg failed\n" + result.stderr[-2000:])


def caption_face(frame: tuple[int, int] = PREVIEW) -> ImageFont.FreeTypeFont:
    """The one size every caption is set in.

    Fitted to the longest line in `CAPTIONS` rather than to each caption
    separately: sized one at a time, a short line came out half again as big as
    a long one, and captions that change size between beats read as seven
    different designs rather than one.
    """
    k = frame[0] / PREVIEW[0]
    room = frame[0] - (CAPTION_MARGIN + CAPTION_PADDING) * 2 * k
    lines = [line for text in CAPTIONS.values() for line in text.split("\n")]
    for points in range(int(50 * k), int(29 * k), -2):
        face = ImageFont.truetype(SERIF_BOLD, points)
        if max(face.getbbox(line)[2] for line in lines) <= room:
            return face
    return ImageFont.truetype(SERIF_BOLD, int(30 * k))


def caption_band(text: str, into: Path,
                 frame: tuple[int, int] = PREVIEW) -> Path:
    """One caption, drawn as a band and saved as a transparent PNG.

    Drawn with Pillow rather than with ffmpeg's `drawtext`, for two reasons. The
    ffmpeg on this machine is built without freetype, so `drawtext` does not
    exist in it at all — and even where it does, this way the video's captions
    and the panels' captions come out of the same renderer, in the same face, on
    the same ground. One place to change how a caption looks.

    A band rather than bare letters on the page: over a paragraph of Devanagari,
    text alone half-disappears into the strokes behind it. Deep brown on the pale
    ground, the same pairing as the panels — white on the yellow end of the brand
    ramp is the one place it loses its contrast.
    """
    k = frame[0] / PREVIEW[0]
    padding, spacing = int(CAPTION_PADDING * k), int(14 * k)
    face = caption_face(frame)

    measure = ImageDraw.Draw(Image.new("RGB", (1, 1)))
    _, top, _, bottom = measure.multiline_textbbox((0, 0), text, font=face,
                                                   spacing=spacing)
    height = int(bottom - top) + padding * 2

    band = Image.new("RGBA", (frame[0] - int(CAPTION_MARGIN * 2 * k), height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(band)
    draw.rounded_rectangle([0, 0, band.width - 1, band.height - 1], radius=int(26 * k),
                           fill=(0xFF, 0xE7, 0xA8, 235))
    draw.multiline_text((band.width // 2, padding - top), text, font=face,
                        fill=(0x63, 0x22, 0x06, 255), anchor="ma",
                        align="center", spacing=spacing)
    band.save(into)
    return into


def closing_card(frame: tuple[int, int] = PREVIEW, name: str = "closing") -> Path:
    """The last frame: the mark on the brand ground, the name, the promise."""
    k = frame[0] / PREVIEW[0]
    card = ground(frame)
    side = int(360 * k)
    mark = brand_mark(side, GROUND_LIGHT)

    top = int(frame[1] * 0.30)
    left = (frame[0] - side) // 2
    drop(card, (left, top, side, side), int(80 * k))
    card.paste(mark, (left, top), rounded(mark.size, int(80 * k)))

    draw = ImageDraw.Draw(card)
    y = top + side + int(90 * k)
    for text, points, colour, gap in (
        ("Gita", 92, (0x63, 0x22, 0x06), 124),
        (CARD_LINES[0], 40, (0x7A, 0x2E, 0x08), 56),
        (CARD_LINES[1], 40, (0x7A, 0x2E, 0x08), 0),
    ):
        face = ImageFont.truetype(SERIF_BOLD if points == 92 else SERIF, int(points * k))
        draw.text((frame[0] // 2, y + int(3 * k)), text, font=face,
                  fill=(0xFF, 0xE7, 0xA8), anchor="ma")
        draw.text((frame[0] // 2, y), text, font=face, fill=colour, anchor="ma")
        y += int(gap * k)

    path = VIDEO / f"{name}.png"
    card.save(path)
    return path


# -------------------------------------------------------------------- drawing


def ground(size: tuple[int, int], stops: tuple = GROUND_LIGHT) -> Image.Image:
    """A vertical ramp over the whole panel."""
    small = Image.new("RGB", (1, len(stops)))
    for index, colour in enumerate(stops):
        small.putpixel((0, index), colour)
    return small.resize(size, Image.BICUBIC)


def textured(size: tuple[int, int], top: tuple, bottom: tuple) -> Image.Image:
    """A two-stop ground with a cloth in it.

    Flat gradients read as software; a ground with some tooth in it reads as
    paper, which is what a book's store page should look like. Two passes, both
    faint enough to be felt rather than seen:

      * **Warp** — slow vertical streaks, like a laid paper or a dyed cloth.
        Made by blurring one row of noise into columns, so the streaks run the
        full height without ever repeating exactly.
      * **Grain** — per-pixel noise at a couple of levels, which stops the
        gradient banding on a phone's screen. Banding is the one artefact a
        large flat area cannot hide.
    """
    panel = ground(size, (top, bottom))
    width, height = size
    seed = random.Random(0x6-0x1 + sum(top) + sum(bottom))

    # The warp: one row of noise, blurred sideways, stretched down the panel.
    row = Image.new("L", (width // 6, 1))
    row.putdata([seed.randint(96, 160) for _ in range(width // 6)])
    warp = row.resize((width, height), Image.BICUBIC).filter(ImageFilter.GaussianBlur(3))
    panel = Image.blend(panel, Image.composite(
        ImageEnhance.Brightness(panel).enhance(1.06), panel, warp
    ), 0.55)

    # The grain, at a strength that survives JPEG but never becomes a texture
    # anyone would name.
    grain = Image.new("L", (width // 2, height // 2))
    grain.putdata([seed.randint(118, 138) for _ in range((width // 2) * (height // 2))])
    grain = grain.resize(size, Image.BILINEAR)
    return Image.blend(panel, Image.composite(
        ImageEnhance.Brightness(panel).enhance(1.05), panel, grain
    ), 0.5)


def rounded(size: tuple[int, int], radius: int) -> Image.Image:
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1],
                                           radius=radius, fill=255)
    return mask


def scale(panel: Image.Image) -> float:
    """How much bigger this panel is than the 6.9" one everything was drawn for.

    The type size, the offsets, the bezel and the blur radius were all chosen
    against a 1290-wide panel. On a 2064-wide iPad panel the same pixel values
    are two thirds the size — a caption that looked like a headline becomes a
    label. Every one of them is multiplied through this instead.
    """
    # The short side, so a landscape panel is not given type sized for a
    # panel half again as wide. Upright panels are unchanged by it.
    return min(panel.width, panel.height) / PANEL[0]


def drop(panel: Image.Image, box: tuple[int, int, int, int], radius: int) -> None:
    """A soft shadow under a rounded shape, blurred rather than stacked — the
    same reason `make_brand.glow` is computed: stacked outlines band."""
    left, top, width, height = box
    k = scale(panel)
    shadow = Image.new("L", panel.size, 0)
    ImageDraw.Draw(shadow).rounded_rectangle(
        [left, top + 26 * k, left + width, top + height + 26 * k],
        radius=radius, fill=150,
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(46 * k))
    panel.paste(Image.new("RGB", panel.size, (0x6B, 0x22, 0x06)), (0, 0), shadow)


def caption(panel: Image.Image, text: str, ink: tuple = (0x63, 0x22, 0x06)) -> int:
    """Two centred lines at the top. Returns the y the artwork may start at."""
    k = scale(panel)
    draw = ImageDraw.Draw(panel)
    face = ImageFont.truetype(SERIF_BOLD, int(88 * k))
    top = int(186 * k)
    spacing = int(26 * k)

    # The ink is chosen per panel, against that panel's own ground: cream on the
    # dark and the vermillion, deep brown on the parchment and the saffron. One
    # colour for all five is one colour that is wrong on two of them.
    #
    # The line under the letters is a lift, not a shadow — it separates them
    # from the ground without a halo — so it leans the opposite way from the
    # ink: dark under pale type, pale under dark type.
    lift = (0x00, 0x00, 0x00, 60) if sum(ink) > 380 else (0xFF, 0xFF, 0xFF, 70)
    shadow = Image.new("RGBA", panel.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).multiline_text(
        (panel.width // 2, top + int(3 * k)), text, font=face,
        fill=lift, anchor="ma", align="center", spacing=spacing,
    )
    panel.paste(Image.alpha_composite(panel.convert("RGBA"), shadow).convert("RGB"), (0, 0))

    for offset, fill in (((0, 0), ink),):
        draw.multiline_text(
            (panel.width // 2 + offset[0], top + offset[1]), text, font=face,
            fill=fill, anchor="ma", align="center", spacing=spacing,
        )

    _, _, _, bottom = draw.multiline_textbbox((panel.width // 2, top), text,
                                              font=face, anchor="ma", spacing=spacing)
    return int(bottom)


def device_panel(shot: Image.Image, text: str, size: tuple[int, int] = PANEL,
                 across: float = 0.72, corner: float = 0.105,
                 palette: tuple | None = None, whole: bool = False) -> Image.Image:
    """A screenshot in a device, running off the bottom edge of the panel.

    `across` and `corner` are what make the same drawing work for a tablet: an
    iPad is wider in proportion and its corners are far less round, and a 13"
    shot in a phone-shaped frame with phone-sized corners reads as a phone
    someone stretched.
    """
    top_colour, bottom_colour, ink = palette or PANEL_GROUNDS["1-sanskrit"]
    panel = textured(size, top_colour, bottom_colour)
    k = scale(panel)
    top = caption(panel, text, ink=ink) + int(96 * k)

    width = int(size[0] * across)
    height = int(width * shot.height / shot.width)
    if whole:
        # A screen on its side is shown whole, centred in what is left under
        # the caption. Running a landscape screen off the foot — right for a
        # tall phone, whose top half is the point — cut the open Duo's two
        # pages in half.
        room = size[1] - top - int(80 * k)
        if height > room:
            height = room
            width = int(height * shot.width / shot.height)
        top += (size[1] - top - height) // 2 - int(20 * k)
    bezel, radius = int(16 * k), int(width * corner)

    left = (size[0] - width) // 2
    drop(panel, (left, top, width, height), radius)

    body = Image.new("RGB", (width, height), (0x1A, 0x14, 0x12))
    inner = shot.resize((width - bezel * 2, height - bezel * 2), Image.LANCZOS)
    body.paste(inner, (bezel, bezel), rounded(inner.size, radius - bezel))
    panel.paste(body, (left, top), rounded(body.size, radius))
    return panel


def card_panel(card: Image.Image, text: str, size: tuple[int, int] = PANEL,
               palette: tuple | None = None) -> Image.Image:
    """The share card is square and is its own artwork — no phone around it."""
    top_colour, bottom_colour, ink = palette or PANEL_GROUNDS["5-card"]
    panel = textured(size, top_colour, bottom_colour)
    top = caption(panel, text, ink=ink)

    # The square is sized to the space under the caption as well as to the
    # width, or on a landscape panel it runs off the foot.
    side = int(min(size[0] * 0.80, (size[1] - top) * 0.82))
    radius = int(side * 0.06)
    left = (size[0] - side) // 2
    top += (size[1] - top - side) // 2           # centred in what is left

    drop(panel, (left, top, side, side), radius)
    square = card.resize((side, side), Image.LANCZOS)
    panel.paste(square, (left, top), rounded(square.size, radius))
    return panel


def compose_ipad() -> None:
    """The 13" iPad panels, from the iPad captures.

    Kept apart from the iPhone sets because the shots are different files: an
    iPad screen is not an iPhone screen scaled, and the panel has to show the
    app as it lays itself out on a tablet or the panel is a lie.
    """
    shots = RAW / "ipad"
    if not (shots / "1-sanskrit.png").exists():
        raise SystemExit("error: no iPad captures — run with --ipad first")

    PANELS_IPAD.mkdir(parents=True, exist_ok=True)
    print(f"  {PANELS_IPAD.name}")
    for name, text in STILLS:
        source = shots / f"{name}.png"
        if not source.exists():
            raise SystemExit(f"error: {source.relative_to(ROOT)} is missing")
        panel = device_panel(Image.open(source).convert("RGB"), text, PANEL_IPAD,
                             across=0.78, corner=0.038, palette=PANEL_GROUNDS[name])
        panel.save(PANELS_IPAD / f"{name}.png")
        print(f"    {name}")

    # The share card is the app's own artwork at any size, so the iPad panel
    # uses the same render as the iPhone one rather than a second copy of it.
    name, text = CARD_PANEL
    card = RAW / "5-card.png"
    if card.exists():
        card_panel(Image.open(card).convert("RGB"), text, PANEL_IPAD,
                   palette=PANEL_GROUNDS[name]).save(PANELS_IPAD / f"{name}.png")
        print(f"    {name}")


def capture_ipad(udid: str) -> None:
    capture_set(udid, "ipad")


def capture_set(udid: str, folder: str, landscape: bool = False) -> None:
    """The same four screens, on a tablet, kept in their own folder.

    The tests write to `raw/<name>.png` whatever they are running on, so the two
    devices collide twice over: the iPad run overwrites the iPhone captures on
    its way past, and moving its own results into `raw/ipad/` afterwards then
    takes those files away altogether. The first iPad run did exactly that and
    the iPhone shots had to come back out of git.

    So the iPhone captures are held aside for the length of the run and put
    back. Belt and braces against a half-finished run: the restore is in a
    `finally`.
    """
    held = Path(tempfile.mkdtemp(prefix="gita-iphone-shots-"))
    for name, _ in STILLS:
        shot = RAW / f"{name}.png"
        if shot.exists():
            shutil.copy2(shot, held / f"{name}.png")

    shots = RAW / folder
    shots.mkdir(parents=True, exist_ok=True)
    try:
        capture_stills(udid, landscape=landscape)
        for name, _ in STILLS:
            (RAW / f"{name}.png").replace(shots / f"{name}.png")
    finally:
        for kept in held.iterdir():
            shutil.copy2(kept, RAW / kept.name)
        shutil.rmtree(held, ignore_errors=True)


def upright(shot: Image.Image, landscape: bool, turn: int = 90) -> Image.Image:
    """A landscape screen arrives as the portrait framebuffer it was drawn
    into, turned on its side; stand it up the way the reader saw it.

    Which way it is turned depends on how the panel is mounted in the device:
    an iPhone's comes back a quarter turn one way, the open Duo's inner
    screen the other — `turn` says which."""
    if landscape and shot.height > shot.width:
        return shot.rotate(turn, expand=True)
    return shot


def compose_duo(folder: str, out: Path, size: tuple[int, int], landscape: bool) -> None:
    """One of the Duo's two sets, from its own captures.

    The open screen is shown on its side in a landscape panel, a little
    narrower across than the phone so the two-line caption has room above it;
    its corners are rounder than an iPad's and squarer than a phone's.
    """
    shots = RAW / folder
    if not (shots / "1-sanskrit.png").exists():
        raise SystemExit(f"error: no captures in raw/{folder} — run --{folder} first")

    out.mkdir(parents=True, exist_ok=True)
    print(f"  {out.name}")
    for name, text in STILLS:
        source = shots / f"{name}.png"
        if not source.exists():
            raise SystemExit(f"error: {source.relative_to(ROOT)} is missing")
        shot = upright(Image.open(source).convert("RGB"), landscape, turn=-90)
        caption_text = DUO_INNER_CAPTIONS.get(name, text) if landscape else text
        panel = device_panel(shot, caption_text, size,
                             across=0.74 if landscape else 0.72,
                             corner=0.05 if landscape else 0.09,
                             palette=PANEL_GROUNDS[name], whole=landscape)
        panel.save(out / f"{name}.png")
        print(f"    {name}")

    name, text = CARD_PANEL
    card = RAW / "5-card.png"
    if card.exists():
        card_panel(Image.open(card).convert("RGB"), text, size,
                   palette=PANEL_GROUNDS[name]).save(out / f"{name}.png")
        print(f"    {name}")


def compose() -> None:
    """Both iPhone sets, from the same captures.

    Composed at each size rather than resized from the larger: the caption face
    and the phone's corner radius are in points, so a resize would leave the
    6.5" set slightly softer and slightly differently proportioned than the one
    beside it.
    """
    for folder, size in ((PANELS, PANEL), (PANELS_65, PANEL_65)):
        folder.mkdir(parents=True, exist_ok=True)
        print(f"  {folder.name}")
        for name, text in STILLS:
            source = RAW / f"{name}.png"
            if not source.exists():
                raise SystemExit(
                    f"error: {source.relative_to(ROOT)} is missing — capture first"
                )
            shot = Image.open(source).convert("RGB")
            device_panel(shot, text, size,
                         palette=PANEL_GROUNDS[name]).save(folder / f"{name}.png")
            print(f"    {name}")

        name, text = CARD_PANEL
        source = RAW / "5-card.png"
        if source.exists():
            card = Image.open(source).convert("RGB")
            card_panel(card, text, size,
                       palette=PANEL_GROUNDS[name]).save(folder / f"{name}.png")
            print(f"    {name}")


# -------------------------------------------------------------------- creative
#
# iOS 27's Header and Search Results art (plan: app/design/appstore/creative-plan.md,
# v2). The ground is the rail's own ramp, laid radially: yellow in the middle
# behind the words, vermillion at the edges behind the devices. Every screen
# shows the rail open, and the reader screens show the words explained.

CREATIVE = OUT / "creative"
CREATIVE_RAW = RAW / "creative"
HEADER = (3840, 1646)
HEADER_SAFE = (1097, 493, 1097 + 1646, 493 + 661)
SEARCH = (3840, 2560)
SEARCH_SAFE = (836, 765, 836 + 2168, 765 + 1030)
HEADLINE = ("Every word of the Gita,", "explained.")
SUBLINE = "Sanskrit, translation, and the meaning of every word."
INK = (0x3D, 0x1C, 0x04)            # the saffron panel's own ink
ACCENT = (0xB8, 0x45, 0x1E)         # the ramp's dark end, readable on yellow
SHADOW = (0x7E, 0x24, 0x12)         # under the devices, so a saffron rail separates


def ramp_ground(size: tuple[int, int], centre: tuple[float, float] = (0.5, 0.5),
                reach: tuple[float, float] = (0.62, 0.95)) -> Image.Image:
    """`GROUND_LIGHT`, the rail's ramp, from yellow at `centre` out to
    vermillion, as an ellipse `reach` of the canvas across. Grain on top, so
    a large smooth ramp does not band on a phone's screen."""
    import numpy as np
    width, height = size
    xs = (np.arange(width) / width - centre[0]) / reach[0]
    ys = (np.arange(height) / height - centre[1]) / reach[1]
    distance = np.clip(np.sqrt(xs[None, :] ** 2 + ys[:, None] ** 2), 0, 1)
    stops = np.array(GROUND_LIGHT, dtype=float)
    position = distance * (len(stops) - 1)
    low = np.floor(position).astype(int).clip(0, len(stops) - 2)
    t = (position - low)[..., None]
    rgb = stops[low] * (1 - t) + stops[low + 1] * t
    grain = np.random.default_rng(7).normal(0, 2.2, (height, width, 1))
    return Image.fromarray((rgb + grain).clip(0, 255).astype("uint8"), "RGB")


def tracked(draw: ImageDraw.ImageDraw, xy: tuple[int, int], text: str,
            face: ImageFont.FreeTypeFont, fill: tuple, tracking: float) -> int:
    """Spaced caps, left-anchored at the vertical middle; returns the width."""
    x, y = xy
    gap = face.size * tracking
    for letter in text:
        draw.text((x, y), letter, font=face, fill=fill, anchor="lm")
        x += face.getlength(letter) + gap
    return int(x - gap - xy[0])


def mark_row(canvas: Image.Image, centre_x: int, top: int, tile: int) -> int:
    """The ग tile, rimmed in cream so it holds on a saffron ground, beside
    "BHAGAVAD GITA"; centred, returns the row's bottom."""
    draw = ImageDraw.Draw(canvas)
    face = ImageFont.truetype(SERIF_BOLD, int(tile * 0.36))
    name, tracking, gap = "BHAGAVAD GITA", 0.2, int(tile * 0.32)
    name_width = sum(face.getlength(c) for c in name) + face.size * tracking * (len(name) - 1)
    left = int(centre_x - (tile + gap + name_width) / 2)
    rim, radius = max(4, tile // 18), int(tile * 0.225)
    shadow = Image.new("L", canvas.size, 0)
    ImageDraw.Draw(shadow).rounded_rectangle(
        [left - rim, top - rim + tile // 14, left + tile + rim, top + tile + rim + tile // 14],
        radius=radius + rim, fill=120)
    canvas.paste(Image.new("RGB", canvas.size, SHADOW), (0, 0),
                 shadow.filter(ImageFilter.GaussianBlur(tile // 8)))
    draw.rounded_rectangle([left - rim, top - rim, left + tile + rim, top + tile + rim],
                           radius=radius + rim, fill=CREAM)
    canvas.paste(brand_mark(tile, GROUND_LIGHT).convert("RGB"), (left, top),
                 rounded((tile, tile), radius))
    tracked(draw, (left + tile + gap, top + tile // 2), name, face, INK, tracking)
    return top + tile


def fit(lines: tuple[str, ...], width: int, start: int) -> ImageFont.FreeTypeFont:
    size = start
    while size > 40:
        face = ImageFont.truetype(SERIF_BOLD, size)
        if max(face.getlength(line) for line in lines) <= width:
            return face
        size -= 4
    return ImageFont.truetype(SERIF_BOLD, size)


def message(canvas: Image.Image, safe: tuple, lines: tuple[str, ...], tile: int,
            start: int, subline: bool = True) -> tuple:
    """Mark, rule, headline and subline, centred in `safe`. The headline's
    last line, or on one line the part after the comma, is in the accent.
    Returns the bounding box of what was drawn, for the safe-area check."""
    draw = ImageDraw.Draw(canvas)
    centre = (safe[0] + safe[2]) // 2
    face = fit(lines, safe[2] - safe[0] - 60, start)
    sub_face = ImageFont.truetype(SERIF, int(face.size * 0.34))
    line_h = int(face.size * 1.14)
    rule_gap, sub_gap = int(face.size * 0.42), int(face.size * 0.36)
    block = (tile + rule_gap * 2 + 4 + line_h * len(lines)
             + (sub_gap + sub_face.size if subline else 0))
    top = safe[1] + (safe[3] - safe[1] - block) // 2

    y = mark_row(canvas, centre, top, tile) + rule_gap
    rule_w = int(face.size * 0.6)
    draw.rectangle([centre - rule_w // 2, y, centre + rule_w // 2, y + max(4, face.size // 40)],
                   fill=ACCENT)
    y += rule_gap
    if len(lines) == 1:
        plain, accent = lines[0].split(", ", 1)
        plain += ", "
        left = centre - int(face.getlength(plain + accent)) // 2
        draw.text((left, y), plain, font=face, fill=INK, anchor="la")
        draw.text((left + int(face.getlength(plain)), y), accent, font=face, fill=ACCENT, anchor="la")
        y += line_h
    else:
        for index, line in enumerate(lines):
            draw.text((centre, y), line, font=face,
                      fill=ACCENT if index == len(lines) - 1 else INK, anchor="ma")
            y += line_h
    if subline:
        soft = tuple(int(c * 0.7 + w * 0.3) for c, w in zip(INK, GROUND_LIGHT[0]))
        draw.text((centre, y + sub_gap - int(face.size * 0.1)), SUBLINE, font=sub_face,
                  fill=soft, anchor="ma")
        y += sub_gap + sub_face.size
    return (safe[0], top, safe[2], y)


def framed(shot: Image.Image, width: int, corner: float) -> Image.Image:
    """A capture in a plain dark bezel, as RGBA with its rounded corners clear."""
    height = int(width * shot.height / shot.width)
    bezel, radius = max(10, int(width * 0.022)), int(width * corner)
    body = Image.new("RGBA", (width, height), (0x1A, 0x14, 0x12, 255))
    inner = shot.resize((width - bezel * 2, height - bezel * 2), Image.LANCZOS)
    body.paste(inner, (bezel, bezel), rounded(inner.size, max(1, radius - bezel)))
    body.putalpha(rounded(body.size, radius))
    return body


def place(canvas: Image.Image, device: Image.Image, centre: tuple[int, int], angle: float) -> None:
    """Rotate, cast a soft deep-vermillion shadow, and paste by the centre."""
    turned = device.rotate(angle, resample=Image.BICUBIC, expand=True)
    x, y = centre[0] - turned.width // 2, centre[1] - turned.height // 2
    shadow = Image.new("L", canvas.size, 0)
    alpha = turned.getchannel("A").point(lambda v: v * 0.8)
    shadow.paste(alpha, (x, y + int(turned.height * 0.03)), alpha)
    shadow = shadow.filter(ImageFilter.GaussianBlur(min(canvas.size) * 0.03))
    canvas.paste(Image.new("RGB", canvas.size, SHADOW), (0, 0), shadow)
    canvas.paste(turned, (x, y), turned)


def check_safe(name: str, drawn: tuple, safe: tuple, size: tuple[int, int]) -> None:
    print(f"    {name}: canvas {size[0]}x{size[1]}, safe {safe}, message {drawn}")
    if drawn[0] < safe[0] or drawn[1] < safe[1] or drawn[2] > safe[2] or drawn[3] > safe[3]:
        raise SystemExit(f"error: {name}'s message leaves its safe area")


def compose_creative() -> None:
    """From `raw/creative/`, which `ScreenshotUITests.testCreativeCaptures` writes.

    The iPhone reader always sits on the right and runs off the canvas's right
    edge: with the rail open the page slides 72pt aside rather than narrowing,
    so its right edge is cut off on screen, and this keeps that edge out of the
    picture."""
    def shot(name: str) -> Image.Image:
        path = CREATIVE_RAW / f"{name}.png"
        if not path.exists():
            raise SystemExit(f"error: {path.relative_to(ROOT)} is missing — run testCreativeCaptures")
        return Image.open(path).convert("RGB")

    words, contents = shot("iphone-words-sa"), shot("iphone-contents-sa")
    duo = shot("duo-words-sa")
    duo = upright(duo, duo.height > duo.width and DUO_SPREAD, turn=-90)
    duo_corner = 0.05 if duo.width > duo.height else 0.07
    CREATIVE.mkdir(parents=True, exist_ok=True)
    print(f"  {CREATIVE.name}")

    # Header, 21:9: the open Duo leans in from the left, the iPhone from the
    # right, both bled off their edges so a crop trims bezel, not text.
    canvas = ramp_ground(HEADER)
    duo_width = 1500 if duo.width > duo.height else 1050
    place(canvas, framed(duo, duo_width, duo_corner), (380 if duo.width > duo.height else 520, 900), -6)
    place(canvas, framed(words, 880, 0.13), (3640, 1000), 8)
    drawn = message(canvas, HEADER_SAFE, HEADLINE, tile=118, start=170)
    check_safe("header", drawn, HEADER_SAFE, HEADER)
    canvas.save(CREATIVE / "Gita_header_3840x1646.png")

    # Search results, 3:2: the message high, where the ramp is yellow, and
    # three devices across: Contents, the Duo largest in the middle, the reader
    # off the right edge.
    canvas = ramp_ground(SEARCH, centre=(0.5, 0.36), reach=(0.6, 0.85))
    safe = SEARCH_SAFE
    drawn = message(canvas, (safe[0], safe[1], safe[2], safe[1] + 380),
                    (" ".join(HEADLINE).rstrip("."),), tile=104, start=130, subline=False)
    top = drawn[3] + 80
    centre_x = (safe[0] + safe[2]) // 2
    left_phone, right_phone = framed(contents, 640, 0.13), framed(words, 640, 0.13)
    middle = framed(duo, 1600 if duo.width > duo.height else 1120, duo_corner)
    place(canvas, left_phone, (700, top + left_phone.height // 2 + 30), -5)
    place(canvas, right_phone, (3580, top + right_phone.height // 2 + 30), 5)
    place(canvas, middle, (centre_x, top + middle.height // 2), 0)
    check_safe("search", drawn, SEARCH_SAFE, SEARCH)
    canvas.save(CREATIVE / "Gita_search_3840x2560.png")


# The open Duo's capture is a spread only when the simulator was turned on its
# side in Device Hub first; held upright it is one page, shown upright.
DUO_SPREAD = False


# ------------------------------------------------------------------------ main


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--skip-build", action="store_true")
    parser.add_argument("--stills-only", action="store_true")
    parser.add_argument("--video-only", action="store_true")
    parser.add_argument("--compose-only", action="store_true")
    parser.add_argument("--captions-only", action="store_true",
                        help="rebuild preview.mp4 from the tour already recorded")
    parser.add_argument("--ipad", action="store_true",
                        help="shoot and compose the 13\" iPad panels instead")
    parser.add_argument("--duo-outer", action="store_true",
                        help="shoot the iPhone Duo's closed screen (fold it in the simulator first)")
    parser.add_argument("--duo-inner", action="store_true",
                        help="shoot the iPhone Duo's open screen (open it in the simulator first)")
    parser.add_argument("--ipad-video", action="store_true",
                        help="record the iPad app preview (1200x1600)")
    parser.add_argument("--creative", action="store_true",
                        help="compose the iOS 27 header and search-results art from raw/")
    options = parser.parse_args()

    RAW.mkdir(parents=True, exist_ok=True)

    if options.creative:
        compose_creative()
        print(f"\ncreative -> {CREATIVE.relative_to(ROOT)}")
        return

    if options.compose_only:
        compose()
        if (RAW / "ipad" / "1-sanskrit.png").exists():
            compose_ipad()
        if (RAW / "duo-outer" / "1-sanskrit.png").exists():
            compose_duo("duo-outer", PANELS_DUO_OUTER, PANEL_DUO_OUTER, landscape=False)
        if (RAW / "duo-inner" / "1-sanskrit.png").exists():
            compose_duo("duo-inner", PANELS_DUO_INNER, PANEL_DUO_INNER, landscape=True)
        return

    if options.duo_outer or options.duo_inner:
        inner = options.duo_inner
        folder = "duo-inner" if inner else "duo-outer"
        # The fold has no simctl command: the pose is set in the simulator's
        # own window, and the script shoots whichever screen the app is on.
        udid = simulator(DEVICE_DUO)
        boot(udid, DEVICE_DUO)
        if not options.skip_build:
            print("building for testing")
            xcodebuild("-destination", f"id={udid}", "build-for-testing")
        capture_set(udid, folder, landscape=inner)
        capture_card()
        print("composing panels")
        compose_duo(folder, PANELS_DUO_INNER if inner else PANELS_DUO_OUTER,
                    PANEL_DUO_INNER if inner else PANEL_DUO_OUTER, landscape=inner)
        print(f"\npanels -> {(PANELS_DUO_INNER if inner else PANELS_DUO_OUTER).relative_to(ROOT)}")
        return

    if options.captions_only:
        return build_preview()

    if options.ipad_video:
        udid = simulator(DEVICE_IPAD)
        boot(udid, DEVICE_IPAD)
        if not options.skip_build:
            print("building for testing")
            xcodebuild("-destination", f"id={udid}", "build-for-testing")
        # The same tour, on a tablet. The iPad's portrait screen is 2064x2752,
        # which is the same 0.75 aspect as the 1200x1600 App Store asks for —
        # so this downscales with no crop and no letterbox, the same luck the
        # iPhone pair has.
        record_video(udid, frame=PREVIEW_IPAD, name="preview-ipad")
        print(f"\nvideo -> {(VIDEO / 'preview-ipad.mp4').relative_to(ROOT)}")
        return

    if options.ipad:
        udid = simulator(DEVICE_IPAD)
        boot(udid, DEVICE_IPAD)
        if not options.skip_build:
            print("building for testing")
            xcodebuild("-destination", f"id={udid}", "build-for-testing")
        capture_ipad(udid)
        print("composing panels")
        compose_ipad()
        print(f"\npanels -> {PANELS_IPAD.relative_to(ROOT)}")
        return

    udid = simulator()
    boot(udid)

    if not options.skip_build:
        print("building for testing")
        xcodebuild("-destination", f"id={udid}", "build-for-testing")

    if not options.video_only:
        capture_stills(udid)
        capture_card()
        print("composing panels")
        compose()

    if not options.stills_only:
        record_video(udid)

    print(f"\npanels -> {PANELS.relative_to(ROOT)} and {PANELS_65.relative_to(ROOT)}")
    print(f"video  -> {(VIDEO / 'preview.mp4').relative_to(ROOT)}")


if __name__ == "__main__":
    main()
