import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";

export async function requireSuperAdmin() {
  const supabase = await createClient();
  const { data: { user }, error } = await supabase.auth.getUser();
  if (error || !user) redirect("/login");

  const { data: membership, error: membershipError } = await supabase
    .from("admin_memberships")
    .select("role, is_active")
    .eq("user_id", user.id)
    .maybeSingle();

  if (membershipError || membership?.role !== "super_admin" || membership.is_active !== true) {
    redirect("/unauthorized");
  }
  return { user, supabase };
}
