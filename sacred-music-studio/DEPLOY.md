# Deployment Guide — Sacred Music Studio

## Architecture

```
iPad Safari  ──→  Vercel (Next.js frontend)
                      ↕
               GPU Cloud VM (FastAPI + Celery)
                      ↕
               Redis (job queue)   +   Cloudflare R2 (file storage)
```

---

## Step 1 — Cloudflare R2 Storage

1. Log in at dash.cloudflare.com → **R2 Object Storage** → **Create bucket**
2. Name it `sacred-music-studio`
3. Enable **Public access** (or use presigned URLs)
4. Go to **Manage R2 API tokens** → Create token with Read+Write on your bucket
5. Copy: Account ID, Access Key ID, Secret Access Key, Public bucket URL

---

## Step 2 — Backend GPU Server

Recommended providers: **RunPod** (cheapest GPU), **Lambda Labs**, **AWS EC2 g4dn.xlarge**

```bash
# On the server:
git clone <this-repo>
cd sacred-music-studio/backend

cp .env.example .env
# Fill in all values in .env

docker compose up -d
```

The API runs on port 8000. Point a domain at it (Cloudflare proxy recommended).

### Minimum server specs
| | Minimum | Recommended |
|---|---|---|
| GPU | NVIDIA T4 (16 GB) | A10G (24 GB) |
| RAM | 16 GB | 32 GB |
| Storage | 50 GB | 100 GB |
| CPU | 4 cores | 8 cores |

---

## Step 3 — Frontend on Vercel

```bash
cd sacred-music-studio/frontend
npx vercel deploy
```

Set environment variable in Vercel dashboard:
```
NEXT_PUBLIC_API_URL = https://your-backend-domain.com
```

---

## Step 4 — Add to iPad Home Screen

1. Open the Vercel URL in Safari on iPad
2. Tap the Share button → **Add to Home Screen**
3. The app runs fullscreen as a PWA

---

## Processing Pipeline Summary

```
Audio upload (WAV/FLAC/AIFF/MP3)
    ↓
Demucs htdemucs_6s
    → vocals.wav   (Choir — SATB)
    → bass.wav     (Contrabass, bassoon, tuba)
    → drums.wav    (Timpani, percussion)
    → piano.wav    (Piano, harp)
    → other.wav    (Strings, winds, brass — mixed)
    ↓ (per stem)
Spotify Basic Pitch  →  .mid files
    ↓
music21
    → SATB voice separation (for choir stem)
    → Latin lyric alignment (if text provided)
    → Key/time signature detection
    → MusicXML export
    ↓
LilyPond
    → Individual part PDFs
    → Full conductor's score PDF
```

---

## Editing Generated Scores

The generated MusicXML files can be opened directly in:
- **MuseScore 4** (free) — best for editing and re-export
- **Sibelius** / **Finale** — professional notation editors
- **Dorico** — excellent for orchestral engraving

Download the MusicXML from the stems panel and open in your notation editor
for final review before concert printing.
