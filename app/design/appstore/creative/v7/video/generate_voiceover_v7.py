#!/usr/bin/env python3
"""Generate per-beat warm studio narration for Bhagavad Gita v7 promo via Gemini TTS.

Uses GEMINI_API_KEY from the environment and saves 24kHz WAV clips + a JSON
timing manifest into /tmp/gita-v7-video/audio/.
"""

from __future__ import annotations

import base64
import json
import os
import sys
import urllib.error
import urllib.request
import wave
from pathlib import Path

OUT_DIR = Path("/tmp/gita-v7-video/audio")
MODEL = os.environ.get("GEMINI_TTS_MODEL", "gemini-2.5-flash-preview-tts")
VOICE = os.environ.get("GEMINI_TTS_VOICE", "Sulafat")

STYLE_DIRECTOR = (
    "Speak warmly, calmly, and clearly in a serene modern Apple-commercial narrator voice. "
    "Unhurried natural pacing, gentle warmth, crisp diction. "
    "Read ONLY the exact sentence below without adding any extra words:\n\n"
)

BEATS = [
    (
        "01_opening",
        "The Bhagavad Gita. Timeless wisdom, now effortless to read every single day.",
    ),
    (
        "02_sanskrit_hindi",
        "Read all seven hundred verses across eighteen chapters in the original Sanskrit, with clear Hindi translation and commentary.",
    ),
    (
        "03_english_wordbyword",
        "Switch to English in one tap, with pronunciation marks and every single Sanskrit word explained.",
    ),
    (
        "04_duo_book",
        "Built natively for iPhone Duo. Unfold it like a real book, with the verse and its meaning side by side.",
    ),
    (
        "05_search",
        "Search any verse by word, meaning, or chapter — instantly, and completely offline.",
    ),
    (
        "06_progress_goals",
        "Read at your own pace. Track every chapter, build a calm daily streak, and unlock thirty five milestones along the way.",
    ),
    (
        "07_widgets_share",
        "Set a gentle daily reminder, pin a verse to your Home Screen, or share any shloka as a clean card.",
    ),
    (
        "08_closing",
        "Bhagavad Gita. Every verse, explained. No ads, no tracking, completely offline.",
    ),
]


def synthesize(api_key: str, text: str, dest: Path) -> float:
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{MODEL}:generateContent"
    payload = {
        "contents": [{"parts": [{"text": STYLE_DIRECTOR + text}]}],
        "generationConfig": {
            "responseModalities": ["AUDIO"],
            "speechConfig": {
                "voiceConfig": {
                    "prebuiltVoiceConfig": {"voiceName": VOICE}
                }
            },
        },
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "Content-Type": "application/json",
            "x-goog-api-key": api_key,
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            data = json.loads(resp.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"Gemini TTS HTTP {exc.code}: {body[:500]}") from exc

    parts = data["candidates"][0]["content"]["parts"]
    inline = next(p["inlineData"] for p in parts if "inlineData" in p)
    pcm = base64.b64decode(inline["data"])
    mime = inline.get("mimeType", "audio/L16;codec=pcm;rate=24000")
    rate = 24000
    for token in mime.split(";"):
        if token.strip().startswith("rate="):
            rate = int(token.strip().split("=")[1])

    with wave.open(str(dest), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(rate)
        wf.writeframes(pcm)

    return len(pcm) / (rate * 2)


def main() -> None:
    api_key = os.environ.get("GEMINI_API_KEY") or os.environ.get("GOOGLE_API_KEY")
    if not api_key:
        sys.exit("error: GEMINI_API_KEY is not set")

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    manifest = {"model": MODEL, "voice": VOICE, "clips": []}

    for beat_id, line in BEATS:
        wav_path = OUT_DIR / f"{beat_id}.wav"
        dur = synthesize(api_key, line, wav_path)
        print(f"  {beat_id}: {dur:.2f}s -> {wav_path.name}", flush=True)
        manifest["clips"].append({
            "id": beat_id,
            "file": wav_path.name,
            "duration": round(dur, 3),
            "text": line,
        })

    (OUT_DIR / "manifest.json").write_text(json.dumps(manifest, indent=2))
    total = sum(c["duration"] for c in manifest["clips"])
    print(f"==> generated {len(BEATS)} Gita Gemini TTS clips ({total:.1f}s spoken total)", flush=True)


if __name__ == "__main__":
    main()
