#!/usr/bin/env python3
"""Master Bhagavad Gita v7 AI Marketing Promo videos (English):
  - app/design/appstore/creative/v7/video/gita-promo-vertical.mp4 (1080x1920)
  - app/design/appstore/creative/v7/video/gita-promo-wide.mp4     (1920x1080)

Also copies Apple-compliant App Store Previews into drag-and-drop release-1.2 folders:
  - release-1.2/iphone/en/00_preview.mp4 (886x1920)
  - release-1.2/ipad/en/00_preview.mp4   (1200x1600)
  - release-1.2/duo/en/00_preview.mp4    (886x1920)
"""

from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
APPSTORE = HERE.parents[2]
RAW_PHONE = APPSTORE / "raw/release/phone"
RAW_DUO = APPSTORE / "raw/release/duo"
RAW_ROOT = APPSTORE / "raw"
REL12 = APPSTORE / "release-1.2"

WORK_ROOT = Path("/tmp/gita-v7-video")
AUDIO_DIR = WORK_ROOT / "audio"
OVERLAYS_DIR = WORK_ROOT / "overlays"
MUSIC_PATH = Path("/Users/varunpant/Github/APPS/RigVeda/appstore/store-template/assets/bensound-india.mp3")

FPS = 30
XFADE = 0.35
VOICE_TEMPO = 1.18

PROMO_ORDER = [
    "01_opening",
    "02_sanskrit_hindi",
    "03_english_wordbyword",
    "04_duo_book",
    "05_search",
    "06_progress_goals",
    "07_widgets_share",
    "08_closing",
]

# Crisp real simulator screenshots paired per device beat (smoothly crossfaded inside bezel!)
DEVICE_SCREENS = {
    "02_sanskrit_hindi": [RAW_PHONE / "verse-sa.png", RAW_PHONE / "words-sa.png"],
    "03_english_wordbyword": [RAW_PHONE / "verse-sa.png", RAW_PHONE / "verse-en.png", RAW_PHONE / "words-en.png"],
    "04_duo_book": [RAW_DUO / "words-en.png", RAW_DUO / "contents-en.png"],
    "05_search": [RAW_ROOT / "3-search.png", RAW_PHONE / "answer-en.png"],
    "06_progress_goals": [RAW_PHONE / "progress-en.png", RAW_PHONE / "rewards-en.png"],
}


def run(cmd: list[str], check: bool = True) -> subprocess.CompletedProcess:
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if check and proc.returncode != 0:
        sys.exit(f"ffmpeg failed:\n  {' '.join(cmd[:14])} ...\n{proc.stderr[-2500:]}")
    return proc


def probe_duration(path: Path) -> float:
    out = run([
        "ffprobe", "-v", "error",
        "-show_entries", "format=duration",
        "-of", "csv=p=0", str(path),
    ]).stdout.strip()
    return float(out)


def prepare_voiceover() -> dict[str, dict]:
    vo_work = WORK_ROOT / "vo"
    vo_work.mkdir(parents=True, exist_ok=True)
    manifest = json.loads((AUDIO_DIR / "manifest.json").read_text())
    prepared = {}

    for clip in manifest["clips"]:
        cid = clip["id"]
        src = AUDIO_DIR / clip["file"]
        dst = vo_work / f"{cid}.wav"
        af = (
            "silenceremove=start_periods=1:start_silence=0.04:start_threshold=-42dB,"
            "areverse,"
            "silenceremove=start_periods=1:start_silence=0.06:start_threshold=-42dB,"
            "areverse,"
            f"atempo={VOICE_TEMPO},"
            "highpass=f=80,"
            "acompressor=threshold=-20dB:ratio=2.5:attack=15:release=180:makeup=2,"
            "loudnorm=I=-16:TP=-1.5:LRA=8,"
            "aresample=44100,"
            "aformat=channel_layouts=stereo"
        )
        run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(src), "-af", af, str(dst)])
        dur = probe_duration(dst)
        lead = 0.25 if cid != "01_opening" else 0.45
        tail = 0.35 if cid != "08_closing" else 0.85
        scene_dur = round(dur + lead + tail + (XFADE if cid != "08_closing" else 0.0), 3)
        prepared[cid] = {
            "wav": dst,
            "voice_dur": dur,
            "lead": lead,
            "scene_dur": scene_dur,
        }
    return prepared


