import { requireSuperAdmin } from "@/lib/admin";
import { ResponderReviewPage } from "../components/management-pages";

export default async function RespondersPage() {
  await requireSuperAdmin();
  return <ResponderReviewPage />;
}
