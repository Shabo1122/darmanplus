"use client";

import { useParams, useRouter } from "next/navigation";
import { useEffect, useState } from "react";
import { createClient } from "@supabase/supabase-js";
import DoctorDetailsDialog from "../../components/doctor-details-dialog";

const supabase = process.env.NEXT_PUBLIC_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY
  ? createClient(process.env.NEXT_PUBLIC_SUPABASE_URL, process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY)
  : null;

export default function DoctorPage() {
  const { id } = useParams<{ id: string }>();
  const router = useRouter();
  const [access, setAccess] = useState<{ token: string; returnPath: string; returnLabel: string }>();
  useEffect(() => {
    const from = new URLSearchParams(window.location.search).get("from");
    const destination = from === "verification"
      ? { returnPath: "/verification", returnLabel: "Back to verification" }
      : from === "analytics"
        ? { returnPath: "/consultation-analytics", returnLabel: "Back to analytics" }
        : from === "attention"
          ? { returnPath: "/", returnLabel: "Back to Overview" }
          : { returnPath: "/doctors", returnLabel: "Back to doctors" };
    void supabase?.auth.getSession().then(({ data }) => {
      setAccess({ token: data.session?.access_token ?? "", ...destination });
    });
  }, [id]);
  if (!access) return <main className="loading"><i /><p>Opening doctor profile…</p></main>;
  const { token, returnPath, returnLabel } = access;
  if (!token) return (
    <main className="setup">
      <h1>Sign in to view the doctor profile</h1>
      <button className="blue" onClick={() => router.push("/doctors")}>Back to sign in</button>
    </main>
  );

  async function updateVerification(method: "PATCH" | "DELETE") {
    const response = await fetch(`/api/admin/doctors/${id}/verify`, { method, headers: { Authorization: `Bearer ${token}` } });
    const result = await response.json();
    if (!response.ok) throw Error(result.error ?? "Unable to update doctor verification.");
  }

  return <DoctorDetailsDialog
    key={id}
    doctorId={id}
    token={token}
    onClose={() => router.push(returnPath)}
    returnLabel={returnLabel}
    onVerified={() => updateVerification("PATCH")}
    onUnverified={() => updateVerification("DELETE")}
    onDeleted={async () => router.push("/verification")}
  />;
}
