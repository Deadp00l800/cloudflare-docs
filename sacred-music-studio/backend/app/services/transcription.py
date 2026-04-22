"""
Audio-to-MIDI transcription using Spotify Basic Pitch.

Each separated stem is transcribed independently, giving us a MIDI file
per orchestral section. For the choir stem this produces SATB voice candidates
which notation.py further processes into separate staves.
"""

import os
from pathlib import Path
from basic_pitch.inference import predict_and_save
from basic_pitch import ICASSP_2022_MODEL_PATH


def transcribe(audio_path: str, output_dir: str) -> str:
    """
    Transcribe a single audio stem to MIDI.
    Returns path to the generated .mid file.
    """
    os.makedirs(output_dir, exist_ok=True)
    stem = Path(audio_path).stem

    predict_and_save(
        audio_path_list=[audio_path],
        output_directory=output_dir,
        save_midi=True,
        sonify_midi=False,
        save_model_outputs=False,
        save_notes=False,
        minimum_frequency=27.5,     # A0 — full orchestra range
        maximum_frequency=4186.0,   # C8
        minimum_note_length=0.058,  # ~1/16 note at 120 bpm — avoids ghost notes
        onset_threshold=0.5,
        frame_threshold=0.3,
        multiple_pitch_bends=False,
    )

    # basic_pitch appends "_basic_pitch.mid" to the stem name
    midi_path = Path(output_dir) / f"{stem}_basic_pitch.mid"
    if not midi_path.exists():
        raise FileNotFoundError(f"Expected MIDI at {midi_path}")

    return str(midi_path)
