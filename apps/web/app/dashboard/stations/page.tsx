import { requireSuperAdmin } from "@/lib/admin";
import { StationDirectoryPage } from "../components/management-pages";

export default async function StationsPage() {
  await requireSuperAdmin();
  return <StationDirectoryPage />;
}
