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
    --mac            the Mac app's own window, 1440x900, English and Hindi, into
                     release-1.2/mac/ (real screenshots: no ground, no caption)
    --mac-video      the Mac preview, 1920x1080, recorded from the window
    --duo-outer      the iPhone Duo's closed screen, 1398x2034 (fold it first)
    --duo-inner      the iPhone Duo's open screen, 2853x2007 (open it first)
    --duo-video      the iPhone Duo's preview, 886x1920: closed, half open, open
                     (Device Hub open on the Duo; it folds it and records)
    --release        this release's sets (iPhone 1206x2622, iPad 2064x2752, Duo
                     2007x2853), English and Hindi, from raw/release/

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
import time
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
# This release's sets, one size per device, English and Hindi. App Store Connect
# scales each down to that device's smaller sizes.
RELEASE = OUT / "release-1.2"
RELEASE_SIZES = {"iphone": (1206, 2622), "ipad": (2064, 2752), "duo": (2007, 2853)}
DEVANAGARI_FACE = PROJECT / "Gita" / "Resources" / "Fonts" / "NotoSansDevanagari-Variable.ttf"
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
    # The Hindi store page shows the card the reader gets in Sanskrit.
    sanskrit = re.findall(r"CARD_PNG sanskrit ([A-Za-z0-9+/=]+)", result.stdout)
    if sanskrit:
        (RAW / "5-card-sanskrit.png").write_bytes(base64.b64decode(sanskrit[-1]))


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
    # Drawn for a tall phone. On a landscape frame — the Mac's — the same
    # drawing is scaled to the height instead and starts higher, or the mark
    # and three lines run off the foot.
    landscape = frame[0] > frame[1]
    k = frame[1] / 1300 if landscape else frame[0] / PREVIEW[0]
    card = ground(frame)
    side = int(360 * k)
    mark = brand_mark(side, GROUND_LIGHT)

    top = int(frame[1] * (0.20 if landscape else 0.30))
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


def caption_font(size: int, devanagari: bool = False) -> ImageFont.FreeTypeFont:
    """Georgia Bold, or for Devanagari the app's own Noto Sans at its heaviest
    weight: Georgia has no Devanagari, and a fallback face would not match."""
    if not devanagari:
        return ImageFont.truetype(SERIF_BOLD, size)
    face = ImageFont.truetype(str(DEVANAGARI_FACE), size)
    face.set_variation_by_axes([800])
    return face


