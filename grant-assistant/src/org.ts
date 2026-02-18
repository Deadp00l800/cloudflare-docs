/**
 * Org Profile handler — read and update organization details
 * The org profile feeds directly into AI context for every conversation
 */

import type { Env } from './index';

export async function handleOrgProfile(
  request: Request,
  env: Env,
  method: string
): Promise<Response> {
  if (method === 'GET') return getProfile(env);
  if (method === 'PUT') return updateProfile(request, env);
  return json({ error: 'Method not allowed' }, 405);
}

async function getProfile(env: Env): Promise<Response> {
  const profile = await env.DB.prepare('SELECT * FROM org_profile WHERE id = 1').first() as any;
  if (!profile) return json({ error: 'Profile not found' }, 404);

  // Parse JSON fields for cleaner response
  return json({
    ...profile,
    programs: safeJsonParse(profile.programs, []),
    key_outcomes: safeJsonParse(profile.key_outcomes, []),
    past_funders: safeJsonParse(profile.past_funders, []),
  });
}

async function updateProfile(request: Request, env: Env): Promise<Response> {
  const body = await request.json() as Record<string, any>;

  const allowed = [
    'name', 'mission', 'population_served', 'geographic_area',
    'annual_budget', 'ein', 'year_founded', 'staff_count',
    'website', 'contact_name', 'contact_email', 'board_size',
  ];

  const fields: string[] = [];
  const values: any[] = [];

  for (const field of allowed) {
    if (field in body) {
      fields.push(`${field} = ?`);
      values.push(body[field]);
    }
  }

  // JSON array fields
  for (const field of ['programs', 'key_outcomes', 'past_funders']) {
    if (field in body) {
      fields.push(`${field} = ?`);
      values.push(JSON.stringify(body[field]));
    }
  }

  if (fields.length === 0) return json({ error: 'No valid fields to update' }, 400);

  fields.push("updated_at = datetime('now')");

  await env.DB.prepare(
    `UPDATE org_profile SET ${fields.join(', ')} WHERE id = 1`
  ).bind(...values).run();

  return getProfile(env);
}

function safeJsonParse(val: any, fallback: any) {
  if (!val) return fallback;
  try { return JSON.parse(val); } catch { return fallback; }
}

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}
