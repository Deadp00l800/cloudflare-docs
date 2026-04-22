"""
MIDI → MusicXML → LilyPond PDF pipeline using music21.

For choir stems: attempts SATB voice separation by pitch range clustering.
  Soprano: C4–A5  Alto: G3–D5  Tenor: C3–A4  Bass: E2–E4
Latin text (if provided by user) is attached to the vocal part syllable-by-syllable.
"""

import os
import subprocess
import re
from pathlib import Path
from typing import Optional
from music21 import converter, stream, note, chord, tempo, meter, key, instrument, clef


SATB_RANGES = {
    "Soprano": (60, 81),   # C4–A5
    "Alto":    (55, 74),   # G3–D5
    "Tenor":   (48, 69),   # C3–A4
    "Bass":    (40, 64),   # E2–E4
}

STEM_INSTRUMENTS = {
    "vocals": instrument.Choir(),
    "bass":   instrument.Contrabass(),
    "drums":  instrument.Percussion(),
    "piano":  instrument.Piano(),
    "guitar": instrument.Oboe(),   # closest approximation for winds
    "other":  instrument.StringInstrument(),
}


def midi_to_musicxml(
    midi_path: str,
    output_dir: str,
    stem_key: str,
    latin_text: Optional[str] = None,
) -> str:
    """
    Convert MIDI to MusicXML. Returns path to .musicxml file.
    """
    os.makedirs(output_dir, exist_ok=True)
    score = converter.parse(midi_path)

    # Assign instrument metadata
    inst = STEM_INSTRUMENTS.get(stem_key, instrument.Piano())
    for part in score.parts:
        part.insert(0, inst)
        _quantize_part(part)

    # For choir, attempt SATB voice separation
    if stem_key == "vocals" and len(score.parts) > 0:
        score = _split_satb(score, latin_text)
    elif latin_text and stem_key == "vocals":
        _attach_lyrics(score.parts[0], latin_text)

    out_path = Path(output_dir) / f"{Path(midi_path).stem}.musicxml"
    score.write("musicxml", fp=str(out_path))
    return str(out_path)


def musicxml_to_pdf(musicxml_path: str, output_dir: str, lilypond_bin: str = "lilypond") -> str:
    """
    Render MusicXML to PDF via LilyPond. Returns path to .pdf file.
    """
    os.makedirs(output_dir, exist_ok=True)
    stem = Path(musicxml_path).stem

    # music21 can write LilyPond directly from a parsed score
    score = converter.parse(musicxml_path)
    ly_path = Path(output_dir) / f"{stem}.ly"
    score.write("lily", fp=str(ly_path))

    # Inject professional engraving settings into the LilyPond file
    _prepend_lilypond_header(ly_path, stem)

    pdf_stem = Path(output_dir) / stem
    result = subprocess.run(
        [lilypond_bin, "--pdf", f"--output={pdf_stem}", str(ly_path)],
        capture_output=True,
        text=True,
        timeout=300,
    )
    if result.returncode != 0:
        raise RuntimeError(f"LilyPond failed: {result.stderr}")

    pdf_path = str(pdf_stem) + ".pdf"
    if not Path(pdf_path).exists():
        raise FileNotFoundError(f"LilyPond did not produce {pdf_path}")

    return pdf_path


def build_full_score(musicxml_paths: dict[str, str], output_dir: str, lilypond_bin: str = "lilypond") -> str:
    """
    Combine all stems into a single conductor's score PDF.
    """
    os.makedirs(output_dir, exist_ok=True)
    combined = stream.Score()

    part_order = ["vocals", "piano", "guitar", "other", "bass", "drums"]
    for stem_key in part_order:
        if stem_key not in musicxml_paths:
            continue
        stem_score = converter.parse(musicxml_paths[stem_key])
        for part in stem_score.parts:
            combined.append(part)

    ly_path = Path(output_dir) / "full_score.ly"
    combined.write("lily", fp=str(ly_path))
    _prepend_lilypond_header(ly_path, "Full Score – Conductor")

    pdf_stem = Path(output_dir) / "full_score"
    result = subprocess.run(
        [lilypond_bin, "--pdf", f"--output={pdf_stem}", str(ly_path)],
        capture_output=True,
        text=True,
        timeout=600,
    )
    if result.returncode != 0:
        raise RuntimeError(f"LilyPond full score failed: {result.stderr}")

    return str(pdf_stem) + ".pdf"


def _quantize_part(part: stream.Part, beat_divisor: int = 16):
    """Quantize note start/duration to nearest 1/16 to clean up ML transcription noise."""
    for n in part.flatten().notes:
        n.quarterLength = round(n.quarterLength * beat_divisor) / beat_divisor
        if n.quarterLength <= 0:
            n.quarterLength = 1 / beat_divisor


def _split_satb(score: stream.Score, latin_text: Optional[str]) -> stream.Score:
    """
    Heuristically split a choir part into SATB by note pitch ranges.
    Notes that fall within multiple ranges are assigned to the closest centroid.
    """
    satb_parts = {name: stream.Part() for name in SATB_RANGES}
    for part_name, p in satb_parts.items():
        p.insert(0, instrument.Choir())
        p.partName = part_name

    all_notes: list[note.Note] = []
    for part in score.parts:
        for n in part.flatten().notes:
            if isinstance(n, note.Note):
                all_notes.append(n)
            elif isinstance(n, chord.Chord):
                all_notes.extend(n.notes)

    for n in all_notes:
        target = _assign_voice(n.pitch.midi)
        satb_parts[target].append(n)

    if latin_text:
        _attach_lyrics(satb_parts["Soprano"], latin_text)

    new_score = stream.Score()
    for name in ["Soprano", "Alto", "Tenor", "Bass"]:
        new_score.append(satb_parts[name])
    return new_score


def _assign_voice(midi_pitch: int) -> str:
    centroids = {name: (low + high) / 2 for name, (low, high) in SATB_RANGES.items()}
    return min(centroids, key=lambda name: abs(centroids[name] - midi_pitch))


def _attach_lyrics(part: stream.Part, latin_text: str):
    """Distribute Latin syllables across notes in a part."""
    from music21 import note as m21note
    syllables = _syllabify_latin(latin_text)
    notes = [n for n in part.flatten().notes if isinstance(n, m21note.Note)]
    for i, n in enumerate(notes):
        if i < len(syllables):
            from music21.note import Lyric
            n.addLyric(syllables[i])


def _syllabify_latin(text: str) -> list[str]:
    """
    Naive Latin syllabification: split on vowel clusters.
    Produces a flat list of syllables for mapping to notes.
    """
    words = text.split()
    syllables = []
    for word in words:
        # Simple: split before each consonant-vowel pair
        parts = re.findall(r'[bcdfghjklmnpqrstvwxyz]*[aeiouAEIOU]+[bcdfghjklmnpqrstvwxyz]*', word, re.IGNORECASE)
        syllables.extend(parts if parts else [word])
    return syllables


def _prepend_lilypond_header(ly_path: Path, title: str):
    original = ly_path.read_text()
    header = f"""\\version "2.24.0"
\\header {{
  title = "{title}"
  tagline = "Sacred Music Studio"
}}
\\paper {{
  #(set-paper-size "letter")
  top-margin = 15\\mm
  bottom-margin = 15\\mm
  left-margin = 20\\mm
  right-margin = 20\\mm
  between-system-space = 10\\mm
}}
"""
    ly_path.write_text(header + original)