def caption(panel: Image.Image, text: str, ink: tuple = (0x63, 0x22, 0x06),
            devanagari: bool = False) -> int:
    """Two centred lines at the top. Returns the y the artwork may start at.

    The type is 88pt-at-1290 unless a line would run past 90% of the panel's
    width, in which case it steps down until the longest line fits."""
    k = scale(panel)
    draw = ImageDraw.Draw(panel)
    size = int(88 * k)
    face = caption_font(size, devanagari)
    while size > 40 and max(draw.textlength(line, font=face) for line in text.split("\n")) > panel.width * 0.9:
        size -= 2
        face = caption_font(size, devanagari)
    top = int(186 * k)
    spacing = int((40 if devanagari else 26) * k)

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
                 palette: tuple | None = None, whole: bool = False,
                 devanagari: bool = False) -> Image.Image:
    """A screenshot in a device, running off the bottom edge of the panel.

    `across` and `corner` are what make the same drawing work for a tablet: an
    iPad is wider in proportion and its corners are far less round, and a 13"
    shot in a phone-shaped frame with phone-sized corners reads as a phone
    someone stretched.
    """
    top_colour, bottom_colour, ink = palette or PANEL_GROUNDS["1-sanskrit"]
    panel = textured(size, top_colour, bottom_colour)
    k = scale(panel)
    top = caption(panel, text, ink=ink, devanagari=devanagari) + int(96 * k)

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
               palette: tuple | None = None, devanagari: bool = False) -> Image.Image:
    """The share card is square and is its own artwork — no phone around it."""
    top_colour, bottom_colour, ink = palette or PANEL_GROUNDS["5-card"]
    panel = textured(size, top_colour, bottom_colour)
    W, H = size
    k = scale(panel)
    top = caption(panel, text, ink=ink, devanagari=devanagari)

    # Subtle embossed golden ratha grounding the lower breathing space below the card
    ratha_src = RAW.parent / "art" / "chariot-silhouette.png"
    tall = (H / W) > 1.6
    if ratha_src.exists() and H > W:
        from PIL import ImageOps
        gray = Image.open(ratha_src).convert("L")
        rw = int(W * (0.64 if tall else 0.46))
        rh = int(rw * gray.height / gray.width)
        alpha = ImageOps.invert(gray).point(lambda v: 0 if v < 14 else min(255, int(v * 0.24)))
        alpha = alpha.resize((rw, rh), Image.LANCZOS)
        gold = Image.new("RGB", (rw, rh), (0xFF, 0xE2, 0x8A))
        panel.paste(gold, ((W - rw) // 2, H - rh - int((88 if tall else 52) * k)), alpha)

    # The square is sized to the space under the caption as well as to the
    # width, leaving clear breathing room above the ratha.
    side = int(min(W * (0.84 if tall else 0.72), (H - top) * (0.72 if tall else 0.60)))
    radius = int(side * 0.06)
    left = (W - side) // 2
    top += int((H - top - side) * (0.34 if tall else 0.22 if H > W else 0.5))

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


def framed(shot: Image.Image, width: int, corner: float, k: float) -> Image.Image:
    """The shot in a dark bezel with rounded corners, as RGBA."""
    height = int(width * shot.height / shot.width)
    bezel, radius = int(14 * k), int(width * corner)
    body = Image.new("RGBA", (width, height), (0x1A, 0x14, 0x12, 255))
    inner = shot.resize((width - bezel * 2, height - bezel * 2), Image.LANCZOS)
    body.paste(inner, (bezel, bezel), rounded(inner.size, radius - bezel))
    body.putalpha(rounded(body.size, radius))
    return body


def pair_panel(left: Image.Image, right: Image.Image, text: str, size: tuple[int, int],
               palette: tuple, devanagari: bool = False, corner: float = 0.105) -> Image.Image:
    """Two devices in a dynamic diagonal stagger — left phone top-left angled
    outward left, right phone lower-right angled outward right in front, filling
    the vertical canvas cleanly with balanced breathing room."""
    top_colour, bottom_colour, ink = palette
    panel = textured(size, top_colour, bottom_colour)
    k = scale(panel)
    top = caption(panel, text, ink=ink, devanagari=devanagari) + int(105 * k)
    W, H = size
    aspect = H / W
    if aspect > 1.8:
        # Tall iPhone portrait: generous diagonal stagger fills full vertical canvas
        width = int(W * 0.60)
        specs = ((left, 0.355, 0.0, 4.5), (right, 0.655, 0.165, -4.5))
    elif aspect > 1.1:
        # iPad / upright Open Duo portrait
        width = int(W * 0.56)
        specs = ((left, 0.34, 0.0, 4.0), (right, 0.66, 0.125, -4.0))
    else:
        # Landscape canvas: keep both whole
        width = int(W * 0.43)
        width = min(width, int((H - top - 60 * k) * left.width / left.height / 1.04))
        specs = ((left, 0.29, 0.0, 4.5), (right, 0.71, 0.04, -4.5))

    for shot, cx, drop_y, angle in specs:
        device = framed(shot, width, corner, k).rotate(angle, expand=True, resample=Image.BICUBIC)
        x = int(W * cx - device.width / 2)
        y = int(top + H * drop_y - 36 * k)
        alpha = device.getchannel("A")
        shadow = Image.new("L", size, 0)
        shadow.paste(alpha.point(lambda v: v * 165 // 255), (x, y + int(28 * k)))
        shadow = shadow.filter(ImageFilter.GaussianBlur(44 * k))
        panel.paste(Image.new("RGB", size, (0x2A, 0x0E, 0x03)), (0, 0), shadow)
        panel.paste(device, (x, y), device)
    return panel


SAFFRON, INK, PARCHMENT, VERMILLION, SEPIA = (PANEL_GROUNDS[n] for n in
    ("3-search", "2-english", "1-sanskrit", "4-progress", "5-card"))

# The ten panels. Each: name, kind, ground, then per locale (shots, caption).
# Shots are names in raw/release/<device>/ (".png" left off); the card is
# raw/5-card*. The grounds are the old set's five, ordered so no two
# neighbours share one, or two that look alike (parchment and sepia).
# 0 differs per device: on the iPhone it is the shared "Turn it sideways"
# landing, rendered by RigVeda's store template, not here.
OPENERS = {
    "ipad": ("0-ipad", "pair", PARCHMENT,
             {"en": (["verse-sa", "words-en"], "The whole Gita,\non a page made for iPad"),
              "hi": (["verse-sa", "words-sa"], "पूरी गीता,\niPad के बड़े पन्ने पर")}),
    "duo": ("0-duo", "device", PARCHMENT,
            {"en": (["spread"], "Unfold it, and read\nthe Gita like a book"),
             "hi": (["spread"], "खोलिए, और गीता\nकिताब की तरह पढ़िए")}),
}
RELEASE_PANELS = [
    ("1-sanskrit", "device", SAFFRON,
     {"en": (["verse-sa"], "All 700 verses,\nin the original Sanskrit"),
      "hi": (["verse-sa"], "सभी ७०० श्लोक,\nमूल संस्कृत में")}),
    ("2-switch", "pair", INK,
     {"en": (["verse-sa", "verse-en"], "Switch between Sanskrit\nand English, any time"),
      "hi": (["verse-sa", "verse-en"], "संस्कृत और अंग्रेज़ी,\nजब चाहें बदलें")}),
    ("3-words", "device", PARCHMENT,
     {"en": (["words-en"], "Word by word,\nin transliteration"),
      "hi": (["words-sa"], "हर शब्द का अर्थ,\nहिंदी में")}),
    ("4-scripts", "pair", VERMILLION,
     {"en": (["words-en", "words-sa"], "In transliteration,\nor with Hindi"),
      "hi": (["words-sa", "words-en"], "हिंदी में,\nया लिप्यंतरण में")}),
    ("5-meaning", "device", SEPIA,
     {"en": (["answer-en"], "A translation and meaning\nfor every verse"),
      "hi": (["answer-sa"], "हर श्लोक का\nअनुवाद और भावार्थ")}),
    ("6-contents", "device", SAFFRON,
     {"en": (["contents-en"], "Every chapter, the famous\nverses ringed in gold"),
      "hi": (["contents-sa"], "हर अध्याय, प्रसिद्ध\nश्लोक सुनहरे घेरे में")}),
    ("7-share", "card", INK,
     {"en": (["5-card"], "Share any verse\nas a card"),
      "hi": (["5-card-sanskrit"], "कोई भी श्लोक\nकार्ड बनाकर भेजें")}),
    ("8-progress", "device", PARCHMENT,
     {"en": (["progress-en"], "Track your progress,\nchapter by chapter"),
      "hi": (["progress-sa"], "अपनी प्रगति देखें,\nअध्याय दर अध्याय")}),
    ("9-badges", "device", VERMILLION,
     {"en": (["rewards-en"], "Earn badges\nas you read"),
      "hi": (["rewards-sa"], "पढ़ते हुए\nपदक पाएँ")}),
]


def release_shot(device: str, name: str) -> Image.Image:
    """A release capture, stood upright, with a panel's dimmed status strip
    (the page behind it, showing above the panel) painted the panel's colour."""
    # "spread" is the open Duo on its side, two pages (raw/duo-inner/): the
    # simulator will not reliably turn on its side for a test, so the release
    # set is upright and only its opener is the book.
    path = (RAW / f"{name}.png" if name.startswith("5-card")
            else RAW / "duo-inner" / "1-sanskrit.png" if name == "spread"
            else RAW / "release" / device / f"{name}.png")
    if not path.exists():
        raise SystemExit(f"error: {path.relative_to(ROOT)} is missing — capture first")
    shot = Image.open(path).convert("RGB")
    if name == "spread":
        return upright(shot, True, turn=-90)
    if name.split("-")[0] in ("contents", "progress", "rewards"):
        W, H = shot.size
        x = W * 2 // 3
        grey = shot.getpixel((x, 4))
        if max(grey) < 235:                      # dimmed: not the panel's white
            y = 0
            while y < H // 8 and sum(abs(a - b) for a, b in zip(shot.getpixel((x, y)), grey)) < 8:
                y += 1
            rx = 0
            while rx < W // 3 and sum(abs(a - b) for a, b in zip(shot.getpixel((rx, 4)), grey)) >= 8:
                rx += 1
            ImageDraw.Draw(shot).rectangle([rx, 0, W, y - 1], fill=shot.getpixel((x, y + 3)))
    return shot


def compose_release(devices=("iphone", "ipad", "duo")) -> None:
    """This release's sets, in English and Hindi. The preview videos are
    carried over unchanged into release-1.2/video/."""
    for device in devices:
        size = RELEASE_SIZES[device]
        across, corner = {"iphone": (0.72, 0.105), "ipad": (0.80, 0.04), "duo": (0.80, 0.06)}[device]
        capture = "phone" if device == "iphone" else device
        panels = ([OPENERS[device]] if device in OPENERS else []) + RELEASE_PANELS
        for locale in ("en", "hi"):
            folder = RELEASE / device / locale
            folder.mkdir(parents=True, exist_ok=True)
            devanagari = locale == "hi"
            if device == "iphone":
                # RigVeda's template draws it at 1290 wide, the same aspect.
                landing = RAW / "release" / f"landing-{locale}.png"
                if not landing.exists():
                    raise SystemExit("error: no landing — run RigVeda's design/store-template/"
                                     f"landing.mjs gita-release-{locale}")
                Image.open(landing).convert("RGB").resize(size, Image.LANCZOS).save(folder / "0-landing.png")
            for name, kind, palette, per_locale in panels:
                names, text = per_locale[locale]
                shots = [release_shot(capture, n) for n in names]
                if kind == "pair":
                    panel = pair_panel(shots[0], shots[1], text, size, palette, devanagari, corner)
                elif kind == "card":
                    panel = card_panel(shots[0], text, size, palette=palette, devanagari=devanagari)
                else:
                    panel = device_panel(shots[0], text, size, across=across, corner=corner,
                                         palette=palette, whole=shots[0].width > shots[0].height,
                                         devanagari=devanagari)
                panel.save(folder / f"{name}.png")
            print(f"    {device}/{locale}: {len(panels) + (device == 'iphone')} panels")
    video = RELEASE / "video"
    video.mkdir(parents=True, exist_ok=True)
    for name in ("preview.mp4", "preview-ipad.mp4"):
        if (VIDEO / name).exists():
            shutil.copy2(VIDEO / name, video / name)


# ------------------------------------------------------------------ the Mac set
#
# Real screenshots: the Mac app's own window, exactly as it is on the screen,
# at a size App Store Connect takes (1440x900; it also takes 1280x800,
# 2560x1600 and 2880x1800). No ground, no caption, no frame — the window is the
# picture, and the title bar is what says it is a Mac app.
#
# 1440x900 because this display is 2560x1080 at 1x, and its only 2x mode is
# 1280x540 points, too short for any of the larger sizes. At 1x a 1440x900
# window is 1440x900 pixels: nothing is scaled, so nothing is soft.
#
# The XCUITest captures cannot drive the Mac — they tap and swipe — so this
# launches the built app itself with the same launch arguments, takes it to a
# verse with a `gita://` link, sizes the window through System Events, and
# shoots it with `screencapture -l`. `tools/mac_window.swift` finds the window
# number and sends the clicks and scrolls the preview needs. The terminal needs
# Privacy > Accessibility (to size the window) and Screen Recording.

MAC_SHOT = (1440, 900)
# The preview's window. 1920x1080 cannot be a window here: the Dock keeps a
# window above y=992, so the take is 1600x900 and scaled up 1.2x — fine in a
# video, and the same 16:9.
MAC_TAKE = (1600, 900)
PREVIEW_MAC = (1920, 1080)
MAC_ORIGIN = (160, 60)
MAC_RAW = RAW / "mac"
# `-ApplePersistenceIgnoreState`: or macOS restores every window an earlier run
# left open, and the shot is of one of those.
MAC_LAUNCH = ["-ApplePersistenceIgnoreState", "YES",
              "-resetSettings", "-skipSplash", "-seedProgress", "-forceTheme", "light"]

# Per locale, the screens in order. "sa" is the reader in Sanskrit, whose
# whole surface — headings, numerals, panels — is in Devanagari, so every shot
# is wholly in one script. The English page leads with the Sanskrit verse, as
# every other set does: the original is the argument.
MAC_PANELS = {
    "en": ["verse-sa", "verse-en", "words-en", "answer-en", "contents-en", "progress-en"],
    "hi": ["verse-sa", "words-sa", "answer-sa", "contents-sa", "progress-sa", "verse-en"],
}


def mac_app() -> Path:
    return DERIVED / "Build" / "Products" / "Debug" / "Gita.app"


def mac_helper() -> Path:
    """`tools/mac_window.swift`, compiled when it is newer than its binary."""
    source = Path(__file__).resolve().parent / "mac_window.swift"
    binary = DERIVED / "mac_window"
    if not binary.exists() or binary.stat().st_mtime < source.stat().st_mtime:
        DERIVED.mkdir(parents=True, exist_ok=True)
        result = run(["swiftc", "-O", str(source), "-o", str(binary)])
        if result.returncode != 0:
            raise SystemExit("error: mac_window.swift did not compile\n" + result.stderr[-2000:])
    return binary


def mac_window(pid: int) -> tuple[int, int, int, int, int] | None:
    """(number, x, y, width, height) of the app's document window."""
    result = run([str(mac_helper()), "window", str(pid)])
    if result.returncode != 0 or not result.stdout.strip():
        return None
    return tuple(int(v) for v in result.stdout.split())        # type: ignore[return-value]


def mac_do(*arguments: object) -> None:
    run([str(mac_helper()), *map(str, arguments)])


def mac_launch(arguments: list[str], size: tuple[int, int],
               link: str | None = None, settle: float = 10.5) -> tuple[subprocess.Popen, tuple]:
    """The app, running, its one window at `size`, in front, at `link`.

    The resize is retried until it takes: System Events can see the process
    a second or two before it can see its window, and a size set then is
    simply refused.
    """
    app = mac_app()
    process = subprocess.Popen([str(app / "Contents" / "MacOS" / "Gita"), *MAC_LAUNCH, *arguments],
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    script = (f'tell application "System Events" to tell (first process whose unix id is {process.pid})\n'
              f"set position of window 1 to {{{MAC_ORIGIN[0]}, {MAC_ORIGIN[1]}}}\n"
              f"set size of window 1 to {{{size[0]}, {size[1]}}}\nend tell")
    time.sleep(1.5)
    for _ in range(30):
        # Launched from a script, the app sits windowless in the background
        # until it is activated; `open -a` finds the running copy and does that.
        if mac_window(process.pid) is None:
            run(["open", "-a", str(app)])
            time.sleep(1.5)
        run(["osascript", "-e", script])
        window = mac_window(process.pid)
        if window and window[3:] == size:
            break
        time.sleep(1)
    else:
        process.kill()
        raise SystemExit(f"error: the window would not take {size[0]}x{size[1]} — "
                         "is the terminal allowed under Privacy > Accessibility?")
    # `open -a` both brings it to the front (a window behind another draws its
    # traffic lights grey) and, with a link, delivers it to this window.
    run(["open", "-a", str(app), *([link] if link else [])])
    # Reaching 2.47 earns a goal once it has been read (3s), and its toast and
    # confetti stay four seconds more.
    time.sleep(settle)
    return process, mac_window(process.pid)


def flatten(path: Path) -> Image.Image:
    """The window's rounded corners, filled square.

    `screencapture -o` leaves them transparent, and App Store Connect refuses
    any image with an alpha channel. Each clear pixel takes the colour of the
    first solid one along its row — the title bar at the top, the page or the
    rail at the foot — so the corner reads as the window's own edge.
    """
    shot = Image.open(path).convert("RGBA")
    width, height = shot.size
    pixels = shot.load()
    for y in list(range(min(40, height))) + list(range(max(0, height - 40), height)):
        row = [pixels[x, y] for x in range(width)]
        if all(p[3] == 255 for p in row):
            continue
        solid = [x for x in range(width) if row[x][3] == 255]
        if not solid:
            continue
        for x in range(width):
            if row[x][3] < 255:
                nearest = solid[0] if x < solid[0] else solid[-1]
                pixels[x, y] = row[nearest][:3] + (255,)
    return shot.convert("RGB")


def capture_mac() -> None:
    """Every screen the Mac set is drawn from, in both scripts."""
    MAC_RAW.mkdir(parents=True, exist_ok=True)
    print("capturing the Mac window")
    shots = {
        "verse": (["-forceTextSize", "large"], "gita://verse/2/47", None),
        # Word by word sits under the meaning, so the page is scrolled to it.
        "words": (["-forceTextSize", "large", "-showWordByWord"], "gita://verse/2/47", -14),
        "answer": (["-forceTextSize", "large"], "gita://verse/2/63", None),
        "contents": (["-openContentsPanel"], None, None),
        "progress": (["-openProgressPanel"], None, None),
    }
    for lang in ("en", "sa"):
        for name, (arguments, link, scroll) in shots.items():
            extra = ["-startInEnglish"] if lang == "en" else []
            process, window = mac_launch(arguments + extra, MAC_SHOT, link)
            number, x, y, width, height = window
            if scroll:
                mac_do("scroll", x + width // 2, y + height // 2, scroll)
                time.sleep(1.5)
            raw = MAC_RAW / f"{name}-{lang}.raw.png"
            run(["screencapture", "-x", "-o", "-l", str(number), str(raw)])
            process.terminate()
            process.wait(timeout=10)
            shot = flatten(raw)
            raw.unlink()
            if shot.size != MAC_SHOT:
                raise SystemExit(f"error: {name}-{lang} came out {shot.size}, not {MAC_SHOT}")
            shot.save(MAC_RAW / f"{name}-{lang}.png")
            print(f"    {name}-{lang}")


def compose_mac() -> None:
    """The Mac set, per locale: the captures themselves, in order."""
    for locale, names in MAC_PANELS.items():
        folder = RELEASE / "mac" / locale
        if folder.exists():
            shutil.rmtree(folder)
        folder.mkdir(parents=True)
        for index, name in enumerate(names, 1):
            source = MAC_RAW / f"{name}.png"
            if not source.exists():
                raise SystemExit(f"error: {source.relative_to(ROOT)} is missing — capture first")
            shutil.copy2(source, folder / f"{index}-{name.split('-')[0]}.png")
        print(f"    mac/{locale}: {len(names)} screenshots")


def record_mac_tour() -> None:
    """The Mac preview's take: one window, driven by keys, clicks and links.

    Sanskrit at 2.47, two pages turned with the arrow key, the switch to
    English, down the page to word by word, the rail, the contents, Progress,
    and back to the page. Pages are turned with the footer's own chevron
    rather than the arrow key, which needs the page to hold the keyboard focus.

    `screencapture -v` records the pointer, so after every click it is parked
    off to the right of the window: it shows only for the instant of a click.
    """
    VIDEO.mkdir(parents=True, exist_ok=True)
    take = VIDEO / "tour-preview-mac.mov"
    take.unlink(missing_ok=True)
    process, window = mac_launch(["-forceTextSize", "large", "-showWordByWord"],
                                 MAC_TAKE, "gita://verse/2/47")
    _, x, y, width, height = window
    at = lambda dx, dy: (x + (dx if dx >= 0 else width + dx), y + (dy if dy >= 0 else height + dy))
    beats = [
        (3.5, None),
        (2.2, ("click", at(-50, -34))),            # › 2.48
        (2.2, ("click", at(-50, -34))),            # › 2.49
        (3.0, ("click", at(-95, -34))),            # the footer's language switch
        (3.0, ("scroll", at(width // 2, height // 2), -14)),   # down to word by word
        (1.2, ("click", at(32, 57))),              # ☰: the rail
        (3.2, ("click", at(36, 271))),             # Contents
        (3.4, ("click", at(36, 428))),             # Progress
        (1.8, ("click", at(-32, 62))),             # close the panel
    ]
    park = (x + width + 300, y + height // 2)
    mac_do("move", *park)
    length = sum(hold for hold, _ in beats) + 1.0
    recorder = subprocess.Popen(
        ["screencapture", "-x", "-v", "-V", f"{length:.0f}",
         "-R", f"{x},{y},{width},{height}", str(take)],
        stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
    time.sleep(1.0)                                # the recording's own start-up
    print(f"  recording {length:.0f}s")
    for hold, action in beats:
        if action:
            kind, *rest = action
            if kind == "click":
                mac_do("click", *rest[0])
            elif kind == "scroll":
                mac_do("scroll", *rest[0], rest[1])
            mac_do("move", *park)
        time.sleep(hold)
    recorder.wait(timeout=60)
    process.terminate()
    if not take.exists():
        raise SystemExit("error: no recording — is the terminal allowed Screen Recording?\n"
                         + (recorder.stderr.read().decode()[-1000:] if recorder.stderr else ""))


def build_mac_preview() -> None:
    """The take, scaled to 1920x1080, with the closing card after it."""
    source = VIDEO / "tour-preview-mac.mov"
    if not source.exists():
        raise SystemExit(f"error: {source.relative_to(ROOT)} is missing — record first")
    # The first second is the recorder starting, before the first beat.
    start = 1.0
    probe = run(["ffprobe", "-v", "error", "-show_entries", "format=duration",
                 "-of", "csv=p=0", str(source)])
    footage = float(probe.stdout.strip()) - start
    card = closing_card(frame=PREVIEW_MAC, name="closing-preview-mac")
    out = VIDEO / "preview-mac.mp4"
    result = run([
        "ffmpeg", "-y",
        "-ss", f"{start:.2f}", "-t", f"{footage:.2f}", "-i", str(source),
        "-loop", "1", "-t", f"{CARD_SECONDS}", "-i", str(card),
        "-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=44100",
        "-filter_complex",
        f"[0:v]scale={PREVIEW_MAC[0]}:{PREVIEW_MAC[1]}:flags=lanczos,fps=30,setsar=1,format=yuv420p[tour];"
        f"[1:v]scale={PREVIEW_MAC[0]}:{PREVIEW_MAC[1]},fps=30,setsar=1,format=yuv420p[card];"
        "[tour][card]concat=n=2:v=1:a=0[v]",
        # A silent stereo track: App Store Connect rejects a preview with none.
        "-map", "[v]", "-map", "2:a",
        "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p",
        "-b:v", "12M", "-c:a", "aac", "-b:a", "128k", "-shortest",
        "-movflags", "+faststart", str(out),
    ])
    if result.returncode != 0:
        raise SystemExit("error: ffmpeg failed\n" + result.stderr[-2000:])
    total = footage + CARD_SECONDS
    if not 15 <= total <= 30:
        raise SystemExit(f"error: the Mac preview is {total:.1f}s; App Store Connect takes 15-30s")
    (RELEASE / "video").mkdir(parents=True, exist_ok=True)
    shutil.copy2(out, RELEASE / "video" / out.name)
    print(f"  {out.relative_to(ROOT)}: {total:.1f}s")


# ------------------------------------------------------- the iPhone Duo's preview
#
# The Duo through its three postures: closed, half open, open. The simulator
# can only be folded from Device Hub, so this drives Device Hub's own posture
# buttons (Closed, Partially Open, Open) through System Events, and takes turns
# with `testDuoTour` through marker files: the test says `ready` and
# `<scene>-done`, this says `go-<scene>` once the device is in that posture and
# being recorded. Only one recording at a time is allowed per simulator, so the
# front screen and the inner one are recorded one after the other.
#
# Needs Device Hub open on the iPhone Duo, and the terminal allowed to control
# the computer (System Settings > Privacy > Accessibility).

DUO_TAKE = VIDEO / "duo-take"
DUO_HUB_BAR = ("group 3 of splitter group 1 of group 1 of splitter group 1 "
               "of group 1 of window 1")
# App Store Connect takes the standard iPhone preview size for the Duo; neither
# of its screens is that shape, so the footage sits on a card, never stretched.
DUO_SCENES = [
    ("front", "front.mov", "Closed, the front screen,\ncontrols down the side"),
    ("half", "inner.mov", "Half open, it is a book:\ntwo pages, the rest fades"),
    ("open", "inner.mov", "Open flat, the verse\nand its meaning side by side"),
]
DUO_POSTURES = ("CLOSED", "HALF OPEN", "OPEN")
CROSSFADE = 0.35


def device_hub(button: str) -> None:
    """Press one of Device Hub's action-bar buttons, found by its tooltip."""
    script = f"""tell application "System Events" to tell process "DeviceHub"
      set frontmost to true
      repeat with b in (buttons of {DUO_HUB_BAR})
        if (help of b as text) is "{button}" then
          click b
          return "ok"
        end if
      end repeat
      return "missing"
    end tell"""
    answer = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
    if answer.stdout.strip() != "ok":
        raise SystemExit(f"error: no {button} button in Device Hub — show the iPhone Duo "
                         f"there first\n{answer.stderr}")
    print(f"  posture: {button}")


def record_duo_tour(udid: str) -> None:
    import json
    import time

    marks = DUO_TAKE / "marks"
    shutil.rmtree(DUO_TAKE, ignore_errors=True)
    marks.mkdir(parents=True)

    def wait(name: str, limit: float = 120) -> None:
        for _ in range(int(limit * 10)):
            if (marks / name).exists():
                return
            time.sleep(0.1)
        raise SystemExit(f"error: the tour never reached {name}")

    def record(display: str, name: str):
        recorder = subprocess.Popen(
            ["xcrun", "simctl", "io", udid, "recordVideo", f"--display={display}",
             "--codec=h264", "--force", str(DUO_TAKE / name)],
            stderr=subprocess.PIPE, text=True)
        line = recorder.stderr.readline()
        while "Recording started" not in line:
            if recorder.poll() is not None:
                raise SystemExit(f"error: could not record display {display}: {line}"
                                 "(a stuck recording clears when the simulator reboots)")
            line = recorder.stderr.readline()
        return recorder, time.time()

    def stop(recorder) -> None:
        recorder.send_signal(signal.SIGINT)
        recorder.wait(timeout=60)

    times: dict[str, float] = {}

    def mark(name: str, start: float) -> None:
        times[name] = round(time.time() - start, 2)

    device_hub("Closed")
    time.sleep(3)
    env = dict(os.environ, TEST_RUNNER_GITA_TOUR_DIR=str(marks))
    test = subprocess.Popen(
        ["xcodebuild", "-scheme", "Gita", "-derivedDataPath", str(DERIVED),
         "-destination", f"id={udid}", "test-without-building",
         "-only-testing:GitaUITests/ScreenshotUITests/testDuoTour"],
        cwd=PROJECT, env=env, stdout=open(DUO_TAKE / "test.log", "w"), stderr=subprocess.STDOUT)
    print("  waiting for the app")
    wait("ready", 300)

    recorder, start = record("1", "front.mov")      # the front screen
    time.sleep(0.6)
    mark("front", start); (marks / "go-front").touch()
    wait("front-done"); mark("front-done", start)
    time.sleep(0.4); stop(recorder)

    device_hub("Partially Open")
    time.sleep(1.5)
    recorder, start = record("3", "inner.mov")      # the inner screen
    (marks / "go-half").touch()
    wait("half-start"); mark("half", start)
    wait("half-done"); mark("half-done", start)
    device_hub("Open")
    time.sleep(2.5)
    mark("open", start); (marks / "go-open").touch()
    wait("open-done"); mark("open-done", start)
    time.sleep(0.5); stop(recorder)

    (marks / "go-end").touch()
    if test.wait(timeout=120) != 0:
        raise SystemExit(f"error: testDuoTour failed — see {DUO_TAKE / 'test.log'}")
    (DUO_TAKE / "marks.json").write_text(json.dumps(times, indent=1))
    print(f"  recorded: {times}")


def duo_scene_card(text: str, posture: int, box: tuple[int, int, int, int]) -> Image.Image:
    """The still behind one scene: parchment, the caption, a bezel where the
    footage goes, and the three postures under it with this one lit."""
    top_colour, bottom_colour, ink = PANEL_GROUNDS["1-sanskrit"]
    card = textured(PREVIEW, top_colour, bottom_colour)
    caption(card, text, ink=ink)
    left, top, width, height = box
    k = scale(card)
    bezel = int(12 * k)
    drop(card, (left - bezel, top - bezel, width + 2 * bezel, height + 2 * bezel), int(70 * k))
    ImageDraw.Draw(card).rounded_rectangle(
        [left - bezel, top - bezel, left + width + bezel, top + height + bezel],
        radius=int(70 * k), fill=(0x1A, 0x14, 0x12))
    draw = ImageDraw.Draw(card)
    face = ImageFont.truetype(SERIF_BOLD, int(34 * k))
    words = [(w, draw.textlength(w, font=face)) for w in DUO_POSTURES]
    gap = int(70 * k)
    x = (PREVIEW[0] - sum(w for _, w in words) - gap * (len(words) - 1)) / 2
    y = top + height + bezel + int(110 * k)
    for index, (word, w) in enumerate(words):
        lit = index == posture
        draw.text((x, y), word, font=face, fill=ink if lit else (0xB8, 0x9C, 0x78))
        if lit:
            draw.rounded_rectangle([x, y + int(54 * k), x + w, y + int(60 * k)],
                                   radius=3, fill=(0xC2, 0x41, 0x0C))
        x += w + gap
    return card


def after_black(source: Path, start: float, end: float) -> float:
    """Where a scene's footage really starts: a Duo screen is black for a
    moment after the fold changes, until it wakes, and none of that belongs in
    the preview. Skips any black that begins in the scene's first 4s."""
    result = run(["ffmpeg", "-ss", f"{start:.2f}", "-t", f"{end - start:.2f}", "-i", str(source),
                  "-vf", "blackdetect=d=0.05:pix_th=0.12", "-an", "-f", "null", "-"])
    # The recorder writes no frames at all while a screen is off, so first
    # move to the first frame there is; then past any black still in it.
    frames = run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                  "frame=pts_time", "-of", "csv=p=0", "-read_intervals", f"{start:.2f}%+6",
                  str(source)]).stdout.split()
    lit = [float(t) for t in frames if t.strip() and float(t) >= start - 0.5]
    # It may also write one stale frame as it starts, then nothing until the
    # screen wakes: start after the last silence longer than 0.4s.
    woke = start
    for before, after in zip(lit, lit[1:]):
        if after - before > 0.4:
            woke = after
    if lit and lit[0] > woke:
        woke = lit[0]
    if woke > start:
        start = woke + 0.3
        result = run(["ffmpeg", "-ss", f"{start:.2f}", "-t", f"{end - start:.2f}", "-i", str(source),
                      "-vf", "blackdetect=d=0.05:pix_th=0.12", "-an", "-f", "null", "-"])
    skip = 0.0
    for begin, finish in re.findall(r"black_start:([\d.]+) black_end:([\d.]+)", result.stderr):
        if float(begin) < 4:
            skip = max(skip, float(finish) + 0.15)
    return start + skip


def build_duo_preview() -> None:
    import json

    times = json.loads((DUO_TAKE / "marks.json").read_text())
    work = Path(tempfile.mkdtemp(prefix="gita-duo-preview-"))
    inputs: list[str] = []
    graph: list[str] = []
    durations: list[float] = []
    for index, (scene, movie, text) in enumerate(DUO_SCENES):
        source = DUO_TAKE / movie
        # The size as decoded: a recording on its side carries a rotation that
        # ffprobe's width and height leave out, and ffmpeg applies.
        run(["ffmpeg", "-v", "error", "-y", "-i", str(source), "-frames:v", "1", str(work / "probe.png")])
        sw, sh = Image.open(work / "probe.png").size
        width = int(PREVIEW[0] * (0.80 if sh > sw else 0.90)) // 2 * 2
        height = int(width * sh / sw) // 2 * 2
        left = (PREVIEW[0] - width) // 2
        top = 380 if sh > sw else 380 + (1110 - height) // 2
        duo_scene_card(text, index, (left, top, width, height)).save(work / f"bg{index}.png")
        rounded((width, height), int(width * 0.075)).save(work / f"mask{index}.png")
        start, end = times[scene], times[f"{scene}-done"]
        start = after_black(source, start, end)
        durations.append(end - start)
        n = len(inputs) // 2
        inputs += ["-loop", "1", "-t", f"{end - start:.2f}", "-i", str(work / f"bg{index}.png"),
                   "-ss", f"{start:.2f}", "-t", f"{end - start:.2f}", "-i", str(source),
                   "-loop", "1", "-t", f"{end - start:.2f}", "-i", str(work / f"mask{index}.png")]
        b, v, m = 3 * index, 3 * index + 1, 3 * index + 2
        graph.append(f"[{v}:v]fps=30,scale={width}:{height},format=rgba[v{index}];"
                     f"[{m}:v]format=gray,fps=30[m{index}];[v{index}][m{index}]alphamerge[a{index}];"
                     f"[{b}:v]fps=30,format=rgba[b{index}];"
                     f"[b{index}][a{index}]overlay={left}:{top}:shortest=1,setsar=1,format=yuv420p[s{index}]")
    card = closing_card(PREVIEW, "closing-duo")
    c = 3 * len(DUO_SCENES)
    inputs += ["-loop", "1", "-t", f"{CARD_SECONDS}", "-i", str(card)]
    graph.append(f"[{c}:v]fps=30,setsar=1,format=yuv420p[s{len(DUO_SCENES)}]")
    durations.append(CARD_SECONDS)
    inputs += ["-f", "lavfi", "-i", "anullsrc=channel_layout=stereo:sample_rate=44100"]

    # Cross-fade each scene into the next.
    last, offset = "s0", 0.0
    for index in range(1, len(durations)):
        offset += durations[index - 1] - CROSSFADE
        out = f"x{index}" if index < len(durations) - 1 else "out"
        graph.append(f"[{last}][s{index}]xfade=transition=fade:duration={CROSSFADE}:offset={offset:.2f}[{out}]")
        last = out
    total = sum(durations) - CROSSFADE * (len(durations) - 1)
    if not 15 <= total <= 30:
        raise SystemExit(f"error: the preview is {total:.1f}s; App Store Connect takes 15-30s")
    out = VIDEO / "preview-duo.mp4"
    result = run(["ffmpeg", "-y", *inputs, "-filter_complex", ";".join(graph),
                  "-map", "[out]", "-map", f"{c + 1}:a",
                  "-c:v", "libx264", "-profile:v", "high", "-pix_fmt", "yuv420p", "-r", "30",
                  "-b:v", "12M", "-c:a", "aac", "-b:a", "128k", "-t", f"{total:.2f}",
                  "-movflags", "+faststart", str(out)])
    if result.returncode:
        raise SystemExit("error: ffmpeg failed\n" + result.stderr[-3000:])
    shutil.rmtree(work, ignore_errors=True)
    print(f"  {out.relative_to(ROOT)}: {total:.1f}s")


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
    parser.add_argument("--duo-video", action="store_true",
                        help="the iPhone Duo's preview: fold it through Device Hub and record")
    parser.add_argument("--release", action="store_true",
                        help="compose this release's iPhone, iPad and Duo sets, English and Hindi")
    parser.add_argument("--mac", action="store_true",
                        help="the Mac app's own window, 1440x900, English and Hindi")
    parser.add_argument("--mac-video", action="store_true",
                        help="the Mac app preview (1920x1080), recorded from the window")
    parser.add_argument("--ipad-video", action="store_true",
                        help="record the iPad app preview (1200x1600)")
    options = parser.parse_args()

    RAW.mkdir(parents=True, exist_ok=True)

    if options.duo_video:
        if not options.compose_only:
            # The booted one: that is the one Device Hub is showing and folding.
            listing = run(["xcrun", "simctl", "list", "devices", "booted"]).stdout
            booted = re.findall(rf"{re.escape(DEVICE_DUO)} \(([0-9A-F-]+)\) \(Booted\)", listing)
            if not booted:
                raise SystemExit("error: boot the iPhone Duo and show it in Device Hub first")
            udid = booted[0]
            if not options.skip_build:
                print("building for testing")
                xcodebuild("-destination", f"id={udid}", "build-for-testing")
            record_duo_tour(udid)
        build_duo_preview()
        return

    if options.mac or options.mac_video:
        if not options.compose_only:
            if not options.skip_build:
                print("building the Mac app")
                xcodebuild("-destination", "platform=macOS", "build")
            if options.mac:
                capture_mac()
            else:
                record_mac_tour()
        if options.mac:
            compose_mac()
            print(f"\nscreenshots -> {(RELEASE / 'mac').relative_to(ROOT)}")
        else:
            build_mac_preview()
        return

    if options.release:
        compose_release()
        print(f"\nrelease -> {RELEASE.relative_to(ROOT)}")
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
