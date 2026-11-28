import { LiveCommandCenter } from "../components/live-command-center";
import type { AdminRole } from "../components/types";

export default async function IncidentsPage() {
  const { createClient } = await import("@/lib/supabase/server");
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  const { data: membership } = await supabase.from("admin_memberships")
    .select("role,station_id").eq("user_id",user?.id ?? "").maybeSingle();

  return <LiveCommandCenter role={(membership?.role ?? "police_officer") as AdminRole} stationId={membership?.station_id ?? null} />;
}
