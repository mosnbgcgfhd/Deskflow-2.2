// DeskFlow invitation delivery via Brevo with database-backed RBAC.
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.0";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const BREVO_API_KEY = Deno.env.get("BREVO_API_KEY");
const BREVO_FROM_EMAIL = Deno.env.get("BREVO_FROM_EMAIL");
const DESKFLOW_APP_URL = Deno.env.get("DESKFLOW_APP_URL");

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...corsHeaders, "Content-Type": "application/json" },
});
const escapeHtml = (value: string) => value.replace(/[&<>"']/g, (c) => ({
  "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
}[c]!));

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader?.startsWith("Bearer ")) return json({ error: "Authentication required" }, 401);

    const callerClient = createClient(SUPABASE_URL, ANON_KEY, {
      auth: { persistSession: false, autoRefreshToken: false },
      global: { headers: { Authorization: authHeader } },
    });
    const { data: { user: caller }, error: authError } =
      await callerClient.auth.getUser(authHeader.slice(7));
    if (authError || !caller?.email) return json({ error: "Not authenticated" }, 401);

    const admin = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const { data: profile, error: profileError } = await admin.from("profiles")
      .select("organization_id, role, role_id, full_name")
      .eq("id", caller.id).single();
    if (profileError || !profile?.role_id) return json({ error: "Caller has no active organization role" }, 403);

    const { data: callerPermission, error: permissionError } = await admin.from("role_permissions")
      .select("permission_key")
      .eq("role_id", profile.role_id)
      .eq("permission_key", "team.invite")
      .maybeSingle();
    if (permissionError) return json({ error: "Could not verify invitation permission" }, 500);
    if (!callerPermission) return json({ error: "You do not have permission to invite team members" }, 403);

    let body: Record<string, unknown>;
    try { body = await req.json(); } catch { return json({ error: "A valid JSON body is required" }, 400); }

    const email = typeof body.email === "string" ? body.email.trim().toLowerCase() : "";
    const fullName = typeof body.full_name === "string" ? body.full_name.trim() : "";
    const requestedRoleId = typeof body.role_id === "string" ? body.role_id.trim() : "";
    const legacyRole = body.role === "manager" ? "manager" : "employee";

    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) {
      return json({ error: "A valid email address is required" }, 400);
    }
    if (!fullName || fullName.length > 120) return json({ error: "Full name is required (maximum 120 characters)" }, 400);
    if (email === caller.email.toLowerCase()) return json({ error: "You cannot invite your own account" }, 400);
    if (!BREVO_API_KEY || !BREVO_FROM_EMAIL) return json({ error: "Brevo invitation email service is not configured" }, 503);

    // Backward compatible with the current Flutter client: old role values map
    // to the matching built-in role until the custom-role picker is shipped.
    let targetRoleQuery = admin.from("organization_roles")
      .select("id, name, slug, is_active")
      .eq("organization_id", profile.organization_id);
    targetRoleQuery = requestedRoleId
      ? targetRoleQuery.eq("id", requestedRoleId)
      : targetRoleQuery.eq("slug", legacyRole === "manager" ? "workspace_manager" : "employee");

    const { data: targetRole, error: targetRoleError } = await targetRoleQuery.maybeSingle();
    if (targetRoleError) return json({ error: "Could not validate the selected role" }, 500);
    if (!targetRole || !targetRole.is_active) return json({ error: "The selected role is not available in this workspace" }, 400);
    const { data: canAssign, error: assignError } = await callerClient.rpc(
      "can_assign_organization_role", { p_role_id: targetRole.id },
    );
    if (assignError) return json({ error: "Could not verify permission to assign the selected role" }, 503);
    if (canAssign !== true) return json({ error: "You are not allowed to assign this role" }, 403);

    const storedLegacyRole = targetRole.slug === "owner_admin"
      ? "admin"
      : targetRole.slug === "workspace_manager" ? "manager" : "employee";

    const now = new Date().toISOString();
    const { data: existing, error: lookupError } = await admin.from("invites")
      .select("id, organization_id").eq("email", email).gt("expires_at", now).limit(10);
    if (lookupError) return json({ error: "Could not validate existing invitations" }, 500);
    if ((existing ?? []).some((invite) => invite.organization_id !== profile.organization_id)) {
      return json({ error: "This email already has an active invitation for another organization" }, 409);
    }

    const { error: removeError } = await admin.from("invites").delete()
      .eq("organization_id", profile.organization_id).eq("email", email);
    if (removeError) return json({ error: "Could not refresh the previous invitation" }, 500);

    const { data: invite, error: insertError } = await admin.from("invites").insert({
      organization_id: profile.organization_id,
      email,
      full_name: fullName,
      role: storedLegacyRole,
      role_id: targetRole.id,
      invited_by: caller.id,
      expires_at: new Date(Date.now() + 14 * 24 * 60 * 60 * 1000).toISOString(),
    }).select("id").single();
    if (insertError || !invite) return json({ error: "Could not create invitation" }, 500);

    const inviterName = profile.full_name || caller.email;
    const roleLabel = targetRole.name;
    const appLink = DESKFLOW_APP_URL?.trim()
      ? `<p style="margin:28px 0"><a href="${escapeHtml(DESKFLOW_APP_URL.replace(/\/$/, ""))}" style="background:#4353d8;color:#fff;text-decoration:none;padding:13px 24px;border-radius:10px;display:inline-block">فتح DeskFlow</a></p>`
      : "";
    const htmlContent = `<!doctype html><html lang="ar" dir="rtl"><body style="margin:0;background:#f5f7fb;font-family:Arial,sans-serif;color:#182230;padding:32px 12px"><div style="max-width:560px;margin:auto;background:#fff;border:1px solid #e4e8f0;border-radius:18px;padding:32px"><div style="font-size:25px;font-weight:800;color:#4353d8">DeskFlow</div><h2 style="margin:24px 0 12px">دعوة للانضمام إلى مساحة العمل</h2><p>مرحباً ${escapeHtml(fullName)}،</p><p>قام <strong>${escapeHtml(inviterName)}</strong> بدعوتك للانضمام إلى فريق العمل بصفة <strong>${escapeHtml(roleLabel)}</strong>.</p><p>افتح تطبيق DeskFlow وسجّل الدخول باستخدام هذا البريد الإلكتروني لقبول الدعوة.</p>${appLink}<p style="color:#667085;font-size:13px">تنتهي صلاحية الدعوة خلال 14 يوماً. إذا لم تكن تتوقع هذه الدعوة، يمكنك تجاهل الرسالة.</p></div></body></html>`;
    const textContent = `مرحباً ${fullName}، قام ${inviterName} بدعوتك للانضمام إلى DeskFlow بصفة ${roleLabel}. سجّل الدخول باستخدام هذا البريد الإلكتروني لقبول الدعوة. تنتهي صلاحية الدعوة خلال 14 يوماً.${DESKFLOW_APP_URL ? "\\n" + DESKFLOW_APP_URL : ""}`;

    const delivery = await fetch("https://api.brevo.com/v3/smtp/email", {
      method: "POST",
      headers: { "api-key": BREVO_API_KEY, "Content-Type": "application/json", "Accept": "application/json" },
      body: JSON.stringify({
        sender: { name: "DeskFlow", email: BREVO_FROM_EMAIL },
        to: [{ email, name: fullName }],
        subject: "دعوتك للانضمام إلى DeskFlow",
        htmlContent,
        textContent,
        tags: ["deskflow-invitation"],
      }),
      signal: AbortSignal.timeout(20000),
    });

    if (!delivery.ok) {
      const providerMessage = (await delivery.text()).slice(0, 800);
      console.error("Brevo delivery failed", delivery.status, providerMessage);
      await admin.from("invites").delete().eq("id", invite.id);
      return json({ error: "Could not send invitation email. Check Brevo sender verification and API configuration." }, 502);
    }

    return json({
      success: true,
      invite_id: invite.id,
      email_sent: true,
      provider: "brevo",
      role: { id: targetRole.id, name: targetRole.name, slug: targetRole.slug },
    });
  } catch (error) {
    console.error("invite-user failed", error instanceof Error ? error.message : "unknown error");
    return json({ error: "Unexpected invitation service error" }, 500);
  }
});
