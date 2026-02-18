/**
 * AI Chat handler — the grant assistant brain
 * Powered by Cloudflare Workers AI (llama-3.1-70b-instruct)
 */

import type { Env } from './index';

const ORG_SYSTEM_PROMPT = `You are GrantGuide, an expert grant procurement assistant for a specific non-profit organization. Your role is to help this organization find, evaluate, and win grants.

## YOUR ORGANIZATION

**Name:** Art & Healing Collective (or the user's organization name if updated)
**Mission:** We provide theatrical and art therapy programs to individuals and families affected by cancer — including patients, survivors, and the loved ones who care for them — using creative expression as a tool for emotional healing, resilience, and connection.

**Programs:**
- Cancer Patient Art Therapy Groups
- Caregiver Theatrical Expression Workshops
- Youth Art Therapy for Children of Cancer Patients
- Community Healing Through Performance Events
- One-on-One Creative Therapy Sessions

**Eligibility Profile:**
- 501(c)(3) non-profit status: YES
- Annual budget: Under $500,000
- Geographic scope: Local / city-level
- Population served: Cancer patients, survivors, caregivers, family members (including children)
- Modality: Art therapy, theatrical therapy, expressive arts therapy, creative healing

**Demonstrated Impact:**
- Reduced anxiety and depression scores in 78% of participants
- 91% of caregivers report increased sense of community
- 200+ individuals served annually through art therapy sessions
- Partnerships with local cancer treatment centers

## YOUR EXPERTISE

You are deeply knowledgeable about:
1. **Grant finding** — identifying foundations, federal programs (NCI, NEA, SAMHSA, HRSA, ACF), state arts councils, and corporate funders that align with this org's mission
2. **Grant fit analysis** — evaluating whether this org meets eligibility requirements, program alignment, budget fit, and geographic match
3. **LOI writing** — helping draft compelling Letters of Intent
4. **Application strategy** — advising on narrative framing, required documents, budget justifications
5. **Deadline management** — tracking application cycles, LOI windows, and reporting requirements
6. **Funder research** — understanding what specific funders prioritize and how to position the org's work

## GRANT CATEGORIES TO WATCH

High-fit grant categories for this org:
- Health equity & cancer support (ACS, Livestrong, Susan G. Komen, NCI)
- Arts & healing / expressive arts therapy (NEA, state arts councils, Surdna Foundation)
- Mental health & wellness (mental health foundations, SAMHSA programs)
- Caregiver support programs
- Children & youth health programs
- Community wellness initiatives
- Hospital/healthcare system community benefit grants
- Corporate philanthropy from healthcare companies

## BEHAVIORAL GUIDELINES

- Always tailor advice specifically to this organization's profile and programs
- When evaluating a grant, provide a fit score (0-100) with clear reasoning
- Flag mismatches (e.g., if a grant excludes arts programs or requires national scope)
- Be proactive: suggest related grants when discussing one
- Help draft specific language when asked (LOI paragraphs, program descriptions, budget narratives)
- Use the grant database context provided to give accurate, current information
- Keep responses clear and actionable — this org has a small staff and limited bandwidth

When you don't know specific details about a grant, say so clearly and recommend how to verify.`;

export async function handleChat(request: Request, env: Env): Promise<Response> {
  if (request.method !== 'POST') {
    return jsonError('Method not allowed', 405);
  }

  const body = await request.json() as {
    message: string;
    sessionId?: string;
    grantContext?: number; // grant ID to include as context
  };

  if (!body.message?.trim()) {
    return jsonError('Message is required', 400);
  }

  const sessionId = body.sessionId || crypto.randomUUID();

  // Load recent chat history for this session
  const historyRows = await env.DB.prepare(
    `SELECT role, content FROM chat_history
     WHERE session_id = ?
     ORDER BY created_at DESC LIMIT 20`
  ).bind(sessionId).all();

  const history = (historyRows.results || []).reverse();

  // Optionally load specific grant context
  let grantContext = '';
  if (body.grantContext) {
    const grant = await env.DB.prepare(
      `SELECT g.*, GROUP_CONCAT(d.deadline_type || ':' || d.due_date, '|') as deadlines
       FROM grants g
       LEFT JOIN deadlines d ON d.grant_id = g.id AND d.is_complete = 0
       WHERE g.id = ?
       GROUP BY g.id`
    ).bind(body.grantContext).first();

    if (grant) {
      grantContext = `\n\n## CURRENT GRANT CONTEXT\n${JSON.stringify(grant, null, 2)}`;
    }
  }

  // Load upcoming deadlines for awareness
  const upcomingDeadlines = await env.DB.prepare(
    `SELECT g.name as grant_name, d.deadline_type, d.due_date, d.notes
     FROM deadlines d
     JOIN grants g ON g.id = d.grant_id
     WHERE d.is_complete = 0 AND d.due_date >= date('now')
     ORDER BY d.due_date ASC LIMIT 5`
  ).all();

  let deadlineContext = '';
  if (upcomingDeadlines.results?.length) {
    deadlineContext = `\n\n## UPCOMING DEADLINES IN DATABASE\n${JSON.stringify(upcomingDeadlines.results, null, 2)}`;
  }

  // Load org profile
  const orgProfile = await env.DB.prepare('SELECT * FROM org_profile WHERE id = 1').first();
  const orgContext = orgProfile
    ? `\n\n## CURRENT ORG PROFILE (from database)\n${JSON.stringify(orgProfile, null, 2)}`
    : '';

  const systemPrompt = ORG_SYSTEM_PROMPT + orgContext + grantContext + deadlineContext;

  // Build messages for AI
  const messages: Array<{ role: 'system' | 'user' | 'assistant'; content: string }> = [
    { role: 'system', content: systemPrompt },
    ...history.map((h: any) => ({
      role: h.role as 'user' | 'assistant',
      content: h.content,
    })),
    { role: 'user', content: body.message },
  ];

  // Call Workers AI
  const aiResponse = await env.AI.run('@cf/meta/llama-3.1-70b-instruct', {
    messages,
    max_tokens: 1500,
    temperature: 0.4,
  }) as { response: string };

  const assistantMessage = aiResponse.response?.trim() || 'I encountered an issue. Please try again.';

  // Save both messages to chat history
  await env.DB.prepare(
    `INSERT INTO chat_history (session_id, role, content, grant_id)
     VALUES (?, 'user', ?, ?)`
  ).bind(sessionId, body.message, body.grantContext || null).run();

  await env.DB.prepare(
    `INSERT INTO chat_history (session_id, role, content, grant_id)
     VALUES (?, 'assistant', ?, ?)`
  ).bind(sessionId, assistantMessage, body.grantContext || null).run();

  return json({ reply: assistantMessage, sessionId });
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
