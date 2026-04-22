FROM pytorch/pytorch:2.3.1-cuda12.1-cudnn8-runtime

WORKDIR /app

# System dependencies: LilyPond for sheet music engraving
RUN apt-get update && apt-get install -y --no-install-recommends \
    lilypond \
    ffmpeg \
    libsndfile1 \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Pre-download Demucs model weights at build time (saves cold-start time)
RUN python -c "import demucs.pretrained; demucs.pretrained.get_model('htdemucs_6s')"

# Pre-download Basic Pitch model
RUN python -c "from basic_pitch import ICASSP_2022_MODEL_PATH; print(ICASSP_2022_MODEL_PATH)"

COPY app/ app/

EXPOSE 8000

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "2"]
