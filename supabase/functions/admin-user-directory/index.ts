import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...corsHeaders, "Content-Type": "application/json", "Cache-Control": "no-store" },
});

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return json({ error: "Server is not configured" }, 500);

  const authorization = req.headers.get("Authorization") ?? "";
  const token = authorization.toLowerCase().startsWith("bearer ") ? authorization.slice(7).trim() : "";
  if (!token) return json({ error: "Authentication required" }, 401);
  const authClient = createClient(url, anonKey);
  const { data: authData, error: authError } = await authClient.auth.getUser(token);
  if (authError || !authData.user) return json({ error: "Invalid session" }, 401);

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: membership, error: membershipError } = await admin.from("admin_memberships")
    .select("role, is_active").eq("user_id", authData.user.id).maybeSingle();
  if (membershipError || membership?.role !== "super_admin" || membership.is_active !== true) {
    return json({ error: "Super-admin access required" }, 403);
  }

  const body = await req.json().catch(() => ({}));
  const page = Math.max(1, Math.min(20, Number(body?.page ?? 1) || 1));
  const perPage = Math.max(1, Math.min(200, Number(body?.per_page ?? 100) || 100));
  const search = String(body?.search ?? "").trim().toLowerCase().slice(0, 100);
  const { data, error } = await admin.auth.admin.listUsers({ page, perPage });
  if (error) return json({ error: "Could not load account directory" }, 500);

  const users = (data.users ?? []).map((user) => ({
    id: user.id,
    email: user.email ?? null,
    created_at: user.created_at,
    last_sign_in_at: user.last_sign_in_at ?? null,
    display_name: typeof user.user_metadata?.display_name === "string"
      ? user.user_metadata.display_name.slice(0, 120)
      : null,
    email_confirmed: Boolean(user.email_confirmed_at),
  })).filter((user) => !search ||
    String(user.email ?? "").toLowerCase().includes(search) ||
    String(user.display_name ?? "").toLowerCase().includes(search) ||
    user.id.toLowerCase().includes(search));

  return json({ users, page, per_page: perPage, returned: users.length });
});
