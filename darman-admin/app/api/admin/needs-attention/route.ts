import { NextResponse } from "next/server";
import { analyticsDay } from "../../../consultation-analytics";
import {
  attentionCategories, attentionPageSize, maxAttentionPages,
  type AttentionFilter, type AttentionItem, type AttentionQueue,
} from "../../../needs-attention";
import { authorizeAdmin } from "../_admin-auth";
import { testDoctorIds, testPatientIds } from "../_test-accounts";

const headers = { "Cache-Control": "private, no-store" };
const minute = 60_000;
const testDoctors = `(${testDoctorIds.join(",")})`;
const testPatients = `(${testPatientIds.join(",")})`;
type Client = NonNullable<Awaited<ReturnType<typeof authorizeAdmin>>>;
type SourceItem = Omit<AttentionItem, "detail"> & {
  people: { id: string | null; fallback: string }[];
};
type Source = { items: SourceItem[]; count: number };

function collect<Row>(
  response: { data: Row[] | null; count: number | null; error: unknown },
  toItem: (row: Row) => SourceItem,
): Source {
  if (response.error || response.count === null) throw new Error("Queue source unavailable");
  return { items: (response.data ?? []).map(toItem), count: response.count };
}

export async function GET(request: Request) {
  const client = await authorizeAdmin(request);
  if (!client) return NextResponse.json({ error: "Unauthorized" }, { status: 403, headers });

  const params = new URL(request.url).searchParams;
  const filter = params.get("filter") ?? "all";
  const page = Number(params.get("page") ?? "1");
  if ((filter !== "all" && !attentionCategories.some(category => category === filter)) ||
      !Number.isInteger(page) || page < 1 || page > maxAttentionPages) {
    return NextResponse.json({ error: "Invalid queue filter or page" }, { status: 400, headers });
  }

  try {
    const queue = await readQueue(client, filter as AttentionFilter, page, new Date());
    return NextResponse.json(queue, { headers });
  } catch {
    return NextResponse.json({ error: "Could not load the attention queue." }, { status: 502, headers });
  }
}

