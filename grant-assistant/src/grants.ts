/**
 * Grants CRUD handler
 * Manage the grant database: add, update, search, score
 */

import type { Env } from './index';

export async function handleGrants(
  request: Request,
  env: Env,
  path: string,
  method: string
): Promise<Response> {
  // POST /api/grants/:id/notes — add a note to a grant
  const noteMatch = path.match(/^\/api\/grants\/(\d+)\/notes$/);
  if (noteMatch && method === 'POST') {
    const gid = parseInt(noteMatch[1]);
    return addGrantNote(request, env, gid);
  }

  // GET /api/grants/:id
  const idMatch = path.match(/^\/api\/grants\/(\d+)$/);
  const grantId = idMatch ? parseInt(idMatch[1]) : null;

  if (grantId) {
    if (method === 'GET') return getGrant(env, grantId);
    if (method === 'PUT') return updateGrant(request, env, grantId);
    if (method === 'DELETE') return deleteGrant(env, grantId);
  }

  // POST /api/grants/score/:id — AI fit scoring
  if (path.match(/^\/api\/grants\/score\/(\d+)$/) && method === 'POST') {
    const sid = parseInt(path.split('/').pop()!);
    return scoreGrant(request, env, sid);
  }

  // GET /api/grants
  if (method === 'GET') return listGrants(request, env);

  // POST /api/grants
  if (method === 'POST') return createGrant(request, env);

  return notFound();
}

async function listGrants(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const status = url.searchParams.get('status');
  const search = url.searchParams.get('q');
  const upcoming = url.searchParams.get('upcoming'); // days ahead for deadline filter

  let query = `
    SELECT g.*,
      (SELECT MIN(d.due_date) FROM deadlines d WHERE d.grant_id = g.id AND d.is_complete = 0 AND d.due_date >= date('now')) as next_deadline,
      (SELECT d.deadline_type FROM deadlines d WHERE d.grant_id = g.id AND d.is_complete = 0 AND d.due_date >= date('now') ORDER BY d.due_date ASC LIMIT 1) as next_deadline_type
    FROM grants g
    WHERE 1=1
  `;
  const params: any[] = [];

  if (status) {
    query += ` AND g.status = ?`;
    params.push(status);
  }

  if (search) {
    query += ` AND (g.name LIKE ? OR g.funder LIKE ? OR g.description LIKE ?)`;
    const like = `%${search}%`;
    params.push(like, like, like);
  }

  if (upcoming) {
    const days = parseInt(upcoming) || 30;
    query += ` AND EXISTS (
      SELECT 1 FROM deadlines d
      WHERE d.grant_id = g.id AND d.is_complete = 0
      AND d.due_date BETWEEN date('now') AND date('now', '+${days} days')
    )`;
  }

  query += ` ORDER BY
    CASE g.status
      WHEN 'in_progress' THEN 1
      WHEN 'planning' THEN 2
      WHEN 'tracking' THEN 3
      WHEN 'submitted' THEN 4
      WHEN 'awarded' THEN 5
      WHEN 'declined' THEN 6
      WHEN 'archived' THEN 7
    END,
    next_deadline ASC NULLS LAST,
    g.fit_score DESC`;

  const result = await env.DB.prepare(query).bind(...params).all();
  return json(result.results || []);
}

async function getGrant(env: Env, id: number): Promise<Response> {
  const grant = await env.DB.prepare('SELECT * FROM grants WHERE id = ?').bind(id).first();
  if (!grant) return notFound();

  const deadlines = await env.DB.prepare(
    'SELECT * FROM deadlines WHERE grant_id = ? ORDER BY due_date ASC'
  ).bind(id).all();

  const notes = await env.DB.prepare(
    'SELECT * FROM grant_notes WHERE grant_id = ? ORDER BY created_at DESC'
  ).bind(id).all();

  return json({ ...grant, deadlines: deadlines.results, notes: notes.results });
}

async function createGrant(request: Request, env: Env): Promise<Response> {
  const body = await request.json() as Record<string, any>;

  const required = ['name', 'funder'];
  for (const field of required) {
    if (!body[field]) return jsonError(`Field '${field}' is required`);
  }

  const result = await env.DB.prepare(`
    INSERT INTO grants (
      name, funder, description, url, amount_min, amount_max,
      focus_areas, eligibility_notes, geographic_scope, grant_type,
      fit_score, fit_notes, status, is_recurring
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  `).bind(
    body.name,
    body.funder,
    body.description || null,
    body.url || null,
    body.amount_min || null,
    body.amount_max || null,
    body.focus_areas ? JSON.stringify(body.focus_areas) : null,
    body.eligibility_notes || null,
    body.geographic_scope || 'local',
    body.grant_type || 'foundation',
    body.fit_score || null,
    body.fit_notes || null,
    body.status || 'tracking',
    body.is_recurring ? 1 : 0
  ).run();

  const newGrant = await env.DB.prepare('SELECT * FROM grants WHERE id = ?')
    .bind(result.meta.last_row_id)
    .first();

  return json(newGrant, 201);
}

