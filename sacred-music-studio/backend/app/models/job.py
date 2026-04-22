from pydantic import BaseModel, Field
from typing import Optional
from enum import Enum
import uuid
from datetime import datetime


class JobStatus(str, Enum):
    QUEUED = "queued"
    SEPARATING = "separating"
    TRANSCRIBING = "transcribing"
    GENERATING_NOTATION = "generating_notation"
    COMPLETE = "complete"
    FAILED = "failed"


# Maps Demucs stem names to meaningful orchestra labels
STEM_LABELS: dict[str, str] = {
    "vocals": "Choir",
    "bass": "Bass Instruments",
    "drums": "Percussion",
    "piano": "Piano / Harp",
    "guitar": "Other Melodic",
    "other": "Strings / Winds / Brass",
}


class Stem(BaseModel):
    stem_key: str          # demucs stem name (e.g. "vocals")
    label: str             # human label (e.g. "Choir")
    audio_url: str         # R2 presigned URL to WAV
    midi_url: Optional[str] = None
    musicxml_url: Optional[str] = None
    pdf_url: Optional[str] = None


class Job(BaseModel):
    id: str = Field(default_factory=lambda: str(uuid.uuid4()))
    created_at: str = Field(default_factory=lambda: datetime.utcnow().isoformat())
    status: JobStatus = JobStatus.QUEUED
    progress: int = 0          # 0-100
    status_message: str = "Queued for processing"
    original_filename: str = ""
    original_audio_url: Optional[str] = None
    stems: list[Stem] = []
    full_score_pdf_url: Optional[str] = None
    latin_text: Optional[str] = None
    error: Optional[str] = None


class CreateJobRequest(BaseModel):
    latin_text: Optional[str] = None   # user-provided Latin lyrics


class JobStatusResponse(BaseModel):
    id: str
    status: JobStatus
    progress: int
    status_message: str
    stems: list[Stem] = []
    full_score_pdf_url: Optional[str] = None
    error: Optional[str] = None
