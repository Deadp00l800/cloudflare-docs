/**
 * Dashboard summary endpoint — aggregated stats for the grant tracking UI
 */

import type { Env } from './index';

export async function handleDashboard(env: Env): Promise<Response> {
  const [
    grantStats,
    upcomingDeadlines,
    recentGrants,
    totalTracked,
  ] = await Promise.all([
    // Grant counts by status
    env.DB.prepare(`
      SELECT status, COUNT(*) as count,
             SUM(amount_max) as total_potential
      FROM grants
      GROUP BY status
    `).all(),

    // Upcoming deadlines (next 60 days)
    env.DB.prepare(`
      SELECT d.id, d.deadline_type, d.due_date, d.notes,
             g.id as grant_id, g.name as grant_name, g.funder,
             g.status as grant_status, g.fit_score,
             CAST(julianday(d.due_date) - julianday('now') AS INTEGER) as days_until
      FROM deadlines d
      JOIN grants g ON g.id = d.grant_id
      WHERE d.is_complete = 0
        AND d.due_date >= date('now')
        AND d.due_date <= date('now', '+60 days')
      ORDER BY d.due_date ASC
      LIMIT 10
    `).all(),

    // Recently added/updated grants
    env.DB.prepare(`
      SELECT id, name, funder, status, fit_score, amount_max, updated_at
      FROM grants
      ORDER BY updated_at DESC
      LIMIT 5
    `).all(),

    // Total grants tracked
    env.DB.prepare('SELECT COUNT(*) as total FROM grants').first(),
  ]);

  // Build status summary map
  const byStatus: Record<string, { count: number; total_potential: number }> = {};
  for (const row of (grantStats.results || []) as any[]) {
    byStatus[row.status] = {
      count: row.count,
      total_potential: row.total_potential || 0,
    };
  }

  // Annotate deadlines with urgency
  const annotatedDeadlines = ((upcomingDeadlines.results || []) as any[]).map((d) => ({
    ...d,
    urgency: d.days_until <= 7 ? 'critical' : d.days_until <= 14 ? 'urgent' : 'upcoming',
  }));

  // Calculate total potential funding
  const totalPotential = Object.values(byStatus).reduce(
    (sum, s) => sum + (s.total_potential || 0),
    0
  );

  return new Response(
    JSON.stringify({
      summary: {
        total_grants: (totalTracked as any)?.total || 0,
        by_status: byStatus,
        total_potential_funding: totalPotential,
      },
      upcoming_deadlines: annotatedDeadlines,
      recent_grants: recentGrants.results || [],
    }),
    { headers: { 'Content-Type': 'application/json' } }
  );
}
