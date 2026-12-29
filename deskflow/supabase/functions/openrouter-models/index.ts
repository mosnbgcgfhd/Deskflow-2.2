import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.0";

const URL = Deno.env.get("SUPABASE_URL") ?? "";
const ANON = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? "";
const KEY = Deno.env.get("OPENROUTER_API_KEY") ?? "";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Content-Type": "application/json",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: cors });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ ok: false, error: "Method not allowed" }, 405);
  if (!URL || !ANON || !KEY) return json({ ok: false, error: "AI model catalog is not configured" }, 503);

  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) return json({ ok: false, error: "Authentication required" }, 401);
  const client = createClient(URL, ANON, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: { user }, error } = await client.auth.getUser(authorization.slice(7));
  if (error || !user) return json({ ok: false, error: "Invalid session" }, 401);

  const response = await fetch("https://openrouter.ai/api/v1/models?limit=500", {
    headers: { Accept: "application/json" },
  });
  if (!response.ok) return json({ ok: false, error: "OpenRouter model catalog unavailable" }, 502);
  const payload = await response.json();
  const models = (Array.isArray(payload.data) ? payload.data : []).map((m: any) => ({
    id: String(m.id),
    name: String(m.name || m.id),
    context_length: m.context_length ?? null,
    prompt_price: m.pricing?.prompt ?? null,
    completion_price: m.pricing?.completion ?? null,
  }));
  return json({ ok: true, models });
});