def concat_with_xfade(clips: list[Path], out: Path, xfade: float) -> float:
    if len(clips) == 1:
        shutil.copy2(clips[0], out)
        return probe_duration(out)

    durs = [probe_duration(c) for c in clips]
    inputs: list[str] = []
    for c in clips:
        inputs += ["-i", str(c)]

    filters: list[str] = []
    prev = "[0:v]"
    offset = durs[0] - xfade
    for i in range(1, len(clips)):
        nxt = f"[{i}:v]"
        lbl = f"[v{i}]" if i < len(clips) - 1 else "[vout]"
        filters.append(f"{prev}{nxt}xfade=transition=fade:duration={xfade:.3f}:offset={offset:.3f}{lbl}")
        prev = lbl
        offset += durs[i] - xfade

    run([
        "ffmpeg", "-y", "-loglevel", "error",
        *inputs,
        "-filter_complex", ";".join(filters),
        "-map", "[vout]",
        "-c:v", "libx264", "-profile:v", "high", "-preset", "medium", "-crf", "18",
        "-pix_fmt", "yuv420p", "-r", str(FPS), "-an", str(out),
    ])
    return probe_duration(out)


def render_opening_scene(fmt: str, dur: float, out: Path) -> None:
    bg = OVERLAYS_DIR / f"bg-{fmt}-01_opening.png"
    brand = OVERLAYS_DIR / f"brand-{fmt}-01_opening.png"
    head = OVERLAYS_DIR / f"head-{fmt}-01_opening.png"

    fc = (
        f"[0:v]fps={FPS},format=rgba[bg];"
        f"[1:v]format=rgba,fade=t=in:st=0.18:d=0.55:alpha=1[brand];"
        f"[2:v]format=rgba,fade=t=in:st=0.95:d=0.55:alpha=1[head];"
        f"[bg][brand]overlay=x=0:y='if(lt(t,0.73), 26*(1-max(0,(t-0.18))/0.55), 0)'[t1];"
        f"[t1][head]overlay=x=0:y='if(lt(t,1.50), 30*(1-max(0,(t-0.95))/0.55), 0)',"
        f"format=yuv420p[vout]"
    )
    run([
        "ffmpeg", "-y", "-loglevel", "error",
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(bg),
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(brand),
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(head),
        "-filter_complex", fc,
        "-map", "[vout]", "-t", f"{dur:.3f}",
        "-c:v", "libx264", "-profile:v", "high", "-crf", "17",
        "-pix_fmt", "yuv420p", "-r", str(FPS), "-an", str(out),
    ])


