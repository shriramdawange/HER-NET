import { requireSuperAdmin } from "@/lib/admin";
import { UserAccessPage } from "../components/management-pages";

export default async function UsersPage() {
  await requireSuperAdmin();
  return <UserAccessPage />;
}
