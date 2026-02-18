/**
 * Serves the single-page web application
 */

export function serveUI(path: string): Response {
  // All non-API routes get the SPA shell
  if (path === '/' || !path.startsWith('/api')) {
    return new Response(HTML, {
      headers: { 'Content-Type': 'text/html; charset=utf-8' },
    });
  }
  return new Response('Not found', { status: 404 });
}

const HTML = `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>GrantGuide — Art & Healing Collective</title>
  <style>
    :root {
      --bg: #0f1117;
      --surface: #1a1d27;
      --surface2: #22263a;
      --border: #2e334d;
      --accent: #6c63ff;
      --accent2: #a78bfa;
      --success: #34d399;
      --warning: #fbbf24;
      --danger: #f87171;
      --text: #e2e8f0;
      --muted: #8892b0;
      --radius: 10px;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { font-family: 'Segoe UI', system-ui, sans-serif; background: var(--bg); color: var(--text); height: 100vh; display: flex; flex-direction: column; }

    /* Header */
    header { background: var(--surface); border-bottom: 1px solid var(--border); padding: 12px 20px; display: flex; align-items: center; gap: 12px; flex-shrink: 0; }
    .logo { width: 36px; height: 36px; background: linear-gradient(135deg, var(--accent), var(--accent2)); border-radius: 8px; display: flex; align-items: center; justify-content: center; font-size: 18px; }
    header h1 { font-size: 1.1rem; font-weight: 700; }
    header span { font-size: 0.8rem; color: var(--muted); }
    .nav-tabs { margin-left: auto; display: flex; gap: 4px; }
    .tab-btn { background: none; border: 1px solid transparent; color: var(--muted); padding: 6px 14px; border-radius: 6px; cursor: pointer; font-size: 0.85rem; transition: all 0.15s; }
    .tab-btn:hover { border-color: var(--border); color: var(--text); }
    .tab-btn.active { background: var(--accent); border-color: var(--accent); color: #fff; }

    /* Layout */
    .app { display: flex; flex: 1; overflow: hidden; }

    /* Sidebar */
    .sidebar { width: 300px; background: var(--surface); border-right: 1px solid var(--border); display: flex; flex-direction: column; flex-shrink: 0; }
    .sidebar-section { padding: 16px; border-bottom: 1px solid var(--border); }
    .sidebar-section h3 { font-size: 0.75rem; text-transform: uppercase; letter-spacing: 0.08em; color: var(--muted); margin-bottom: 10px; }
    .stat-card { background: var(--surface2); border-radius: var(--radius); padding: 12px; margin-bottom: 8px; }
    .stat-card .label { font-size: 0.75rem; color: var(--muted); }
    .stat-card .value { font-size: 1.4rem; font-weight: 700; color: var(--accent2); }
    .deadline-item { padding: 8px 10px; border-radius: 6px; margin-bottom: 6px; border-left: 3px solid var(--border); background: var(--surface2); cursor: pointer; }
    .deadline-item:hover { border-left-color: var(--accent); }
    .deadline-item.critical { border-left-color: var(--danger); }
    .deadline-item.urgent { border-left-color: var(--warning); }
    .deadline-item .d-name { font-size: 0.85rem; font-weight: 600; }
    .deadline-item .d-meta { font-size: 0.75rem; color: var(--muted); margin-top: 2px; }
    .deadline-item .d-badge { display: inline-block; font-size: 0.7rem; padding: 1px 6px; border-radius: 9999px; background: var(--surface); margin-top: 3px; }
    .deadline-item.critical .d-badge { background: rgba(248,113,113,0.2); color: var(--danger); }
    .deadline-item.urgent .d-badge { background: rgba(251,191,36,0.2); color: var(--warning); }

    /* Main panel */
    main { flex: 1; overflow-y: auto; padding: 24px; }

    /* Dashboard */
    .dashboard { display: none; }
    .dashboard.active { display: block; }
    .page-title { font-size: 1.4rem; font-weight: 700; margin-bottom: 20px; }
    .grant-grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(320px, 1fr)); gap: 16px; margin-bottom: 28px; }
    .grant-card { background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius); padding: 16px; transition: border-color 0.15s; cursor: pointer; }
    .grant-card:hover { border-color: var(--accent); }
    .grant-card .card-header { display: flex; align-items: flex-start; justify-content: space-between; gap: 8px; margin-bottom: 8px; }
    .grant-card .card-name { font-weight: 700; font-size: 0.95rem; }
    .grant-card .card-funder { font-size: 0.8rem; color: var(--muted); margin-top: 2px; }
    .fit-badge { font-size: 0.75rem; padding: 2px 8px; border-radius: 9999px; font-weight: 700; flex-shrink: 0; }
    .fit-high { background: rgba(52,211,153,0.2); color: var(--success); }
    .fit-med { background: rgba(251,191,36,0.2); color: var(--warning); }
    .fit-low { background: rgba(248,113,113,0.2); color: var(--danger); }
    .fit-none { background: var(--surface2); color: var(--muted); }
    .grant-card .card-amount { font-size: 0.8rem; color: var(--muted); margin-bottom: 8px; }
    .grant-card .card-footer { display: flex; align-items: center; justify-content: space-between; }
    .status-badge { font-size: 0.72rem; padding: 2px 8px; border-radius: 9999px; }
    .status-tracking { background: rgba(108,99,255,0.2); color: var(--accent2); }
    .status-planning { background: rgba(251,191,36,0.15); color: var(--warning); }
    .status-in_progress { background: rgba(52,211,153,0.15); color: var(--success); }
    .status-submitted { background: rgba(96,165,250,0.15); color: #60a5fa; }
    .status-awarded { background: rgba(52,211,153,0.25); color: var(--success); }
    .status-declined { background: rgba(248,113,113,0.15); color: var(--danger); }
    .status-archived { background: var(--surface2); color: var(--muted); }
    .card-deadline { font-size: 0.75rem; color: var(--muted); }
    .card-deadline.soon { color: var(--warning); }

    /* Toolbar */
    .toolbar { display: flex; gap: 10px; margin-bottom: 20px; flex-wrap: wrap; align-items: center; }
    .toolbar input, .toolbar select { background: var(--surface); border: 1px solid var(--border); color: var(--text); padding: 8px 12px; border-radius: 6px; font-size: 0.85rem; outline: none; }
    .toolbar input:focus, .toolbar select:focus { border-color: var(--accent); }
    .btn { padding: 8px 16px; border-radius: 6px; border: none; cursor: pointer; font-size: 0.85rem; font-weight: 600; transition: opacity 0.15s; }
    .btn:hover { opacity: 0.85; }
    .btn-primary { background: var(--accent); color: #fff; }
    .btn-secondary { background: var(--surface2); color: var(--text); border: 1px solid var(--border); }
    .btn-danger { background: rgba(248,113,113,0.2); color: var(--danger); border: 1px solid rgba(248,113,113,0.3); }
    .btn-success { background: rgba(52,211,153,0.2); color: var(--success); border: 1px solid rgba(52,211,153,0.3); }
    .btn-sm { padding: 5px 10px; font-size: 0.78rem; }

    /* Chat panel */
    .chat-panel { display: none; flex-direction: column; height: 100%; }
    .chat-panel.active { display: flex; }
    .chat-messages { flex: 1; overflow-y: auto; padding: 0 0 16px; display: flex; flex-direction: column; gap: 12px; }
    .msg { display: flex; gap: 10px; max-width: 85%; }
    .msg.user { align-self: flex-end; flex-direction: row-reverse; }
    .msg-bubble { background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius); padding: 12px 16px; font-size: 0.88rem; line-height: 1.55; white-space: pre-wrap; }
    .msg.user .msg-bubble { background: var(--accent); border-color: var(--accent); color: #fff; }
    .msg-avatar { width: 32px; height: 32px; border-radius: 50%; background: var(--surface2); display: flex; align-items: center; justify-content: center; font-size: 14px; flex-shrink: 0; }
    .msg.user .msg-avatar { background: var(--accent); }
    .typing-indicator { display: flex; gap: 4px; align-items: center; padding: 12px 16px; background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius); }
    .dot { width: 7px; height: 7px; border-radius: 50%; background: var(--muted); animation: bounce 1.2s infinite; }
    .dot:nth-child(2) { animation-delay: 0.2s; }
    .dot:nth-child(3) { animation-delay: 0.4s; }
    @keyframes bounce { 0%, 80%, 100% { transform: translateY(0); } 40% { transform: translateY(-6px); } }
    .chat-input-area { display: flex; gap: 10px; padding-top: 12px; border-top: 1px solid var(--border); flex-shrink: 0; }
    .chat-input-area textarea { flex: 1; background: var(--surface); border: 1px solid var(--border); color: var(--text); padding: 10px 14px; border-radius: 8px; resize: none; font-size: 0.88rem; font-family: inherit; outline: none; min-height: 52px; max-height: 120px; }
    .chat-input-area textarea:focus { border-color: var(--accent); }
    .send-btn { background: var(--accent); color: #fff; border: none; border-radius: 8px; padding: 0 18px; cursor: pointer; font-size: 1.1rem; }
    .send-btn:disabled { opacity: 0.4; cursor: not-allowed; }
    .chat-suggestion { display: inline-block; background: var(--surface2); border: 1px solid var(--border); border-radius: 9999px; padding: 6px 14px; font-size: 0.8rem; cursor: pointer; margin: 4px; transition: border-color 0.15s; }
    .chat-suggestion:hover { border-color: var(--accent); color: var(--accent2); }

    /* Modal */
    .modal-overlay { position: fixed; inset: 0; background: rgba(0,0,0,0.6); display: flex; align-items: center; justify-content: center; z-index: 100; padding: 20px; }
    .modal { background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius); width: 100%; max-width: 560px; max-height: 90vh; overflow-y: auto; }
    .modal-header { padding: 20px 24px 0; display: flex; align-items: center; justify-content: space-between; }
    .modal-header h2 { font-size: 1.1rem; }
    .modal-close { background: none; border: none; color: var(--muted); font-size: 1.4rem; cursor: pointer; line-height: 1; }
    .modal-body { padding: 20px 24px; }
    .modal-footer { padding: 0 24px 20px; display: flex; gap: 10px; justify-content: flex-end; }
    .form-group { margin-bottom: 14px; }
    .form-group label { display: block; font-size: 0.8rem; color: var(--muted); margin-bottom: 5px; }
    .form-group input, .form-group textarea, .form-group select {
      width: 100%; background: var(--surface2); border: 1px solid var(--border); color: var(--text);
      padding: 9px 12px; border-radius: 6px; font-size: 0.88rem; font-family: inherit; outline: none;
    }
    .form-group input:focus, .form-group textarea:focus, .form-group select:focus { border-color: var(--accent); }
    .form-row { display: grid; grid-template-columns: 1fr 1fr; gap: 12px; }

    /* Grant Detail */
    .grant-detail { display: none; }
    .grant-detail.active { display: block; }
    .detail-header { display: flex; align-items: flex-start; gap: 12px; margin-bottom: 20px; }
    .detail-header h2 { font-size: 1.3rem; font-weight: 700; }
    .detail-meta { color: var(--muted); font-size: 0.85rem; margin-top: 4px; }
    .back-btn { background: none; border: 1px solid var(--border); color: var(--muted); padding: 6px 12px; border-radius: 6px; cursor: pointer; font-size: 0.82rem; margin-bottom: 16px; }
    .back-btn:hover { border-color: var(--accent); color: var(--text); }
    .detail-sections { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; }
    .detail-section { background: var(--surface); border: 1px solid var(--border); border-radius: var(--radius); padding: 16px; }
    .detail-section h3 { font-size: 0.8rem; color: var(--muted); text-transform: uppercase; letter-spacing: 0.06em; margin-bottom: 12px; }
    .detail-row { display: flex; justify-content: space-between; align-items: center; font-size: 0.85rem; padding: 5px 0; border-bottom: 1px solid var(--border); }
    .detail-row:last-child { border-bottom: none; }
    .detail-row .key { color: var(--muted); }
    .notes-list .note-item { background: var(--surface2); border-radius: 6px; padding: 10px 12px; margin-bottom: 8px; font-size: 0.85rem; }
    .note-item .note-meta { font-size: 0.75rem; color: var(--muted); margin-top: 4px; }
    .score-bar { height: 8px; background: var(--surface2); border-radius: 9999px; overflow: hidden; margin: 6px 0; }
    .score-fill { height: 100%; border-radius: 9999px; transition: width 0.5s; }

    /* Org profile page */
    .org-page { display: none; }
    .org-page.active { display: block; }

    /* Scrollbar */
    ::-webkit-scrollbar { width: 5px; }
    ::-webkit-scrollbar-track { background: transparent; }
    ::-webkit-scrollbar-thumb { background: var(--border); border-radius: 9999px; }
    .hidden { display: none !important; }
    .empty-state { text-align: center; color: var(--muted); padding: 40px; }
    .empty-state .icon { font-size: 2.5rem; margin-bottom: 10px; }
  </style>
</head>
<body>

<header>
  <div class="logo">🎭</div>
  <div>
    <h1>GrantGuide</h1>
    <span>Art &amp; Healing Collective</span>
  </div>
  <div class="nav-tabs">
    <button class="tab-btn active" onclick="showTab('dashboard')">Dashboard</button>
    <button class="tab-btn" onclick="showTab('grants')">Grants</button>
    <button class="tab-btn" onclick="showTab('schedule')">Schedule</button>
    <button class="tab-btn" onclick="showTab('chat')">Ask GrantGuide</button>
    <button class="tab-btn" onclick="showTab('org')">Org Profile</button>
  </div>
</header>

<div class="app">
  <!-- Sidebar: stats + upcoming deadlines -->
  <aside class="sidebar">
    <div class="sidebar-section">
      <h3>Overview</h3>
      <div class="stat-card">
        <div class="label">Total Grants Tracked</div>
        <div class="value" id="stat-total">—</div>
      </div>
      <div class="stat-card">
        <div class="label">Active / In Progress</div>
        <div class="value" id="stat-active">—</div>
      </div>
      <div class="stat-card">
        <div class="label">Potential Funding</div>
        <div class="value" id="stat-funding">—</div>
      </div>
    </div>
    <div class="sidebar-section" style="flex:1;overflow-y:auto;">
      <h3>Upcoming Deadlines</h3>
      <div id="sidebar-deadlines"><div style="color:var(--muted);font-size:0.82rem;">Loading...</div></div>
    </div>
  </aside>

  <!-- Main content area -->
  <main id="main-content">

    <!-- DASHBOARD TAB -->
    <div class="dashboard active" id="tab-dashboard">
      <div class="page-title">Dashboard</div>
      <div class="toolbar">
        <input type="text" id="grant-search" placeholder="Search grants..." oninput="filterGrants()" style="width:220px;" />
        <select id="grant-status-filter" onchange="filterGrants()">
          <option value="">All Statuses</option>
          <option value="tracking">Tracking</option>
          <option value="planning">Planning</option>
          <option value="in_progress">In Progress</option>
          <option value="submitted">Submitted</option>
          <option value="awarded">Awarded</option>
          <option value="declined">Declined</option>
          <option value="archived">Archived</option>
        </select>
        <button class="btn btn-primary" onclick="openAddGrantModal()">+ Add Grant</button>
      </div>
      <div class="grant-grid" id="grant-grid">
        <div class="empty-state" style="grid-column:1/-1"><div class="icon">📋</div>Loading grants...</div>
      </div>
    </div>

    <!-- GRANTS TAB (alias of dashboard) -->
    <div class="dashboard" id="tab-grants">
      <div class="page-title">Grant Database</div>
      <div class="toolbar">
        <input type="text" id="grant-search2" placeholder="Search grants..." oninput="filterGrants2()" style="width:220px;" />
        <select id="grant-status-filter2" onchange="filterGrants2()">
          <option value="">All Statuses</option>
          <option value="tracking">Tracking</option>
          <option value="planning">Planning</option>
          <option value="in_progress">In Progress</option>
          <option value="submitted">Submitted</option>
          <option value="awarded">Awarded</option>
          <option value="declined">Declined</option>
          <option value="archived">Archived</option>
        </select>
        <button class="btn btn-primary" onclick="openAddGrantModal()">+ Add Grant</button>
      </div>
      <div class="grant-grid" id="grant-grid2">
        <div class="empty-state" style="grid-column:1/-1"><div class="icon">📋</div>Loading grants...</div>
      </div>
    </div>

    <!-- GRANT DETAIL VIEW -->
    <div class="grant-detail" id="grant-detail">
      <button class="back-btn" onclick="closeDetail()">← Back</button>
      <div id="detail-content"></div>
    </div>

    <!-- SCHEDULE TAB -->
    <div class="dashboard" id="tab-schedule">
      <div class="page-title">Grant Schedule</div>
      <div class="toolbar">
        <button class="btn btn-primary" onclick="openAddDeadlineModal()">+ Add Deadline</button>
        <select id="deadline-filter" onchange="loadSchedule()">
          <option value="60">Next 60 days</option>
          <option value="30">Next 30 days</option>
          <option value="90">Next 90 days</option>
          <option value="365">Next year</option>
          <option value="">All upcoming</option>
        </select>
      </div>
      <div id="schedule-list"></div>
    </div>

    <!-- CHAT TAB -->
    <div class="chat-panel" id="tab-chat">
      <div style="margin-bottom:12px;">
        <div style="font-size:0.82rem;color:var(--muted);margin-bottom:8px;">Quick prompts:</div>
        <div id="suggestions">
          <span class="chat-suggestion" onclick="sendSuggestion(this.textContent)">Find grants for art therapy + cancer support</span>
          <span class="chat-suggestion" onclick="sendSuggestion(this.textContent)">Help me write an LOI for a health foundation</span>
          <span class="chat-suggestion" onclick="sendSuggestion(this.textContent)">What federal grants can we apply for?</span>
          <span class="chat-suggestion" onclick="sendSuggestion(this.textContent)">Score our fit for a mental health grant</span>
          <span class="chat-suggestion" onclick="sendSuggestion(this.textContent)">What should our budget narrative include?</span>
          <span class="chat-suggestion" onclick="sendSuggestion(this.textContent)">What grants are due in the next 30 days?</span>
        </div>
      </div>
      <div class="chat-messages" id="chat-messages">
        <div class="msg">
          <div class="msg-avatar">🎭</div>
          <div class="msg-bubble">Hi! I'm GrantGuide, your dedicated grant procurement assistant for the Art &amp; Healing Collective. I know your organization deeply — your art therapy and theatrical therapy programs for cancer patients, survivors, and caregivers.

I can help you:
• Find grants that fit your mission
• Evaluate fit and score specific opportunities
• Draft LOI language and narrative sections
• Track deadlines and application cycles
• Research specific funders and their priorities

What would you like to work on?</div>
        </div>
      </div>
      <div class="chat-input-area">
        <textarea id="chat-input" placeholder="Ask about grants, LOIs, deadlines, funder research..." rows="2"
          onkeydown="if(event.key==='Enter'&&!event.shiftKey){event.preventDefault();sendMessage();}"></textarea>
        <button class="send-btn" id="send-btn" onclick="sendMessage()">➤</button>
      </div>
    </div>

    <!-- ORG PROFILE TAB -->
    <div class="org-page" id="tab-org">
      <div class="page-title">Organization Profile</div>
      <div style="max-width:700px;">
        <div style="background:var(--surface);border:1px solid var(--border);border-radius:var(--radius);padding:20px;margin-bottom:16px;">
          <div style="font-size:0.8rem;color:var(--muted);margin-bottom:16px;">This profile is used by the AI assistant to evaluate grant fit and personalize all responses.</div>
          <div id="org-profile-form"></div>
          <div style="margin-top:16px;display:flex;gap:10px;">
            <button class="btn btn-primary" onclick="saveOrgProfile()">Save Profile</button>
          </div>
        </div>
      </div>
    </div>

  </main>
</div>

<!-- ADD GRANT MODAL -->
<div class="modal-overlay hidden" id="add-grant-modal">
  <div class="modal">
    <div class="modal-header">
      <h2>Add Grant Opportunity</h2>
      <button class="modal-close" onclick="closeModal('add-grant-modal')">×</button>
    </div>
    <div class="modal-body">
      <div class="form-row">
        <div class="form-group">
          <label>Grant Name *</label>
          <input type="text" id="g-name" placeholder="e.g. Community Health Arts Grant" />
        </div>
        <div class="form-group">
          <label>Funder / Foundation *</label>
          <input type="text" id="g-funder" placeholder="e.g. Robert Wood Johnson Foundation" />
        </div>
      </div>
      <div class="form-group">
        <label>Description</label>
        <textarea id="g-desc" rows="3" placeholder="What does this grant fund? Who is eligible?"></textarea>
      </div>
      <div class="form-row">
        <div class="form-group">
          <label>Min Amount ($)</label>
          <input type="number" id="g-min" placeholder="e.g. 10000" />
        </div>
        <div class="form-group">
          <label>Max Amount ($)</label>
          <input type="number" id="g-max" placeholder="e.g. 50000" />
        </div>
      </div>
      <div class="form-row">
        <div class="form-group">
          <label>Grant Type</label>
          <select id="g-type">
            <option value="foundation">Foundation</option>
            <option value="federal">Federal Government</option>
            <option value="state">State Government</option>
            <option value="corporate">Corporate</option>
            <option value="individual">Individual / Family</option>
          </select>
        </div>
        <div class="form-group">
          <label>Status</label>
          <select id="g-status">
            <option value="tracking">Tracking</option>
            <option value="planning">Planning</option>
            <option value="in_progress">In Progress</option>
          </select>
        </div>
      </div>
      <div class="form-group">
        <label>Grant URL</label>
        <input type="url" id="g-url" placeholder="https://..." />
      </div>
      <div class="form-group">
        <label>Eligibility Notes</label>
        <textarea id="g-elig" rows="2" placeholder="Any specific eligibility requirements noted..."></textarea>
      </div>
      <div class="form-group">
        <label>Focus Areas (comma-separated)</label>
        <input type="text" id="g-focus" placeholder="e.g. arts, cancer support, mental health, caregivers" />
      </div>
    </div>
    <div class="modal-footer">
      <button class="btn btn-secondary" onclick="closeModal('add-grant-modal')">Cancel</button>
      <button class="btn btn-primary" onclick="saveGrant()">Add Grant</button>
    </div>
  </div>
</div>

<!-- ADD DEADLINE MODAL -->
<div class="modal-overlay hidden" id="add-deadline-modal">
  <div class="modal">
    <div class="modal-header">
      <h2>Add Deadline</h2>
      <button class="modal-close" onclick="closeModal('add-deadline-modal')">×</button>
    </div>
    <div class="modal-body">
      <div class="form-group">
        <label>Grant *</label>
        <select id="d-grant-id"></select>
      </div>
      <div class="form-row">
        <div class="form-group">
          <label>Deadline Type *</label>
          <select id="d-type">
            <option value="loi">LOI (Letter of Intent)</option>
            <option value="application">Full Application</option>
            <option value="eligibility_check">Eligibility Check</option>
            <option value="report">Progress Report</option>
            <option value="other">Other</option>
          </select>
        </div>
        <div class="form-group">
          <label>Due Date *</label>
          <input type="date" id="d-date" />
        </div>
      </div>
      <div class="form-group">
        <label>Reminder (days before)</label>
        <input type="number" id="d-remind" value="14" min="1" max="90" />
      </div>
      <div class="form-group">
        <label>Notes</label>
        <textarea id="d-notes" rows="2" placeholder="Any notes about this deadline..."></textarea>
      </div>
    </div>
    <div class="modal-footer">
      <button class="btn btn-secondary" onclick="closeModal('add-deadline-modal')">Cancel</button>
      <button class="btn btn-primary" onclick="saveDeadline()">Add Deadline</button>
    </div>
  </div>
</div>

<script>
let allGrants = [];
let sessionId = localStorage.getItem('grantguide-session') || null;
let currentGrantId = null;

// ─── Tab navigation ───────────────────────────────────────────────────────────
function showTab(tab) {
  document.querySelectorAll('.dashboard, .chat-panel, .grant-detail, .org-page').forEach(el => {
    el.classList.remove('active');
  });
  document.querySelectorAll('.tab-btn').forEach((b, i) => b.classList.remove('active'));
  const tabs = ['dashboard','grants','schedule','chat','org'];
  const idx = tabs.indexOf(tab);
  if (idx >= 0) document.querySelectorAll('.tab-btn')[idx].classList.add('active');

  const el = document.getElementById('tab-' + tab);
  if (el) el.classList.add('active');

  if (tab === 'schedule') loadSchedule();
  if (tab === 'org') loadOrgProfile();
  if (tab === 'grants') { renderGrantGrid('grant-grid2', allGrants); }
}

// ─── Dashboard load ───────────────────────────────────────────────────────────
async function loadDashboard() {
  try {
    const [dash, grants] = await Promise.all([
      fetch('/api/dashboard').then(r => r.json()),
      fetch('/api/grants').then(r => r.json()),
    ]);
    allGrants = grants;

    // Stats
    document.getElementById('stat-total').textContent = dash.summary.total_grants;
    const active = (dash.summary.by_status['in_progress']?.count || 0) + (dash.summary.by_status['planning']?.count || 0);
    document.getElementById('stat-active').textContent = active;
    const funding = dash.summary.total_potential_funding;
    document.getElementById('stat-funding').textContent = funding ? '$' + (funding/1000).toFixed(0) + 'K+' : '—';

    // Sidebar deadlines
    const dl = document.getElementById('sidebar-deadlines');
    if (!dash.upcoming_deadlines.length) {
      dl.innerHTML = '<div style="color:var(--muted);font-size:0.82rem;">No upcoming deadlines.</div>';
    } else {
      dl.innerHTML = dash.upcoming_deadlines.map(d => \`
        <div class="deadline-item \${d.urgency}" onclick="openGrantDetail(\${d.grant_id})">
          <div class="d-name">\${esc(d.grant_name)}</div>
          <div class="d-meta">\${esc(d.funder)} • \${formatDate(d.due_date)}</div>
          <span class="d-badge">\${d.deadline_type.toUpperCase()} • \${d.days_until}d</span>
        </div>
      \`).join('');
    }

    renderGrantGrid('grant-grid', grants);
  } catch(e) {
    console.error(e);
  }
}

function renderGrantGrid(containerId, grants) {
  const el = document.getElementById(containerId);
  if (!grants.length) {
    el.innerHTML = '<div class="empty-state" style="grid-column:1/-1"><div class="icon">🔍</div><div>No grants yet.<br><small style="color:var(--muted)">Click "+ Add Grant" to start tracking.</small></div></div>';
    return;
  }
  el.innerHTML = grants.map(g => {
    const score = g.fit_score;
    const fitClass = score == null ? 'fit-none' : score >= 75 ? 'fit-high' : score >= 50 ? 'fit-med' : 'fit-low';
    const fitLabel = score == null ? 'Unscored' : score + '%';
    const amount = g.amount_max ? ('Up to $' + g.amount_max.toLocaleString()) : (g.amount_min ? 'From $' + g.amount_min.toLocaleString() : 'Amount TBD');
    const deadlineClass = g.next_deadline && daysBetween(g.next_deadline) <= 14 ? 'soon' : '';
    const deadlineText = g.next_deadline ? \`\${g.next_deadline_type?.toUpperCase() || 'DUE'}: \${formatDate(g.next_deadline)}\` : '';
    return \`
      <div class="grant-card" onclick="openGrantDetail(\${g.id})">
        <div class="card-header">
          <div>
            <div class="card-name">\${esc(g.name)}</div>
            <div class="card-funder">\${esc(g.funder)}</div>
          </div>
          <span class="fit-badge \${fitClass}">\${fitLabel}</span>
        </div>
        <div class="card-amount">\${amount}</div>
        <div class="card-footer">
          <span class="status-badge status-\${g.status}">\${g.status.replace('_', ' ')}</span>
          <span class="card-deadline \${deadlineClass}">\${deadlineText}</span>
        </div>
      </div>
    \`;
  }).join('');
}

function filterGrants() {
  const q = document.getElementById('grant-search').value.toLowerCase();
  const s = document.getElementById('grant-status-filter').value;
  const filtered = allGrants.filter(g =>
    (!s || g.status === s) &&
    (!q || g.name.toLowerCase().includes(q) || g.funder.toLowerCase().includes(q))
  );
  renderGrantGrid('grant-grid', filtered);
}

function filterGrants2() {
  const q = document.getElementById('grant-search2').value.toLowerCase();
  const s = document.getElementById('grant-status-filter2').value;
  const filtered = allGrants.filter(g =>
    (!s || g.status === s) &&
    (!q || g.name.toLowerCase().includes(q) || g.funder.toLowerCase().includes(q))
  );
  renderGrantGrid('grant-grid2', filtered);
}

// ─── Grant detail ─────────────────────────────────────────────────────────────
async function openGrantDetail(id) {
  currentGrantId = id;
  document.querySelectorAll('.dashboard, .chat-panel, .org-page').forEach(e => e.classList.remove('active'));
  document.getElementById('grant-detail').classList.add('active');

  const g = await fetch('/api/grants/' + id).then(r => r.json());
  const score = g.fit_score;
  const fitColor = score == null ? 'var(--muted)' : score >= 75 ? 'var(--success)' : score >= 50 ? 'var(--warning)' : 'var(--danger)';
  const scoreWidth = score != null ? score : 0;

  const deadlineRows = (g.deadlines || []).map(d => \`
    <div class="detail-row">
      <span class="key">\${d.deadline_type.toUpperCase()}</span>
      <span>\${formatDate(d.due_date)} \${d.is_complete ? '✓' : ''}</span>
      \${!d.is_complete ? \`<button class="btn btn-sm btn-success" onclick="completeDeadline(\${d.id})">Done</button>\` : ''}
    </div>
  \`).join('') || '<div style="color:var(--muted);font-size:0.82rem;">No deadlines set.</div>';

  const noteRows = (g.notes || []).map(n => \`
    <div class="note-item">
      <div>\${esc(n.content)}</div>
      <div class="note-meta">\${n.note_type} • \${formatDate(n.created_at)}</div>
    </div>
  \`).join('') || '<div style="color:var(--muted);font-size:0.82rem;">No notes yet.</div>';

  document.getElementById('detail-content').innerHTML = \`
    <div class="detail-header">
      <div style="flex:1">
        <h2>\${esc(g.name)}</h2>
        <div class="detail-meta">\${esc(g.funder)} • \${g.grant_type} • \${g.geographic_scope}</div>
        <div style="margin-top:8px;display:flex;gap:8px;flex-wrap:wrap;">
          <span class="status-badge status-\${g.status}">\${g.status.replace('_',' ')}</span>
          \${g.is_recurring ? '<span class="status-badge" style="background:rgba(167,139,250,0.2);color:var(--accent2)">Recurring</span>' : ''}
          \${g.url ? \`<a href="\${esc(g.url)}" target="_blank" style="color:var(--accent2);font-size:0.8rem;">View Grant →</a>\` : ''}
        </div>
      </div>
    </div>

    <div class="detail-sections">
      <div class="detail-section">
        <h3>Grant Info</h3>
        <div class="detail-row"><span class="key">Amount</span><span>\${g.amount_min || g.amount_max ? '$' + (g.amount_min||0).toLocaleString() + ' – $' + (g.amount_max||0).toLocaleString() : 'TBD'}</span></div>
        <div class="detail-row"><span class="key">Type</span><span>\${g.grant_type}</span></div>
        <div class="detail-row"><span class="key">Scope</span><span>\${g.geographic_scope}</span></div>
        \${g.description ? \`<div style="margin-top:10px;font-size:0.83rem;color:var(--muted);">\${esc(g.description)}</div>\` : ''}
        \${g.eligibility_notes ? \`<div style="margin-top:8px;font-size:0.82rem;padding:8px;background:rgba(108,99,255,0.1);border-radius:6px;">\${esc(g.eligibility_notes)}</div>\` : ''}
      </div>

      <div class="detail-section">
        <h3>Fit Score <span style="color:var(--muted);font-weight:400">• AI Analysis</span></h3>
        <div style="font-size:2rem;font-weight:700;color:\${fitColor}">\${score != null ? score + '%' : '—'}</div>
        <div class="score-bar"><div class="score-fill" style="width:\${scoreWidth}%;background:\${fitColor}"></div></div>
        \${g.fit_notes ? \`<div style="font-size:0.82rem;margin-top:8px;color:var(--muted);">\${esc(g.fit_notes)}</div>\` : ''}
        <div style="margin-top:12px;display:flex;gap:8px;">
          <button class="btn btn-sm btn-secondary" onclick="scoreGrant(\${g.id})">Re-score with AI</button>
          <button class="btn btn-sm btn-secondary" onclick="askAboutGrant(\${g.id}, '\${esc(g.name)}')">Ask GrantGuide →</button>
        </div>
      </div>

      <div class="detail-section">
        <h3>Deadlines</h3>
        \${deadlineRows}
        <div style="margin-top:10px;">
          <button class="btn btn-sm btn-primary" onclick="openAddDeadlineModal(\${g.id})">+ Add Deadline</button>
        </div>
      </div>

      <div class="detail-section">
        <h3>Notes</h3>
        <div class="notes-list">\${noteRows}</div>
        <div style="margin-top:10px;display:flex;gap:8px;">
          <input type="text" id="new-note-input" placeholder="Add a note..." style="flex:1;background:var(--surface2);border:1px solid var(--border);color:var(--text);padding:6px 10px;border-radius:6px;font-size:0.83rem;" />
          <button class="btn btn-sm btn-primary" onclick="addNote(\${g.id})">Add</button>
        </div>
      </div>

      <div class="detail-section" style="grid-column:1/-1;">
        <h3>Status</h3>
        <div style="display:flex;gap:8px;flex-wrap:wrap;">
          \${['tracking','planning','in_progress','submitted','awarded','declined','archived'].map(s => \`
            <button class="btn btn-sm \${g.status===s ? 'btn-primary' : 'btn-secondary'}"
              onclick="updateStatus(\${g.id}, '\${s}')">\${s.replace('_',' ')}</button>
          \`).join('')}
        </div>
      </div>
    </div>
  \`;
}

function closeDetail() {
  document.getElementById('grant-detail').classList.remove('active');
  const active = document.querySelector('.tab-btn.active');
  const tab = active ? ['dashboard','grants','schedule','chat','org'][Array.from(document.querySelectorAll('.tab-btn')).indexOf(active)] : 'dashboard';
  document.getElementById('tab-' + (tab || 'dashboard')).classList.add('active');
}

async function scoreGrant(id) {
  const btn = event.target;
  btn.textContent = 'Scoring...';
  btn.disabled = true;
  try {
    await fetch('/api/grants/score/' + id, { method: 'POST' });
    await openGrantDetail(id);
  } catch(e) { alert('Scoring failed. Try again.'); }
  btn.textContent = 'Re-score with AI'; btn.disabled = false;
}

async function updateStatus(id, status) {
  await fetch('/api/grants/' + id, { method: 'PUT', headers: {'Content-Type':'application/json'}, body: JSON.stringify({ status }) });
  allGrants = await fetch('/api/grants').then(r => r.json());
  openGrantDetail(id);
}

async function addNote(grantId) {
  const input = document.getElementById('new-note-input');
  const content = input.value.trim();
  if (!content) return;
  await fetch('/api/grants/' + grantId + '/notes', {
    method: 'POST', headers: {'Content-Type':'application/json'},
    body: JSON.stringify({ content })
  });
  input.value = '';
  openGrantDetail(grantId);
}

async function completeDeadline(id) {
  await fetch('/api/deadlines/' + id + '/complete', { method: 'PUT' });
  openGrantDetail(currentGrantId);
  loadDashboard();
}

// ─── Schedule ─────────────────────────────────────────────────────────────────
async function loadSchedule() {
  const days = document.getElementById('deadline-filter')?.value || '60';
  const url = '/api/deadlines?upcoming=true' + (days ? '&days=' + days : '');
  const deadlines = await fetch(url).then(r => r.json());
  const el = document.getElementById('schedule-list');

  if (!deadlines.length) {
    el.innerHTML = '<div class="empty-state"><div class="icon">📅</div>No upcoming deadlines in this range.</div>';
    return;
  }

  el.innerHTML = \`
    <table style="width:100%;border-collapse:collapse;">
      <thead>
        <tr style="text-align:left;border-bottom:1px solid var(--border);">
          <th style="padding:8px 12px;color:var(--muted);font-size:0.78rem;font-weight:600;">GRANT</th>
          <th style="padding:8px 12px;color:var(--muted);font-size:0.78rem;font-weight:600;">TYPE</th>
          <th style="padding:8px 12px;color:var(--muted);font-size:0.78rem;font-weight:600;">DUE DATE</th>
          <th style="padding:8px 12px;color:var(--muted);font-size:0.78rem;font-weight:600;">DAYS LEFT</th>
          <th style="padding:8px 12px;color:var(--muted);font-size:0.78rem;font-weight:600;">STATUS</th>
          <th style="padding:8px 12px;color:var(--muted);font-size:0.78rem;font-weight:600;"></th>
        </tr>
      </thead>
      <tbody>
        \${deadlines.map(d => {
          const urgColor = d.urgency === 'critical' ? 'var(--danger)' : d.urgency === 'urgent' ? 'var(--warning)' : 'var(--text)';
          return \`<tr style="border-bottom:1px solid var(--border);cursor:pointer;" onclick="openGrantDetail(\${d.grant_id})">
            <td style="padding:10px 12px;">
              <div style="font-weight:600;font-size:0.88rem;">\${esc(d.grant_name)}</div>
              <div style="font-size:0.78rem;color:var(--muted);">\${esc(d.funder)}</div>
            </td>
            <td style="padding:10px 12px;"><span class="status-badge status-\${d.grant_status}">\${(d.deadline_type||'').toUpperCase()}</span></td>
            <td style="padding:10px 12px;font-size:0.88rem;">\${formatDate(d.due_date)}</td>
            <td style="padding:10px 12px;color:\${urgColor};font-weight:700;">\${d.days_until}d</td>
            <td style="padding:10px 12px;"><span class="status-badge status-\${d.grant_status}">\${d.grant_status.replace('_',' ')}</span></td>
            <td style="padding:10px 12px;">
              <button class="btn btn-sm btn-success" onclick="event.stopPropagation();completeDeadlineFromSchedule(\${d.id})">Mark Done</button>
            </td>
          </tr>\`;
        }).join('')}
      </tbody>
    </table>
  \`;
}

async function completeDeadlineFromSchedule(id) {
  await fetch('/api/deadlines/' + id + '/complete', { method: 'PUT' });
  loadSchedule();
  loadDashboard();
}

// ─── Add Grant modal ──────────────────────────────────────────────────────────
function openAddGrantModal() {
  document.getElementById('add-grant-modal').classList.remove('hidden');
}

async function saveGrant() {
  const name = document.getElementById('g-name').value.trim();
  const funder = document.getElementById('g-funder').value.trim();
  if (!name || !funder) { alert('Name and funder are required.'); return; }

  const focus = document.getElementById('g-focus').value.split(',').map(s => s.trim()).filter(Boolean);
  const body = {
    name, funder,
    description: document.getElementById('g-desc').value.trim() || null,
    amount_min: parseInt(document.getElementById('g-min').value) || null,
    amount_max: parseInt(document.getElementById('g-max').value) || null,
    grant_type: document.getElementById('g-type').value,
    status: document.getElementById('g-status').value,
    url: document.getElementById('g-url').value.trim() || null,
    eligibility_notes: document.getElementById('g-elig').value.trim() || null,
    focus_areas: focus,
  };

  const res = await fetch('/api/grants', { method: 'POST', headers: {'Content-Type':'application/json'}, body: JSON.stringify(body) });
  const g = await res.json();
  if (g.error) { alert('Error: ' + g.error); return; }

  closeModal('add-grant-modal');
  document.getElementById('g-name').value = '';
  document.getElementById('g-funder').value = '';
  document.getElementById('g-desc').value = '';
  await loadDashboard();

  // Auto-score the new grant
  fetch('/api/grants/score/' + g.id, { method: 'POST' }).then(() => loadDashboard());
}

// ─── Add Deadline modal ───────────────────────────────────────────────────────
async function openAddDeadlineModal(preselectedGrantId) {
  const sel = document.getElementById('d-grant-id');
  sel.innerHTML = allGrants.map(g =>
    \`<option value="\${g.id}" \${g.id == preselectedGrantId ? 'selected' : ''}>\${esc(g.name)} — \${esc(g.funder)}</option>\`
  ).join('');
  document.getElementById('add-deadline-modal').classList.remove('hidden');
}

async function saveDeadline() {
  const grantId = document.getElementById('d-grant-id').value;
  const type = document.getElementById('d-type').value;
  const date = document.getElementById('d-date').value;
  if (!grantId || !type || !date) { alert('Grant, type, and date are required.'); return; }

  const body = {
    grant_id: parseInt(grantId),
    deadline_type: type,
    due_date: date,
    notes: document.getElementById('d-notes').value.trim() || null,
    reminder_days: parseInt(document.getElementById('d-remind').value) || 14,
  };

  const res = await fetch('/api/deadlines', { method: 'POST', headers: {'Content-Type':'application/json'}, body: JSON.stringify(body) });
  const d = await res.json();
  if (d.error) { alert('Error: ' + d.error); return; }

  closeModal('add-deadline-modal');
  document.getElementById('d-date').value = '';
  document.getElementById('d-notes').value = '';
  loadDashboard();
  if (document.getElementById('tab-schedule').classList.contains('active')) loadSchedule();
  if (currentGrantId) openGrantDetail(currentGrantId);
}

// ─── Org profile ──────────────────────────────────────────────────────────────
let orgProfile = {};
async function loadOrgProfile() {
  orgProfile = await fetch('/api/org').then(r => r.json());
  const f = document.getElementById('org-profile-form');
  f.innerHTML = \`
    <div class="form-row">
      <div class="form-group"><label>Organization Name</label><input id="op-name" value="\${esc(orgProfile.name||'')}" /></div>
      <div class="form-group"><label>EIN</label><input id="op-ein" value="\${esc(orgProfile.ein||'')}" placeholder="XX-XXXXXXX" /></div>
    </div>
    <div class="form-group"><label>Mission Statement</label><textarea id="op-mission" rows="3">\${esc(orgProfile.mission||'')}</textarea></div>
    <div class="form-row">
      <div class="form-group"><label>Geographic Area</label><input id="op-geo" value="\${esc(orgProfile.geographic_area||'')}" /></div>
      <div class="form-group"><label>Year Founded</label><input id="op-year" type="number" value="\${orgProfile.year_founded||''}" /></div>
    </div>
    <div class="form-row">
      <div class="form-group"><label>Annual Budget ($)</label><input id="op-budget" type="number" value="\${orgProfile.annual_budget||''}" /></div>
      <div class="form-group"><label>Staff Count</label><input id="op-staff" type="number" value="\${orgProfile.staff_count||''}" /></div>
    </div>
    <div class="form-group"><label>Population Served</label><textarea id="op-pop" rows="2">\${esc(orgProfile.population_served||'')}</textarea></div>
    <div class="form-group"><label>Contact Name</label><input id="op-contact" value="\${esc(orgProfile.contact_name||'')}" /></div>
    <div class="form-group"><label>Contact Email</label><input id="op-email" type="email" value="\${esc(orgProfile.contact_email||'')}" /></div>
    <div class="form-group"><label>Website</label><input id="op-web" type="url" value="\${esc(orgProfile.website||'')}" placeholder="https://..." /></div>
    <div class="form-group"><label>Key Outcomes (one per line)</label>
      <textarea id="op-outcomes" rows="4">\${(orgProfile.key_outcomes||[]).join('\\n')}</textarea>
    </div>
    <div class="form-group"><label>Programs (one per line)</label>
      <textarea id="op-programs" rows="4">\${(orgProfile.programs||[]).join('\\n')}</textarea>
    </div>
    <div class="form-group"><label>Past Funders (one per line)</label>
      <textarea id="op-funders" rows="3">\${(orgProfile.past_funders||[]).join('\\n')}</textarea>
    </div>
  \`;
}

async function saveOrgProfile() {
  const body = {
    name: document.getElementById('op-name').value.trim(),
    mission: document.getElementById('op-mission').value.trim(),
    geographic_area: document.getElementById('op-geo').value.trim(),
    year_founded: parseInt(document.getElementById('op-year').value) || null,
    annual_budget: parseInt(document.getElementById('op-budget').value) || null,
    staff_count: parseInt(document.getElementById('op-staff').value) || null,
    ein: document.getElementById('op-ein').value.trim(),
    population_served: document.getElementById('op-pop').value.trim(),
    contact_name: document.getElementById('op-contact').value.trim(),
    contact_email: document.getElementById('op-email').value.trim(),
    website: document.getElementById('op-web').value.trim(),
    key_outcomes: document.getElementById('op-outcomes').value.split('\\n').map(s=>s.trim()).filter(Boolean),
    programs: document.getElementById('op-programs').value.split('\\n').map(s=>s.trim()).filter(Boolean),
    past_funders: document.getElementById('op-funders').value.split('\\n').map(s=>s.trim()).filter(Boolean),
  };
  await fetch('/api/org', { method: 'PUT', headers: {'Content-Type':'application/json'}, body: JSON.stringify(body) });
  alert('Organization profile saved!');
}

// ─── Chat ─────────────────────────────────────────────────────────────────────
async function sendMessage() {
  const input = document.getElementById('chat-input');
  const msg = input.value.trim();
  if (!msg) return;
  input.value = '';

  appendMsg('user', msg);
  const typingEl = appendTyping();
  document.getElementById('send-btn').disabled = true;

  try {
    const res = await fetch('/api/chat', {
      method: 'POST',
      headers: {'Content-Type':'application/json'},
      body: JSON.stringify({ message: msg, sessionId }),
    });
    const data = await res.json();
    sessionId = data.sessionId;
    localStorage.setItem('grantguide-session', sessionId);
    typingEl.remove();
    appendMsg('assistant', data.reply);
  } catch(e) {
    typingEl.remove();
    appendMsg('assistant', 'Something went wrong. Please try again.');
  }
  document.getElementById('send-btn').disabled = false;
}

function sendSuggestion(text) {
  document.getElementById('chat-input').value = text;
  showTab('chat');
  sendMessage();
}

function askAboutGrant(id, name) {
  showTab('chat');
  document.getElementById('chat-input').value = 'Tell me about the grant "' + name + '" and how we should approach it.';
  sendMessage();
}

function appendMsg(role, text) {
  const el = document.createElement('div');
  el.className = 'msg ' + role;
  el.innerHTML = \`
    <div class="msg-avatar">\${role === 'user' ? '👤' : '🎭'}</div>
    <div class="msg-bubble">\${esc(text)}</div>
  \`;
  const container = document.getElementById('chat-messages');
  container.appendChild(el);
  container.scrollTop = container.scrollHeight;
  return el;
}

function appendTyping() {
  const el = document.createElement('div');
  el.className = 'msg';
  el.innerHTML = \`
    <div class="msg-avatar">🎭</div>
    <div class="typing-indicator"><div class="dot"></div><div class="dot"></div><div class="dot"></div></div>
  \`;
  const container = document.getElementById('chat-messages');
  container.appendChild(el);
  container.scrollTop = container.scrollHeight;
  return el;
}

// ─── Utilities ────────────────────────────────────────────────────────────────
function closeModal(id) { document.getElementById(id).classList.add('hidden'); }

function esc(str) {
  if (!str) return '';
  return String(str).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
}

function formatDate(str) {
  if (!str) return '';
  const d = new Date(str + 'T00:00:00');
  return d.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
}

function daysBetween(dateStr) {
  const d = new Date(dateStr + 'T00:00:00');
  const now = new Date();
  return Math.ceil((d - now) / (1000*60*60*24));
}

// Close modals on overlay click
document.querySelectorAll('.modal-overlay').forEach(overlay => {
  overlay.addEventListener('click', e => { if (e.target === overlay) overlay.classList.add('hidden'); });
});

// Boot
loadDashboard();
</script>
</body>
</html>`;

export { HTML };