def render_device_scene(fmt: str, beat_id: str, spec: dict, dur: float, out: Path, work: Path) -> None:
    """Build smooth animated screen clip from real simulator captures, mask into bezel, overlay kinetic copy."""
    sx, sy, sw, sh = spec["screenX"], spec["screenY"], spec["screenW"], spec["screenH"]
    screens = DEVICE_SCREENS[beat_id]
    n = len(screens)
    xf = 0.45
    seg_dur = (dur + xf * (n - 1)) / n

    # Build individual gently-gliding screen segments at exact (sw x sh)
    seg_clips: list[Path] = []
    for idx, img_path in enumerate(screens):
        seg_out = work / f"{beat_id}_scr_{idx}.mp4"
        # Gentle 3% subtle zoom-in glide so every screen feels alive and crisp (zero jagged pans)
        frames = int(round(seg_dur * FPS)) + 2
        vf = (
            f"scale={int(sw * 1.04)}:{int(sh * 1.04)}:force_original_aspect_ratio=increase,"
            f"crop={int(sw * 1.04)}:{int(sh * 1.04)},"
            f"zoompan=z='min(zoom+0.00022,1.035)':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':"
            f"d={frames}:s={sw}x{sh}:fps={FPS},format=yuv420p"
        )
        run([
            "ffmpeg", "-y", "-loglevel", "error",
            "-i", str(img_path),
            "-vf", vf, "-t", f"{seg_dur:.3f}",
            "-c:v", "libx264", "-crf", "16", "-pix_fmt", "yuv420p", "-an", str(seg_out),
        ])
        seg_clips.append(seg_out)

    scr_joined = work / f"{beat_id}_scr_joined.mp4"
    concat_with_xfade(seg_clips, scr_joined, xf)

    bg = OVERLAYS_DIR / f"bg-{fmt}-{beat_id}.png"
    mask = OVERLAYS_DIR / f"mask-{fmt}-{beat_id}.png"
    text = OVERLAYS_DIR / f"text-{fmt}-{beat_id}.png"

    inputs = [
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(bg),
        "-i", str(scr_joined),
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(mask),
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(text),
    ]
    fc_parts = [
        f"[0:v]fps={FPS},format=rgba[bg]",
        f"[1:v]fps={FPS},format=rgba[raw_vid]",
        f"[2:v]fps={FPS},format=gray[m]",
        f"[raw_vid][m]alphamerge[vid_masked]",
        f"[bg][vid_masked]overlay=x={sx}:y={sy}:shortest=1[stage]",
        f"[3:v]format=rgba,fade=t=in:st=0.15:d=0.45:alpha=1[txt]",
        f"[stage][txt]overlay=x=0:y='if(lt(t,0.60), 26*(1-max(0,(t-0.15))/0.45), 0)'[cur]",
    ]
    cur = "[cur]"
    if beat_id == "03_english_wordbyword":
        callout = OVERLAYS_DIR / f"callout-{fmt}-words.png"
        inputs += ["-loop", "1", "-t", f"{dur:.3f}", "-i", str(callout)]
        fc_parts.append("[4:v]format=rgba,fade=t=in:st=2.20:d=0.45:alpha=1[call]")
        fc_parts.append(
            f"{cur}[call]overlay=x=0:y='if(lt(t,2.65), 34*(1-max(0,(t-2.20))/0.45), 0)'[cur2]"
        )
        cur = "[cur2]"

    fc_parts.append(f"{cur}format=yuv420p[vout]")
    run([
        "ffmpeg", "-y", "-loglevel", "error",
        *inputs,
        "-filter_complex", ";".join(fc_parts),
        "-map", "[vout]", "-t", f"{dur:.3f}",
        "-c:v", "libx264", "-profile:v", "high", "-crf", "17",
        "-pix_fmt", "yuv420p", "-r", str(FPS), "-an", str(out),
    ])


def render_widgets_share_scene(fmt: str, dur: float, out: Path) -> None:
    bg = OVERLAYS_DIR / f"bg-{fmt}-07_widgets_share.png"
    rem = OVERLAYS_DIR / f"feat-{fmt}-reminder.png"
    wid = OVERLAYS_DIR / f"feat-{fmt}-widgets.png"
    shr = OVERLAYS_DIR / f"feat-{fmt}-share.png"

    t1, t2, t3 = 0.25, 2.00, 3.85
    fc = (
        f"[0:v]fps={FPS},format=rgba[bg];"
        f"[1:v]format=rgba,fade=t=in:st={t1:.2f}:d=0.45:alpha=1[r];"
        f"[2:v]format=rgba,fade=t=in:st={t2:.2f}:d=0.45:alpha=1[w];"
        f"[3:v]format=rgba,fade=t=in:st={t3:.2f}:d=0.50:alpha=1[s];"
        f"[bg][r]overlay=x=0:y='if(lt(t,{t1+0.45:.2f}), -32*(1-max(0,(t-{t1:.2f}))/0.45), 0)'[c1];"
        f"[c1][w]overlay=x=0:y='if(lt(t,{t2+0.45:.2f}), 32*(1-max(0,(t-{t2:.2f}))/0.45), 0)'[c2];"
        f"[c2][s]overlay=x=0:y='if(lt(t,{t3+0.50:.2f}), 38*(1-max(0,(t-{t3:.2f}))/0.50), 0)',"
        f"format=yuv420p[vout]"
    )
    run([
        "ffmpeg", "-y", "-loglevel", "error",
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(bg),
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(rem),
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(wid),
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(shr),
        "-filter_complex", fc,
        "-map", "[vout]", "-t", f"{dur:.3f}",
        "-c:v", "libx264", "-profile:v", "high", "-crf", "17",
        "-pix_fmt", "yuv420p", "-r", str(FPS), "-an", str(out),
    ])


