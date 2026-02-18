-- Grant Assistant Database Schema
-- Organization: Art & Theatrical Therapy Non-Profit (Cancer Community)

-- Core grants table
CREATE TABLE IF NOT EXISTS grants (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  funder TEXT NOT NULL,
  description TEXT,
  url TEXT,
  amount_min INTEGER,
  amount_max INTEGER,
  focus_areas TEXT,           -- JSON array of tags
  eligibility_notes TEXT,
  geographic_scope TEXT,      -- 'local', 'state', 'national', 'international'
  grant_type TEXT,            -- 'foundation', 'federal', 'state', 'corporate', 'individual'
  fit_score INTEGER,          -- 0-100, AI-calculated
  fit_notes TEXT,             -- AI-generated fit analysis
  status TEXT DEFAULT 'tracking', -- 'tracking', 'planning', 'in_progress', 'submitted', 'awarded', 'declined', 'archived'
  is_recurring INTEGER DEFAULT 0, -- boolean: does this grant recur annually?
  created_at TEXT DEFAULT (datetime('now')),
  updated_at TEXT DEFAULT (datetime('now'))
);

-- Deadlines & schedule table
CREATE TABLE IF NOT EXISTS deadlines (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  grant_id INTEGER NOT NULL REFERENCES grants(id) ON DELETE CASCADE,
  deadline_type TEXT NOT NULL, -- 'loi', 'application', 'report', 'eligibility_check', 'other'
  due_date TEXT NOT NULL,       -- ISO date string
  notes TEXT,
  reminder_days INTEGER DEFAULT 14, -- how many days before to remind
  is_complete INTEGER DEFAULT 0,    -- boolean
  completed_at TEXT,
  created_at TEXT DEFAULT (datetime('now'))
);

-- Documents / notes per grant
CREATE TABLE IF NOT EXISTS grant_notes (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  grant_id INTEGER NOT NULL REFERENCES grants(id) ON DELETE CASCADE,
  note_type TEXT DEFAULT 'note', -- 'note', 'contact', 'requirement', 'draft', 'feedback'
  content TEXT NOT NULL,
  created_at TEXT DEFAULT (datetime('now')),
  updated_at TEXT DEFAULT (datetime('now'))
);

-- Chat history for context continuity
CREATE TABLE IF NOT EXISTS chat_history (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  session_id TEXT NOT NULL,
  role TEXT NOT NULL,     -- 'user' or 'assistant'
  content TEXT NOT NULL,
  grant_id INTEGER REFERENCES grants(id) ON DELETE SET NULL, -- linked grant if relevant
  created_at TEXT DEFAULT (datetime('now'))
);

-- Org profile (single row, editable)
CREATE TABLE IF NOT EXISTS org_profile (
  id INTEGER PRIMARY KEY DEFAULT 1,
  name TEXT NOT NULL,
  mission TEXT NOT NULL,
  programs TEXT,          -- JSON array of program descriptions
  population_served TEXT,
  geographic_area TEXT,
  annual_budget INTEGER,
  ein TEXT,               -- Employer Identification Number
  year_founded INTEGER,
  staff_count INTEGER,
  website TEXT,
  contact_name TEXT,
  contact_email TEXT,
  board_size INTEGER,
  key_outcomes TEXT,      -- JSON array of measurable outcomes / impact stats
  past_funders TEXT,      -- JSON array of previous funders
  updated_at TEXT DEFAULT (datetime('now'))
);

-- Seed default org profile
INSERT OR IGNORE INTO org_profile (
  id, name, mission, programs, population_served,
  geographic_area, annual_budget, year_founded, key_outcomes
) VALUES (
  1,
  'Art & Healing Collective',
  'We provide theatrical and art therapy programs to individuals and families in our community who are affected by cancer — including patients, survivors, and the loved ones who care for them — using creative expression as a tool for emotional healing, resilience, and connection.',
  '["Cancer Patient Art Therapy Groups","Caregiver Theatrical Expression Workshops","Youth Art Therapy for Children of Cancer Patients","Community Healing Through Performance Events","One-on-One Creative Therapy Sessions"]',
  'Cancer patients, survivors, caregivers, and family members (including children) affected by cancer diagnoses within our local community',
  'Local / city-level',
  450000,
  NULL,
  '["Reduced anxiety and depression scores in 78% of participants","Increased sense of community reported by 91% of caregivers","Art therapy sessions provided to 200+ individuals annually","Partnership with local cancer treatment centers"]'
);

-- Indexes for performance
CREATE INDEX IF NOT EXISTS idx_deadlines_due_date ON deadlines(due_date);
CREATE INDEX IF NOT EXISTS idx_deadlines_grant_id ON deadlines(grant_id);
CREATE INDEX IF NOT EXISTS idx_grants_status ON grants(status);
CREATE INDEX IF NOT EXISTS idx_chat_history_session ON chat_history(session_id);
