import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { AdminShell } from "./components/admin-shell";

export const dynamic = "force-dynamic";

export default async function DashboardLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  const supabase = await createClient();
  const { data: { user }, error } = await supabase.auth.getUser();

  if (error || !user) redirect("/login");

  const { data: membership, error: membershipError } = await supabase
    .from("admin_memberships")
    .select("role, station_id, is_active")
    .eq("user_id", user.id)
    .maybeSingle();

  if (membershipError || !membership || !membership.is_active) redirect("/unauthorized");

  return (
    <AdminShell
      email={user.email ?? "Authorised operator"}
      role={membership.role}
      stationId={membership.station_id}
    >
      {children}
    </AdminShell>
  );
}