def render_closing_scene(fmt: str, dur: float, out: Path) -> None:
    bg = OVERLAYS_DIR / f"bg-{fmt}-08_closing.png"
    txt = OVERLAYS_DIR / f"text-{fmt}-08_closing.png"
    fc = (
        f"[0:v]fps={FPS},format=rgba[bg];"
        f"[1:v]format=rgba,fade=t=in:st=0.20:d=0.55:alpha=1[txt];"
        f"[bg][txt]overlay=x=0:y='if(lt(t,0.75), 24*(1-max(0,(t-0.20))/0.55), 0)',"
        f"format=yuv420p[vout]"
    )
    run([
        "ffmpeg", "-y", "-loglevel", "error",
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(bg),
        "-loop", "1", "-t", f"{dur:.3f}", "-i", str(txt),
        "-filter_complex", fc,
        "-map", "[vout]", "-t", f"{dur:.3f}",
        "-c:v", "libx264", "-profile:v", "high", "-crf", "17",
        "-pix_fmt", "yuv420p", "-r", str(FPS), "-an", str(out),
    ])


def validate_video(path: Path, frame: tuple[int, int]) -> None:
    probe = json.loads(run([
        "ffprobe", "-v", "error", "-print_format", "json",
        "-show_format", "-show_streams", str(path),
    ]).stdout)
    video = next((s for s in probe["streams"] if s["codec_type"] == "video"), None)
    audio = next((s for s in probe["streams"] if s["codec_type"] == "audio"), None)
    dur = float(probe["format"]["duration"])
    mb = path.stat().st_size / (1024 * 1024)
    print(
        f"    OK {path.name}: {video['width']}x{video['height']} "
        f"{video['codec_name']} {video['pix_fmt']} {dur:.2f}s "
        f"audio={audio['codec_name']}@{audio['sample_rate']}Hz/{audio['channels']}ch ({mb:.1f} MB)",
        flush=True,
    )
    if (video["width"], video["height"]) != frame or audio is None or audio["channels"] != 2:
        sys.exit(f"VALIDATION FAILED for {path.name}")


