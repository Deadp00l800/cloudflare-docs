# GrantGuide — AI Grant Assistant

An AI-powered grant procurement assistant built for the **Art & Healing Collective** — a non-profit providing theatrical and art therapy to cancer patients, survivors, and their families.

## Features

- **AI Chat Assistant** — Ask questions about grants, get LOI help, funder research, and strategy advice. The AI knows your org deeply.
- **Grant Database** — Track every opportunity: funder, amount, status, focus areas, notes.
- **AI Fit Scoring** — Automatically scores each grant 0–100 based on alignment with your org's mission and eligibility.
- **Deadline Scheduler** — Track LOI, application, and reporting deadlines with urgency indicators.
- **Org Profile** — A living profile of your organization that feeds into every AI response.

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Runtime | Cloudflare Workers |
| Database | Cloudflare D1 (SQLite at the edge) |
| AI Model | Workers AI (`llama-3.1-70b-instruct`) |
| Frontend | Single-page app (served inline from Worker) |
| Storage | KV Namespace (session caching) |

## Quick Start

### 1. Prerequisites

```bash
npm install -g wrangler
wrangler login
```

### 2. Install dependencies

```bash
cd grant-assistant
npm install
```

### 3. Create D1 database

```bash
npm run db:create
# Copy the database_id from output and paste into wrangler.toml
```

### 4. Update wrangler.toml

Replace the placeholder values in `wrangler.toml`:
- `database_id` — from step 3
- `GRANT_ASSISTANT_KV` id — create with `wrangler kv namespace create GRANT_ASSISTANT_KV`

### 5. Initialize the database schema

```bash
# For local dev:
npm run db:init

# For production:
npm run db:init:remote
```

### 6. Run locally

```bash
npm run dev
# Opens at http://localhost:8787
```

### 7. Deploy to production

```bash
npm run deploy
```

## API Reference

### Grants
| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/api/grants` | List all grants (supports `?status=`, `?q=`, `?upcoming=N`) |
| `POST` | `/api/grants` | Add a grant |
| `GET` | `/api/grants/:id` | Get grant with deadlines + notes |
| `PUT` | `/api/grants/:id` | Update a grant |
| `DELETE` | `/api/grants/:id` | Remove a grant |
| `POST` | `/api/grants/score/:id` | AI fit-score a grant |
| `POST` | `/api/grants/:id/notes` | Add a note to a grant |

### Deadlines
| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/api/deadlines` | List deadlines (supports `?grant_id=`, `?upcoming=true`, `?days=N`) |
| `POST` | `/api/deadlines` | Add a deadline |
| `PUT` | `/api/deadlines/:id` | Update a deadline |
| `PUT` | `/api/deadlines/:id/complete` | Mark deadline complete |
| `DELETE` | `/api/deadlines/:id` | Remove a deadline |

### Chat
| Method | Path | Description |
|--------|------|-------------|
| `POST` | `/api/chat` | Send message to GrantGuide AI |

Body: `{ "message": "...", "sessionId": "...", "grantContext": 123 }`

### Organization Profile
| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/api/org` | Get org profile |
| `PUT` | `/api/org` | Update org profile |

### Dashboard
| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/api/dashboard` | Aggregated stats + upcoming deadlines |

## Customizing for Your Organization

Edit the org profile in the web app (Org Profile tab) or update the seed in `schema.sql` before running `db:init`. The AI system prompt in `src/chat.ts` is pre-loaded with your org's details but the live database profile always takes precedence.

## Grant Categories Pre-Wired into the AI

The assistant is trained to look for grants in:
- **Cancer support**: ACS, Livestrong, Susan G. Komen, NCI Community Benefit
- **Arts & healing**: NEA, state arts councils, Surdna Foundation, Kresge Foundation
- **Mental health**: SAMHSA, mental health foundations
- **Caregiver support**: AARP Foundation, caregiver-specific grants
- **Children & youth**: Annie E. Casey, Robert Wood Johnson, HRSA
- **Hospital community benefit**: Local health system grants
- **Corporate health philanthropy**: Healthcare company foundations
