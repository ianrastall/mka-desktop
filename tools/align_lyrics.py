# /// script
# requires-python = ">=3.10,<3.14"
# dependencies = ["openai-whisper==20250625", "stable-ts==2.19.1", "srt==3.5.3"]
# ///
"""Align line-timed SubRip lyrics to audio and export Matroska-ready ASS."""

import argparse
import re
from pathlib import Path

import srt
import stable_whisper


ASS_HEADER = """[Script Info]
ScriptType: v4.00+

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Arial,20,&H00FFFFFF,&H0000FFFF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,1,0,2,10,10,10,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
"""


def ass_time(centiseconds):
    seconds, hundredths = divmod(centiseconds, 100)
    minutes, seconds = divmod(seconds, 60)
    hours, minutes = divmod(minutes, 60)
    return f"{hours}:{minutes:02}:{seconds:02}.{hundredths:02}"


def clean_caption(text):
    text = re.sub(r"</?(?:b|i|u|s|font)\b[^>]*>", "", text, flags=re.IGNORECASE)
    return " ".join(text.split())


def karaoke_text(cue, words):
    """Give each word an explicit onset so silence does not compress the timing."""
    if not words or "".join(word["word"] for word in words).strip() != cue["text"]:
        return None
    cue_start = round(cue["start"] * 100)
    cue_end = round(cue["end"] * 100)
    parts = []
    previous_start = -1
    for word in words:
        start = max(cue_start, round(word["start"] * 100)) - cue_start
        end = min(cue_end, round(word["end"] * 100)) - cue_start
        if start <= previous_start or end <= start:
            return None
        parts.append(fr"{{\kt{start}\k{end - start}}}" + word["word"])
        previous_start = start
    return "".join(parts)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("audio", type=Path, help="audio with the same timeline as the SubRip file")
    parser.add_argument("lyrics", type=Path, help="UTF-8 SubRip lyrics")
    parser.add_argument("output", type=Path, help="new ASS subtitle file")
    parser.add_argument("--language", default="en")
    parser.add_argument("--model", default="small")
    parser.add_argument("--device", default=None, help="cpu or cuda (defaults to Whisper's device selection)")
    args = parser.parse_args()
    if args.output.exists():
        parser.error(f"output already exists: {args.output}")
    cues = [
        {"start": cue.start.total_seconds(), "end": cue.end.total_seconds(), "text": clean_caption(cue.content)}
        for cue in srt.sort_and_reindex(srt.parse(args.lyrics.read_text(encoding="utf-8-sig")))
    ]
    cues = [cue for cue in cues if cue["text"] and round(cue["end"] * 100) > round(cue["start"] * 100)]
    if not cues:
        parser.error("the SubRip file contains no usable cues")

    model = stable_whisper.load_model(args.model, device=args.device)
    # Each aligned segment corresponds to one input lyric cue.
    result = model.align_words(str(args.audio), cues, language=args.language, regroup=False, inplace=False)
    events = []
    timed = 0
    for cue, segment in zip(cues, result.to_dict()["segments"], strict=True):
        text = karaoke_text(cue, segment.get("words"))
        timed += text is not None
        start = ass_time(round(cue["start"] * 100))
        end = ass_time(round(cue["end"] * 100))
        events.append(f"Dialogue: 0,{start},{end},Default,,0,0,0,,{text or cue['text']}")
    if not timed:
        parser.error("no cues produced usable word timings")
    with args.output.open("x", encoding="utf-8", newline="\n") as output:
        output.write(ASS_HEADER + "\n".join(events) + "\n")
    print(f"Word timings added to {timed} of {len(cues)} lyric cues. Review the timing against playback.")


if __name__ == "__main__":
    main()
