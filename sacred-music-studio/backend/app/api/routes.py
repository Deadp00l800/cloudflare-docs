import os
import uuid
import shutil
import aiofiles
from pathlib import Path
from fastapi import APIRouter, UploadFile, File, Form, HTTPException, BackgroundTasks
from fastapi.responses import JSONResponse
from typing import Optional

from app.config import get_settings
from app.models.job import Job, JobStatus, JobStatusResponse
from app.workers.tasks import process_audio, get_job, _save_job

settings = get_settings()
router = APIRouter()

ALLOWED_EXTENSIONS = {".wav", ".flac", ".aiff", ".mp3", ".m4a", ".ogg"}
MAX_BYTES = settings.max_audio_size_mb * 1024 * 1024


@router.post("/jobs", status_code=202)
async def create_job(
    audio: UploadFile = File(...),
    latin_text: Optional[str] = Form(None),
):
    ext = Path(audio.filename or "").suffix.lower()
    if ext not in ALLOWED_EXTENSIONS:
        raise HTTPException(400, f"Unsupported format: {ext}. Use WAV, FLAC, AIFF, MP3, or M4A.")

    job_id = str(uuid.uuid4())
    work_dir = Path(settings.temp_dir) / job_id
    work_dir.mkdir(parents=True, exist_ok=True)

    local_path = work_dir / f"original{ext}"
    size = 0
    async with aiofiles.open(local_path, "wb") as f:
        while chunk := await audio.read(1024 * 1024):
            size += len(chunk)
            if size > MAX_BYTES:
                shutil.rmtree(work_dir, ignore_errors=True)
                raise HTTPException(413, f"File exceeds {settings.max_audio_size_mb} MB limit.")
            await f.write(chunk)

    job = Job(
        id=job_id,
        original_filename=audio.filename or "audio",
        latin_text=latin_text,
    )
    _save_job(job_id, job.model_dump())

    # Dispatch Celery task
    process_audio.delay(job_id, str(local_path), latin_text)

    return {"job_id": job_id, "status": JobStatus.QUEUED}


@router.get("/jobs/{job_id}", response_model=JobStatusResponse)
async def get_job_status(job_id: str):
    data = get_job(job_id)
    if not data:
        raise HTTPException(404, "Job not found")
    return JobStatusResponse(**data)


@router.get("/jobs/{job_id}/stems")
async def get_stems(job_id: str):
    data = get_job(job_id)
    if not data:
        raise HTTPException(404, "Job not found")
    if data.get("status") != JobStatus.COMPLETE:
        raise HTTPException(409, "Processing not complete yet")
    return {"stems": data.get("stems", [])}


@router.get("/jobs/{job_id}/score")
async def get_full_score(job_id: str):
    data = get_job(job_id)
    if not data:
        raise HTTPException(404, "Job not found")
    if data.get("status") != JobStatus.COMPLETE:
        raise HTTPException(409, "Processing not complete yet")
    return {"full_score_pdf_url": data.get("full_score_pdf_url")}