async function readQueue(client: Client, filter: AttentionFilter, page: number, now: Date): Promise<AttentionQueue> {
  const cutoff = (minutes: number) => new Date(now.getTime() - minutes * minute).toISOString();
  const limit = (kind: AttentionItem["category"]) =>
    filter === "all" || filter === kind ? page * attentionPageSize : 0;
  const booking = () => client.from("bookings")
    .select("id,doctor_id,patient_id,created_at,cancelled_at,follow_up_date", { count: "exact", head: limit("consultations") === 0 })
    .not("doctor_id", "in", testDoctors).not("patient_id", "in", testPatients);
  const consultation = (row: { id: string; doctor_id: string | null; patient_id: string | null }) => ({
    category: "consultations" as const,
    href: `/consultations/${row.id}?from=attention`,
    people: [{ id: row.doctor_id, fallback: "Doctor" }, { id: row.patient_id, fallback: "Patient" }],
  });

  const [verification, waiting, cancelled, followups, topups, withdrawals] = await Promise.all([
    client.from("users").select("uid,updated_at", { count: "exact", head: limit("verification") === 0 })
      .eq("role", "doctor").eq("is_doctor_verified", false).not("uid", "in", testDoctors)
      .not("doctor_documents", "is", null).neq("doctor_documents", "{}")
      .order("updated_at", { nullsFirst: false }).order("uid").limit(limit("verification"))
      .then(result => collect(result, row => ({
        id: `verification-${row.uid}`, category: "verification", title: "Review doctor verification",
        href: `/doctors/${row.uid}?from=attention`, people: [{ id: row.uid, fallback: "Doctor" }],
        when: row.updated_at ?? "", dateLabel: "Profile updated",
      }))),
    booking().eq("status", "pending").lte("created_at", cutoff(20))
      .order("created_at").order("id").limit(limit("consultations"))
      .then(result => collect(result, row => ({
        ...consultation(row), id: `waiting-${row.id}`,
        title: Date.parse(row.created_at) <= Date.parse(cutoff(30))
          ? "Waiting for a response over 30 minutes" : "Request approaching 30 minutes",
        when: row.created_at, dateLabel: "Requested",
      }))),
    booking().in("status", ["cancelled", "canceled"]).is("admin_refunded_at", null)
      .or("accepted_at.not.is.null,started_at.not.is.null").gte("cancelled_at", cutoff(7 * 24 * 60))
      .order("cancelled_at").order("id").limit(limit("consultations"))
      .then(result => collect(result, row => ({
        ...consultation(row), id: `cancelled-${row.id}`, title: "Review cancelled consultation",
        when: row.cancelled_at, dateLabel: "Cancelled",
      }))),
    booking().eq("status", "completed").is("admin_refunded_at", null)
      .is("follow_up_ended_at", null).lt("follow_up_date", analyticsDay(now))
      .order("follow_up_date").order("id").limit(limit("consultations"))
      .then(result => collect(result, row => ({
        ...consultation(row), id: `follow-up-${row.id}`, title: "Overdue follow-up",
        when: row.follow_up_date, dateLabel: "Scheduled for",
      }))),
    client.from("wallet_top_up_requests").select("id,user_id,created_at", { count: "exact", head: limit("wallet") === 0 })
      .in("status", ["pending", "submitted"]).not("receipt_url", "is", null).neq("receipt_url", "")
      .not("user_id", "in", testPatients).order("created_at").order("id").limit(limit("wallet"))
      .then(result => collect(result, row => ({
        id: `top-up-${row.id}`, category: "wallet", title: "Review top-up receipt",
        href: `/manual-topups?request=${row.id}`, people: [{ id: row.user_id, fallback: "Patient" }],
        when: row.created_at, dateLabel: "Requested",
      }))),
    client.from("doctor_withdrawal_requests").select("id,doctor_id,created_at", { count: "exact", head: limit("wallet") === 0 })
      .eq("status", "pending").not("doctor_id", "in", testDoctors)
      .order("created_at").order("id").limit(limit("wallet"))
      .then(result => collect(result, row => ({
        id: `withdrawal-${row.id}`, category: "wallet", title: "Review doctor withdrawal",
        href: `/doctor-withdrawals?request=${row.id}`, people: [{ id: row.doctor_id, fallback: "Doctor" }],
        when: row.created_at, dateLabel: "Requested",
      }))),
  ]);

  const counts = {
    verification: verification.count,
    consultations: waiting.count + cancelled.count + followups.count,
    wallet: topups.count + withdrawals.count,
    all: verification.count + waiting.count + cancelled.count + followups.count + topups.count + withdrawals.count,
  };
  const reviews = [...verification.items, ...topups.items, ...withdrawals.items]
    .sort((a, b) => (a.when || "\uffff").localeCompare(b.when || "\uffff") || a.id.localeCompare(b.id));
  const records = [...waiting.items, ...reviews, ...cancelled.items, ...followups.items];
  const end = page * attentionPageSize;
  const selected = records.slice(end - attentionPageSize, end);
  const ids = [...new Set(selected.flatMap(row => row.people.map(person => person.id)).filter(id => id !== null))];
  const { data, error } = ids.length
    ? await client.from("users").select("uid,name").in("uid", ids)
    : { data: [], error: null };
  if (error) throw new Error("Queue record names unavailable");
  const names = new Map((data ?? []).map(person => [person.uid, person.name]));

  return {
    counts,
    hasMore: page < maxAttentionPages && counts[filter] > end,
    items: selected.map(({ id, category, title, href, people, when, dateLabel }) => ({
      id, category, title, href, when, dateLabel,
      detail: people.map(person => names.get(person.id) || person.fallback).join(" · "),
    })),
  };
}
