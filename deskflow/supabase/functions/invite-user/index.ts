// Supabase Edge Function: invite-user
//
// Creates a tenant-scoped invitation after verifying the caller's JWT and role.
// Invitation email delivery is performed server-side through Resend.
// Resend credentials and the app URL are stored only as Supabase secrets.
//
// Deploy: supabase functions deploy invite-user
// Required secrets are provided by Supabase: SUPABASE_URL,
// SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY, RESEND_API_KEY,
// RESEND_FROM_EMAIL, DESKFLOW_APP_URL.

import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.0";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const RESEND_API_KEY = Deno.env.get("RESEND_API_KEY");
const RESEND_FROM_EMAIL = Deno.env.get("RESEND_FROM_EMAIL");
const DESKFLOW_APP_URL = Deno.env.get("DESKFLOW_APP_URL");

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader?.startsWith("Bearer ")) {
      return json({ error: "Authentication required" }, 401);
    }
    const accessToken = authHeader.slice("Bearer ".length);

    const callerClient = createClient(SUPABASE_URL, ANON_KEY, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const {
      data: { user: caller },
      error: callerError,
    } = await callerClient.auth.getUser(accessToken);

    if (callerError || !caller || !caller.email) {
      return json({ error: "Not authenticated" }, 401);
    }

    const adminClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: callerProfile, error: profileError } = await adminClient
      .from("profiles")
      .select("organization_id, role, full_name")
      .eq("id", caller.id)
      .single();

    if (profileError || !callerProfile) {
      return json({ error: "Caller has no organization profile" }, 403);
    }
    if (callerProfile.role !== "admin" && callerProfile.role !== "manager") {
      return json({ error: "Only admins and managers can invite team members" }, 403);
    }

    let payload: unknown;
    try {
      payload = await req.json();
    } catch {
      return json({ error: "A valid JSON body is required" }, 400);
    }
    if (!payload || typeof payload !== "object") {
      return json({ error: "Invalid request body" }, 400);
    }

    const body = payload as Record<string, unknown>;
    const email = typeof body.email === "string" ? body.email.trim().toLowerCase() : "";
    const fullName = typeof body.full_name === "string" ? body.full_name.trim() : "";
    const role = body.role;

    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) {
      return json({ error: "A valid email address is required" }, 400);
    }
    if (!fullName || fullName.length > 120) {
      return json({ error: "Full name is required (maximum 120 characters)" }, 400);
    }
    if (role !== "manager" && role !== "employee") {
      return json({ error: "Role must be manager or employee" }, 400);
    }
    if (email === caller.email.toLowerCase()) {
      return json({ error: "You cannot invite your own account" }, 400);
    }

    const now = new Date().toISOString();
    const { data: activeInvites, error: lookupError } = await adminClient
      .from("invites")
      .select("id, organization_id")
      .eq("email", email)
      .gt("expires_at", now)
      .limit(10);

    if (lookupError) {
      return json({ error: "Could not validate existing invitations" }, 500);
    }
    const conflictingInvite = (activeInvites ?? []).find(
      (invite) => invite.organization_id !== callerProfile.organization_id,
    );
    if (conflictingInvite) {
      return json(
        { error: "This email already has an active invitation for another organization" },
        409,
      );
    }

    if (!RESEND_API_KEY || !RESEND_FROM_EMAIL || !DESKFLOW_APP_URL) {
      console.error("Missing RESEND_API_KEY, RESEND_FROM_EMAIL, or DESKFLOW_APP_URL secret");
      return json({ error: "Invitation email service is not configured" }, 503);
    }

    // Replace a previous pending invite for this same organization/email.
    const { error: removeError } = await adminClient
      .from("invites")
      .delete()
      .eq("organization_id", callerProfile.organization_id)
      .eq("email", email);

    if (removeError) {
      return json({ error: "Could not refresh the previous invitation" }, 500);
    }

    const { data: invite, error: insertError } = await adminClient
      .from("invites")
      .insert({
        organization_id: callerProfile.organization_id,
        email,
        full_name: fullName,
        role,
        invited_by: caller.id,
        expires_at: new Date(Date.now() + 14 * 24 * 60 * 60 * 1000).toISOString(),
      })
      .select("id")
      .single();

    if (insertError || !invite) {
      return json({ error: insertError?.message ?? "Could not create invitation" }, 500);
    }

    const roleLabel = role === "manager" ? "مدير" : "موظف";
    const inviterName = callerProfile.full_name || caller.email;
    const appUrl = DESKFLOW_APP_URL.replace(/\/$/, "");
    const safe = (value: string) => value.replace(/[&<>"']/g, (char) => ({
      "&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;", "'": "&#39;",
    })[char]!);
    const emailHtml = `
      <div dir="rtl" style="font-family:Arial,sans-serif;line-height:1.9;color:#202124">
        <h2>دعوة للانضمام إلى DeskFlow</h2>
        <p>مرحباً ${safe(fullName)}،</p>
        <p>قام ${safe(inviterName)} بدعوتك للانضمام إلى فريق العمل بصفة <strong>${roleLabel}</strong>.</p>
        <p>افتح تطبيق DeskFlow وسجّل الدخول باستخدام هذا البريد الإلكتروني لقبول الدعوة.</p>
        <p><a href="${safe(appUrl)}">فتح DeskFlow</a></p>
        <p>تنتهي صلاحية الدعوة خلال 14 يوماً.</p>
      </div>`;

    const emailResponse = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${RESEND_API_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        from: RESEND_FROM_EMAIL,
        to: [email],
        subject: "دعوتك للانضمام إلى DeskFlow",
        html: emailHtml,
        text: `مرحباً ${fullName}،\nقام ${inviterName} بدعوتك للانضمام إلى DeskFlow بصفة ${roleLabel}.\nافتح التطبيق: ${appUrl}\nتنتهي صلاحية الدعوة خلال 14 يوماً.`,
      }),
    });

    if (!emailResponse.ok) {
      const providerError = await emailResponse.text();
      console.error("Resend email delivery failed", emailResponse.status, providerError);
      const { error: cleanupError } = await adminClient
        .from("invites")
        .delete()
        .eq("id", invite.id);
      if (cleanupError) console.error("Failed to remove invite after email failure", cleanupError);
      return json({ error: "Could not send invitation email. Check the Resend configuration." }, 502);
    }

    return json({ success: true, invite_id: invite.id, email_sent: true }, 200);
  } catch (error) {
    console.error("invite-user failed", error);
    return json({ error: "Unexpected invitation service error" }, 500);
  }
});

function json(body: unknown, status: number) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}
