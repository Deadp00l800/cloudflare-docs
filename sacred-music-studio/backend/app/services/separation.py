"""
Audio stem separation using Demucs htdemucs_6s model.

For classical orchestral music the 6-stem model maps as:
  vocals  → Choir (SATB)
  bass    → Bass instruments (contrabass, bassoon, tuba)
  drums   → Percussion (timpani, snare, cymbals)
  piano   → Piano / Harp
  guitar  → Other melodic (rarely present; catches some winds)
  other   → Strings, winds, brass (dense mix — unavoidable with current models)
"""

import os
import subprocess
import shutil
from pathlib import Path
from app.config import get_settings

settings = get_settings()

DEMUCS_STEMS = ["vocals", "bass", "drums", "piano", "guitar", "other"]


def separate(audio_path: str, output_dir: str) -> dict[str, str]:
    """
    Run Demucs on audio_path. Returns dict mapping stem name → wav path.
    """
    os.makedirs(output_dir, exist_ok=True)
    cmd = [
        "python", "-m", "demucs",
        "--name", settings.demucs_model,
        "--out", output_dir,
        "--mp3",          # faster I/O during processing
        "--two-stems", "no",
        audio_path,
    ]
    # Use wav output for lossless stems
    cmd = [
        "python", "-m", "demucs",
        "--name", settings.demucs_model,
        "--out", output_dir,
        audio_path,
    ]

    result = subprocess.run(cmd, capture_output=True, text=True, timeout=1800)
    if result.returncode != 0:
        raise RuntimeError(f"Demucs failed: {result.stderr}")

    base_name = Path(audio_path).stem
    demucs_out = Path(output_dir) / settings.demucs_model / base_name

    stem_paths: dict[str, str] = {}
    for stem in DEMUCS_STEMS:
        wav = demucs_out / f"{stem}.wav"
        if wav.exists():
            stem_paths[stem] = str(wav)

    return stem_paths
