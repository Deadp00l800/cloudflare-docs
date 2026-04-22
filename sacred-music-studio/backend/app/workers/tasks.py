"""
Celery tasks for async audio processing pipeline.

Flow: upload → separate → transcribe (per stem) → notation → upload outputs → done
"""

import os
import json
import shutil
from pathlib import Path
from celery import Celery
from celery.utils.log import get_task_logger

from app.config import get_settings
from app.models.job import JobStatus, STEM_LABELS
from app.services import separation, transcription, notation, storage

settings = get_settings()
logger = get_task_logger(__name__)

celery_app = Celery("sacred_music", broker=settings.redis_url, backend=settings.redis_url)
celery_app.conf.task_track_started = True

# In-memory job store (replace with Redis hash or Postgres in production)
import redis as redis_lib
_redis = redis_lib.from_url(settings.redis_url)


def _save_job(job_id: str, data: dict):
    _redis.set(f"job:{job_id}", json.dumps(data), ex=86400 * 7)


def get_job(job_id: str) -> dict | None:
    raw = _redis.get(f"job:{job_id}")
    return json.loads(raw) if raw else None


def _update(job_id: str, **kwargs):
    job = get_job(job_id) or {}
    job.update(kwargs)
    _save_job(job_id, job)


@celery_app.task(bind=True, max_retries=2)
def process_audio(self, job_id: str, local_audio_path: str, latin_text: str | None = None):
    work_dir = Path(settings.temp_dir) / job_id

    try:
        # ── Stage 1: Separate stems ──────────────────────────────────────────
        _update(job_id, status=JobStatus.SEPARATING, progress=5,
                status_message="Separating orchestral stems…")
        logger.info(f"[{job_id}] Separating {local_audio_path}")

        stems_dir = work_dir / "stems"
        stem_paths = separation.separate(local_audio_path, str(stems_dir))

        _update(job_id, progress=35, status_message="Stems separated. Transcribing to MIDI…")

        # ── Stage 2: Transcribe each stem to MIDI ───────────────────────────
        _update(job_id, status=JobStatus.TRANSCRIBING)
        midi_dir = work_dir / "midi"
        midi_paths: dict[str, str] = {}
        total_stems = len(stem_paths)

        for i, (stem_key, wav_path) in enumerate(stem_paths.items()):
            _update(job_id,
                    progress=35 + int(20 * i / total_stems),
                    status_message=f"Transcribing {STEM_LABELS.get(stem_key, stem_key)}…")
            midi_paths[stem_key] = transcription.transcribe(wav_path, str(midi_dir))

        _update(job_id, progress=55, status_message="Generating music notation…")

        # ── Stage 3: MIDI → MusicXML → PDF ──────────────────────────────────
        _update(job_id, status=JobStatus.GENERATING_NOTATION)
        notation_dir = work_dir / "notation"
        musicxml_paths: dict[str, str] = {}
        pdf_paths: dict[str, str] = {}

        for i, (stem_key, midi_path) in enumerate(midi_paths.items()):
            _update(job_id,
                    progress=55 + int(25 * i / total_stems),
                    status_message=f"Engraving {STEM_LABELS.get(stem_key, stem_key)} sheet music…")

            xml_path = notation.midi_to_musicxml(
                midi_path, str(notation_dir), stem_key,
                latin_text=(latin_text if stem_key == "vocals" else None),
            )
            musicxml_paths[stem_key] = xml_path

            pdf_path = notation.musicxml_to_pdf(
                xml_path, str(notation_dir), settings.lilypond_path
            )
            pdf_paths[stem_key] = pdf_path

        # Full conductor's score
        _update(job_id, progress=82, status_message="Building full conductor's score…")
        full_pdf = notation.build_full_score(musicxml_paths, str(notation_dir), settings.lilypond_path)

        # ── Stage 4: Upload everything to R2 ────────────────────────────────
        _update(job_id, progress=88, status_message="Uploading files…")
        stems_out = []

        for stem_key, wav_path in stem_paths.items():
            audio_url = storage.upload_file(wav_path, f"jobs/{job_id}/stems/{stem_key}.wav", "audio/wav")
            midi_url  = storage.upload_file(midi_paths[stem_key], f"jobs/{job_id}/midi/{stem_key}.mid", "audio/midi") if stem_key in midi_paths else None
            xml_url   = storage.upload_file(musicxml_paths[stem_key], f"jobs/{job_id}/notation/{stem_key}.musicxml", "application/xml") if stem_key in musicxml_paths else None
            pdf_url   = storage.upload_file(pdf_paths[stem_key], f"jobs/{job_id}/notation/{stem_key}.pdf", "application/pdf") if stem_key in pdf_paths else None

            stems_out.append({
                "stem_key": stem_key,
                "label": STEM_LABELS.get(stem_key, stem_key),
                "audio_url": audio_url,
                "midi_url": midi_url,
                "musicxml_url": xml_url,
                "pdf_url": pdf_url,
            })

        full_score_url = storage.upload_file(full_pdf, f"jobs/{job_id}/notation/full_score.pdf", "application/pdf")

        _update(job_id,
                status=JobStatus.COMPLETE,
                progress=100,
                status_message="Complete",
                stems=stems_out,
                full_score_pdf_url=full_score_url)

    except Exception as exc:
        logger.exception(f"[{job_id}] Processing failed: {exc}")
        _update(job_id, status=JobStatus.FAILED, error=str(exc), status_message="Processing failed")
        raise self.retry(exc=exc, countdown=10) if self.request.retries < self.max_retries else exc

    finally:
        shutil.rmtree(work_dir, ignore_errors=True)