def build_promo(fmt: str, vo: dict[str, dict], layout: dict) -> Path:
    w, h = (1080, 1920) if fmt == "vertical" else (1920, 1080)
    work = WORK_ROOT / f"promo-{fmt}"
    work.mkdir(parents=True, exist_ok=True)

    scene_paths: list[Path] = []
    voice_starts: list[tuple[Path, float]] = []
    cursor = 0.0

    for idx, beat_id in enumerate(PROMO_ORDER):
        info = vo[beat_id]
        dur = info["scene_dur"]
        scene_out = work / f"{beat_id}.mp4"
        print(f"    [{fmt}] rendering {beat_id} ({dur:.2f}s)...", flush=True)

        if beat_id == "01_opening":
            render_opening_scene(fmt, dur, scene_out)
        elif beat_id == "07_widgets_share":
            render_widgets_share_scene(fmt, dur, scene_out)
        elif beat_id == "08_closing":
            render_closing_scene(fmt, dur, scene_out)
        else:
            render_device_scene(fmt, beat_id, layout[fmt][beat_id], dur, scene_out, work)

        scene_paths.append(scene_out)
        voice_starts.append((info["wav"], cursor + info["lead"]))
        cursor += dur - (XFADE if idx < len(PROMO_ORDER) - 1 else 0.0)

    vid_only = work / "joined.mp4"
    total_dur = concat_with_xfade(scene_paths, vid_only, XFADE)
    print(f"    [{fmt}] joined video: {total_dur:.2f}s — mixing Gemini TTS + sidechain-ducked music...", flush=True)

    audio_inputs: list[str] = ["-i", str(vid_only), "-ss", "12", "-i", str(MUSIC_PATH)]
    fc_audio: list[str] = []
    vo_labels: list[str] = []
    for idx, (wav_path, start_s) in enumerate(voice_starts):
        inp_i = idx + 2
        audio_inputs += ["-i", str(wav_path)]
        ms = int(round(start_s * 1000))
        lbl = f"[vo{idx}]"
        fc_audio.append(f"[{inp_i}:a]adelay={ms}|{ms},apad=whole_dur={total_dur:.3f}{lbl}")
        vo_labels.append(lbl)

    fc_audio.append(
        f"{''.join(vo_labels)}amix=inputs={len(vo_labels)}:normalize=0,"
        f"atrim=0:{total_dur:.3f},asplit=2[vo_main][vo_sc]"
    )
    fade_out_st = max(1.0, total_dur - 2.2)
    fc_audio.append(
        f"[1:a]atrim=0:{total_dur:.3f},asetpts=PTS-STARTPTS,"
        f"aresample=44100,aformat=channel_layouts=stereo,"
        f"volume=-14dB,"
        f"afade=t=in:st=0:d=1.2,afade=t=out:st={fade_out_st:.3f}:d=2.2[mus_raw]"
    )
    fc_audio.append(
        "[mus_raw][vo_sc]sidechaincompress=threshold=0.015:ratio=6:attack=35:release=360:makeup=1[mus_duck]"
    )
    fc_audio.append(
        "[mus_duck][vo_main]amix=inputs=2:normalize=0,"
        "alimiter=limit=0.92:attack=5:release=50[aout]"
    )

    out = HERE / f"gita-promo-{fmt}.mp4"
    run([
        "ffmpeg", "-y", "-loglevel", "error",
        *audio_inputs,
        "-filter_complex", ";".join(fc_audio),
        "-map", "0:v", "-map", "[aout]",
        "-c:v", "copy",
        "-c:a", "aac", "-b:a", "192k", "-ar", "44100", "-ac", "2",
        "-shortest", "-movflags", "+faststart", str(out),
    ])
    validate_video(out, (w, h))
    return out


def copy_store_previews() -> None:
    pairs = [
        (REL12 / "video/preview.mp4", REL12 / "iphone/en/00_preview.mp4"),
        (REL12 / "video/preview-ipad.mp4", REL12 / "ipad/en/00_preview.mp4"),
        (REL12 / "video/preview-duo.mp4", REL12 / "duo/en/00_preview.mp4"),
    ]
    for src, dst in pairs:
        if src.exists():
            shutil.copy2(src, dst)
            print(f"    copied drag-and-drop preview -> {dst.relative_to(APPSTORE)}", flush=True)


def main() -> None:
    layout = json.loads((OVERLAYS_DIR / "layout.json").read_text())
    print("==> preparing Gemini TTS voiceover stems...", flush=True)
    vo = prepare_voiceover()
    est = sum(v["scene_dur"] for v in vo.values()) - XFADE * (len(PROMO_ORDER) - 1)
    print(f"    estimated promo total duration: {est:.2f}s", flush=True)

    for fmt in ["vertical", "wide"]:
        print(f"==> building gita-promo-{fmt}.mp4...", flush=True)
        build_promo(fmt, vo, layout)

    print("==> copying drag-and-drop App Store Previews into release-1.2/{iphone,ipad,duo}/en/...", flush=True)
    copy_store_previews()
    print("==> ALL BHAGAVAD GITA v7 VIDEOS READY!", flush=True)


if __name__ == "__main__":
    main()
