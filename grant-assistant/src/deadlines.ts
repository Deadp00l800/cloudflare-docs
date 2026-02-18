/**
 * Deadlines handler — LOI, application, and reporting schedule management
 */

import type { Env } from './index';

export async function handleDeadlines(
  request: Request,
  env: Env,
  path: string,
  method: string
): Promise<Response> {
  const idMatch = path.match(/^\/api\/deadlines\/(\d+)$/);
  const deadlineId = idMatch ? parseInt(idMatch[1]) : null;

  // PUT /api/deadlines/:id/complete
  if (path.match(/^\/api\/deadlines\/\d+\/complete$/) && method === 'PUT') {
    const did = parseInt(path.split('/')[3]);
    return markComplete(env, did);
  }

  if (deadlineId) {
    if (method === 'GET') return getDeadline(env, deadlineId);
    if (method === 'PUT') return updateDeadline(request, env, deadlineId);
    if (method === 'DELETE') return deleteDeadline(env, deadlineId);
  }

  if (method === 'GET') return listDeadlines(request, env);
  if (method === 'POST') return createDeadline(request, env);

  return json({ error: 'Not found' }, 404);
}

async function listDeadlines(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const grantId = url.searchParams.get('grant_id');
  const upcoming = url.searchParams.get('upcoming'); // 'true' for only future
  const days = url.searchParams.get('days'); // filter to next N days

  let query = `
    SELECT d.*, g.name as grant_name, g.funder, g.status as grant_status, g.fit_score
    FROM deadlines d
    JOIN grants g ON g.id = d.grant_id
    WHERE 1=1
  `;
  const params: any[] = [];

  if (grantId) {
    query += ' AND d.grant_id = ?';
    params.push(parseInt(grantId));
  }

  if (upcoming === 'true') {
    query += ' AND d.is_complete = 0 AND d.due_date >= date(\'now\')';
  }

  if (days) {
    const n = parseInt(days) || 30;
    query += ` AND d.due_date <= date('now', '+${n} days')`;
  }

  query += ' ORDER BY d.due_date ASC';

  const result = await env.DB.prepare(query).bind(...params).all();

  // Annotate with urgency
  const today = new Date();
  const annotated = (result.results || []).map((d: any) => {
    const due = new Date(d.due_date);
    const daysUntil = Math.ceil((due.getTime() - today.getTime()) / (1000 * 60 * 60 * 24));
    return {
      ...d,
      days_until: daysUntil,
      urgency: daysUntil < 0 ? 'overdue' : daysUntil <= 7 ? 'critical' : daysUntil <= 14 ? 'urgent' : daysUntil <= 30 ? 'upcoming' : 'future',
    };
  });

  return json(annotated);
}

async function getDeadline(env: Env, id: number): Promise<Response> {
  const result = await env.DB.prepare(
    `SELECT d.*, g.name as grant_name, g.funder
     FROM deadlines d JOIN grants g ON g.id = d.grant_id
     WHERE d.id = ?`
  ).bind(id).first();

  if (!result) return json({ error: 'Not found' }, 404);
  return json(result);
}

async function createDeadline(request: Request, env: Env): Promise<Response> {
  const body = await request.json() as Record<string, any>;

  if (!body.grant_id) return json({ error: 'grant_id is required' }, 400);
  if (!body.deadline_type) return json({ error: 'deadline_type is required' }, 400);
  if (!body.due_date) return json({ error: 'due_date is required' }, 400);

  // Validate grant exists
  const grant = await env.DB.prepare('SELECT id FROM grants WHERE id = ?')
    .bind(body.grant_id).first();
  if (!grant) return json({ error: 'Grant not found' }, 404);

  const result = await env.DB.prepare(`
    INSERT INTO deadlines (grant_id, deadline_type, due_date, notes, reminder_days)
    VALUES (?, ?, ?, ?, ?)
  `).bind(
    body.grant_id,
    body.deadline_type,
    body.due_date,
    body.notes || null,
    body.reminder_days || 14
  ).run();

  const newDeadline = await env.DB.prepare('SELECT * FROM deadlines WHERE id = ?')
    .bind(result.meta.last_row_id).first();

  return json(newDeadline, 201);
}

async function updateDeadline(request: Request, env: Env, id: number): Promise<Response> {
  const existing = await env.DB.prepare('SELECT id FROM deadlines WHERE id = ?').bind(id).first();
  if (!existing) return json({ error: 'Not found' }, 404);

  const body = await request.json() as Record<string, any>;
  const fields: string[] = [];
  const values: any[] = [];

  for (const field of ['deadline_type', 'due_date', 'notes', 'reminder_days']) {
    if (field in body) {
      fields.push(`${field} = ?`);
      values.push(body[field]);
    }
  }

  if (fields.length === 0) return json({ error: 'No valid fields' }, 400);

  values.push(id);
  await env.DB.prepare(`UPDATE deadlines SET ${fields.join(', ')} WHERE id = ?`)
    .bind(...values).run();

  return getDeadline(env, id);
}

async function deleteDeadline(env: Env, id: number): Promise<Response> {
  const existing = await env.DB.prepare('SELECT id FROM deadlines WHERE id = ?').bind(id).first();
  if (!existing) return json({ error: 'Not found' }, 404);

  await env.DB.prepare('DELETE FROM deadlines WHERE id = ?').bind(id).run();
  return json({ success: true });
}

async function markComplete(env: Env, id: number): Promise<Response> {
  const existing = await env.DB.prepare('SELECT id FROM deadlines WHERE id = ?').bind(id).first();
  if (!existing) return json({ error: 'Not found' }, 404);

  await env.DB.prepare(
    `UPDATE deadlines SET is_complete = 1, completed_at = datetime('now') WHERE id = ?`
  ).bind(id).run();

  return json({ success: true, id });
}

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}
