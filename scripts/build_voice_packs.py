"""Rebuild the two private voice tracks. Run with --check to verify the cue sheet."""
import argparse
import json
import re
import wave
from contextlib import nullcontext
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
META = ROOT / "src/client/Controllers/HeroVoice.meta.json"
RATE = 32000
PAD = RATE // 8


def pack(hero, check):
    folder = ROOT / "assets" / hero.lower()
    track = ROOT / "build" / (hero + "Japanese.wav")
    if not check:
        track.parent.mkdir(exist_ok=True)
    cues = {}
    frame = 0
    with nullcontext() if check else wave.open(str(track), "wb") as out:
        if out:
            out.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        for path in sorted((folder / "voice-ja").glob("*.wav"), key=lambda p: p.stem):
            with wave.open(str(path), "rb") as clip:
                assert clip.getparams()[:3] == (1, 2, RATE), path
                size = clip.getnframes()
                assert size > 0 and path.stem.startswith(hero), path
                if out:
                    out.writeframesraw(bytes(2 * PAD) + clip.readframes(size) + bytes(2 * PAD))
                # Include a little silence on both sides for codec delay and seeking.
                cues[path.stem] = {"NumberRange": [(frame + PAD // 2) / RATE,
                                                   (frame + PAD + size + PAD // 2) / RATE]}
                frame += 2 * PAD + size
    assert cues and frame <= RATE * 420
    print(hero, len(cues), frame / RATE, "seconds")
    return cues


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    meta = json.loads(META.read_text(encoding="utf-8"))
    attrs = meta["attributes"]
    for name in ("Neji", "Guy"):
        cues = pack(name, args.check)
        previous = {k: v for k, v in attrs.items() if k.startswith(name) and isinstance(v, dict)}
        if args.check:
            assert previous == cues, f"Stale playback regions for {name}"
        else:
            for key in previous:
                del attrs[key]
            attrs.update(cues)
    if args.check:
        nagato = json.loads(META.with_name("NagatoAudio.meta.json").read_text(encoding="utf-8"))
        for path in (ROOT / "assets").glob("*/voice-ja/*.wav"):
            hero = path.parents[1].name
            settings = nagato["attributes"] if hero == "nagato" else attrs
            key = hero.capitalize() + "Japanese" if hero in ("neji", "guy") else path.stem
            assert re.fullmatch(r"rbxassetid://[1-9]\d*", settings.get(key, "")), path
    else:
        META.write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