async function updateGrant(request: Request, env: Env, id: number): Promise<Response> {
  const existing = await env.DB.prepare('SELECT id FROM grants WHERE id = ?').bind(id).first();
  if (!existing) return notFound();

  const body = await request.json() as Record<string, any>;

  const fields: string[] = [];
  const values: any[] = [];

  const allowed = [
    'name', 'funder', 'description', 'url', 'amount_min', 'amount_max',
    'eligibility_notes', 'geographic_scope', 'grant_type', 'fit_score',
    'fit_notes', 'status', 'is_recurring',
  ];

  for (const field of allowed) {
    if (field in body) {
      fields.push(`${field} = ?`);
      values.push(body[field]);
    }
  }

  if (body.focus_areas !== undefined) {
    fields.push('focus_areas = ?');
    values.push(JSON.stringify(body.focus_areas));
  }

  if (fields.length === 0) return jsonError('No valid fields to update');

  fields.push("updated_at = datetime('now')");
  values.push(id);

  await env.DB.prepare(
    `UPDATE grants SET ${fields.join(', ')} WHERE id = ?`
  ).bind(...values).run();

  return getGrant(env, id);
}

async function deleteGrant(env: Env, id: number): Promise<Response> {
  const existing = await env.DB.prepare('SELECT id FROM grants WHERE id = ?').bind(id).first();
  if (!existing) return notFound();

  await env.DB.prepare('DELETE FROM grants WHERE id = ?').bind(id).run();
  return json({ success: true });
}

async function addGrantNote(request: Request, env: Env, grantId: number): Promise<Response> {
  const grant = await env.DB.prepare('SELECT id FROM grants WHERE id = ?').bind(grantId).first();
  if (!grant) return notFound();

  const body = await request.json() as { content: string; note_type?: string };
  if (!body.content?.trim()) return jsonError('content is required');

  const result = await env.DB.prepare(
    `INSERT INTO grant_notes (grant_id, note_type, content) VALUES (?, ?, ?)`
  ).bind(grantId, body.note_type || 'note', body.content.trim()).run();

  const note = await env.DB.prepare('SELECT * FROM grant_notes WHERE id = ?')
    .bind(result.meta.last_row_id).first();

  return json(note, 201);
}

async function scoreGrant(request: Request, env: Env, id: number): Promise<Response> {
  const grant = await env.DB.prepare('SELECT * FROM grants WHERE id = ?').bind(id).first() as any;
  if (!grant) return notFound();

  const orgProfile = await env.DB.prepare('SELECT * FROM org_profile WHERE id = 1').first() as any;

  const prompt = `You are a grant fit evaluator. Analyze whether this grant is a good fit for this organization and provide a fit score.

## Organization Profile
${JSON.stringify(orgProfile, null, 2)}

## Grant Being Evaluated
Name: ${grant.name}
Funder: ${grant.funder}
Description: ${grant.description || 'Not provided'}
Amount: ${grant.amount_min ? `$${grant.amount_min.toLocaleString()}` : 'Unknown'} - ${grant.amount_max ? `$${grant.amount_max.toLocaleString()}` : 'Unknown'}
Focus Areas: ${grant.focus_areas || 'Not specified'}
Eligibility Notes: ${grant.eligibility_notes || 'None'}
Geographic Scope: ${grant.geographic_scope}
Grant Type: ${grant.grant_type}

## Your Task
Evaluate this grant fit and respond with ONLY valid JSON in this exact format:
{
  "score": <integer 0-100>,
  "summary": "<2-3 sentence summary of fit>",
  "strengths": ["<strength 1>", "<strength 2>"],
  "concerns": ["<concern 1>", "<concern 2>"],
  "recommendation": "apply" | "skip" | "research_more"
}`;

  const aiResponse = await env.AI.run('@cf/meta/llama-3.1-70b-instruct', {
    messages: [
      { role: 'system', content: 'You are a grant fit evaluator. Always respond with valid JSON only. No markdown, no extra text.' },
      { role: 'user', content: prompt },
    ],
    max_tokens: 600,
    temperature: 0.2,
  }) as { response: string };

  let scoreData: any;
  try {
    // Strip any markdown code blocks if present
    const clean = aiResponse.response.replace(/```json?\n?/g, '').replace(/```/g, '').trim();
    scoreData = JSON.parse(clean);
  } catch {
    return jsonError('AI returned invalid scoring data. Try again.');
  }

  // Save score back to the grant
  await env.DB.prepare(
    `UPDATE grants SET fit_score = ?, fit_notes = ?, updated_at = datetime('now') WHERE id = ?`
  ).bind(scoreData.score, scoreData.summary, id).run();

  return json({ grantId: id, ...scoreData });
}

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

function jsonError(message: string, status = 400) {
  return json({ error: message }, status);
}

function notFound() {
  return json({ error: 'Not found' }, 404);
}
