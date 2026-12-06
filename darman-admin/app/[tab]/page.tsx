import { redirect } from "next/navigation";
import Home from "../page";

const legacySections: Record<string, string> = {
  wallets: "/finance",
  reviews: "/doctors",
  reports: "/",
};

export default async function AdminSectionPage({ params }: PageProps<"/[tab]">) {
  const { tab } = await params;
  if (Object.hasOwn(legacySections, tab)) redirect(legacySections[tab]);
  return <Home />;
}
