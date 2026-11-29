import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": Deno.env.get("APP_ALLOWED_ORIGIN") ?? "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const QUERY = `[out:json][timeout:180];
area["name"="Maharashtra"]["admin_level"="4"]->.a;
nwr["amenity"="police"](area.a);
out center tags;`;

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "POST required" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const authorization = req.headers.get("Authorization");
  if (!supabaseUrl || !anonKey || !serviceRoleKey || !authorization) {
    return json({ error: "Server configuration or user authorization is missing." }, 500);
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const bearerToken = authorization.replace(/^Bearer\\s+/i, "").trim();
  if (!bearerToken) return json({ error: "Bearer user token required." }, 401);
  const { data: userData, error: userError } = await userClient.auth.getUser(bearerToken);
  if (userError || !userData.user) return json({ error: "Valid sign-in required." }, 401);

  const { data: membership, error: membershipError } = await userClient
    .from("admin_memberships")
    .select("role,is_active")
    .eq("user_id", userData.user.id)
    .maybeSingle();
  if (membershipError || membership?.role !== "super_admin" || membership.is_active !== true) {
    return json({ error: "Active HER-NET super-admin access required." }, 403);
  }

  const serviceClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let osm: { elements?: Array<Record<string, unknown>> } | null = null;
  const endpoints = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
  ];
  let lastError = "No Overpass endpoint responded.";
  for (const endpoint of endpoints) {
    try {
      const response = await fetch(endpoint, {
        method: "POST",
        headers: {
          "Content-Type": "application/x-www-form-urlencoded;charset=UTF-8",
          "User-Agent": "HER-NET police station directory sync (contact: project administrator)",
        },
        body: new URLSearchParams({ data: QUERY }),
        signal: AbortSignal.timeout(165_000),
      });
      if (!response.ok) {
        lastError = `Overpass returned HTTP ${response.status}.`;
        continue;
      }
      osm = await response.json();
      if (Array.isArray(osm?.elements)) break;
      lastError = "Overpass returned an unexpected response.";
    } catch (error) {
      lastError = error instanceof Error ? error.message : "Overpass request failed.";
    }
  }

  if (!osm || !Array.isArray(osm.elements)) {
    return json({ error: "OpenStreetMap sync failed. No existing records were changed.", detail: lastError }, 502);
  }

  const rows = osm.elements.flatMap((element) => {
    const type = element.type;
    const id = element.id;
    const tags = (element.tags && typeof element.tags === "object" ? element.tags : {}) as Record<string, string>;
    const center = element.center as { lat?: number; lon?: number } | undefined;
    const latitude = typeof element.lat === "number" ? element.lat : center?.lat;
    const longitude = typeof element.lon === "number" ? element.lon : center?.lon;
    if (
      !["node", "way", "relation"].includes(String(type)) ||
      typeof id !== "number" ||
      typeof latitude !== "number" ||
      typeof longitude !== "number"
    ) return [];

    return [{
      osm_type: String(type),
      osm_id: id,
      name: tags.name ?? tags["name:en"] ?? null,
      city: tags["addr:city"] ?? tags["addr:town"] ?? null,
      district: tags["addr:district"] ?? tags["is_in:district"] ?? null,
      region: "Maharashtra",
      latitude,
      longitude,
      tags,
      source_url: `https://www.openstreetmap.org/${type}/${id}`,
      imported_at: new Date().toISOString(),
    }];
  });

  let upserted = 0;
  for (let offset = 0; offset < rows.length; offset += 100) {
    const batch = rows.slice(offset, offset + 100);
    const { error } = await serviceClient
      .from("police_station_candidates")
      .upsert(batch, { onConflict: "osm_type,osm_id", ignoreDuplicates: false });
    if (error) {
      return json({
        error: "OpenStreetMap data was fetched, but a database batch failed.",
        imported_before_error: upserted,
        detail: error.message,
      }, 500);
    }
    upserted += batch.length;
  }

  return json({
    success: true,
    source: "OpenStreetMap Overpass API",
    query_timestamp: new Date().toISOString(),
    osm_elements: osm.elements.length,
    candidates_upserted: upserted,
    skipped_without_coordinates: osm.elements.length - rows.length,
    records_remain_unverified: true,
    attribution: "© OpenStreetMap contributors",
    reference_count_only: "BPR&D / PIB aggregate counts are a cross-check, not a one-to-one expected OSM feature count.",
  });
});
