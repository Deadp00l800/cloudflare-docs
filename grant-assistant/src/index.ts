/**
 * Grant Assistant - Cloudflare Worker
 * AI-powered grant procurement assistant for art & theatrical therapy non-profit
 */

import { handleChat } from './chat';
import { handleGrants } from './grants';
import { handleDeadlines } from './deadlines';
import { handleOrgProfile } from './org';
import { handleDashboard } from './dashboard';
import { serveUI } from './ui';

export interface Env {
  DB: D1Database;
  AI: Ai;
  GRANT_ASSISTANT_KV: KVNamespace;
}

export default {
  async fetch(request: Request, env: Env, ctx: ExecutionContext): Promise<Response> {
    const url = new URL(request.url);
    const path = url.pathname;
    const method = request.method;

    // CORS headers for local dev
    const corsHeaders = {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type',
    };

    if (method === 'OPTIONS') {
      return new Response(null, { headers: corsHeaders });
    }

    const addCors = (res: Response) => {
      const newHeaders = new Headers(res.headers);
      Object.entries(corsHeaders).forEach(([k, v]) => newHeaders.set(k, v));
      return new Response(res.body, { status: res.status, headers: newHeaders });
    };

    try {
      let response: Response;

      // API routes
      if (path.startsWith('/api/chat')) {
        response = await handleChat(request, env);
      } else if (path.startsWith('/api/grants')) {
        response = await handleGrants(request, env, path, method);
      } else if (path.startsWith('/api/deadlines')) {
        response = await handleDeadlines(request, env, path, method);
      } else if (path.startsWith('/api/org')) {
        response = await handleOrgProfile(request, env, method);
      } else if (path.startsWith('/api/dashboard')) {
        response = await handleDashboard(env);
      } else {
        // Serve the web UI
        response = serveUI(path);
      }

      return addCors(response);
    } catch (err: any) {
      console.error('Worker error:', err);
      return addCors(
        new Response(JSON.stringify({ error: err.message || 'Internal server error' }), {
          status: 500,
          headers: { 'Content-Type': 'application/json' },
        })
      );
    }
  },
};
