import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.0";

const url = Deno.env.get("SUPABASE_URL") ?? "";
const anon = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY") ?? "";
const key = Deno.env.get("OPENROUTER_API_KEY") ?? "";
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
  if (!url || !anon || !key) return json({ ok: false, error: "AI model service is not configured" }, 503);

  const auth = req.headers.get("Authorization") ?? "";
  if (!auth.startsWith("Bearer ")) return json({ ok: false, error: "Authentication required" }, 401);
  const client = createClient(url, anon, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: { user }, error } = await client.auth.getUser(auth.slice(7));
  if (error || !user) return json({ ok: false, error: "Invalid session" }, 401);

  const response = await fetch("https://openrouter.ai/api/v1/models", {
    headers: { Authorization: `Bearer ${key}`, Accept: "application/json" },
  });
  if (!response.ok) return json({ ok: false, error: "Could not retrieve model catalog" }, 502);
  const payload = await response.json();
  const models = (Array.isArray(payload.data) ? payload.data : []).slice(0, 500).map((m: any) => ({
    id: String(m.id),
    name: String(m.name || m.id),
    provider: String(m.id).split("/")[0] || null,
    context_length: m.context_length ?? null,
    prompt_price: m.pricing?.prompt ?? null,
    completion_price: m.pricing?.completion ?? null,
  }));
  return json({ ok: true, models });
});
