import { NextRequest, NextResponse } from "next/server";
import { authorizeAdmin } from "../_admin-auth";
import { medicinesNeeds } from "../../../medicines-interest";

const pageSize = 24;

export async function GET(request: NextRequest) {
  const headers = { "Cache-Control": "private, no-store" };
  const client = await authorizeAdmin(request);
  if (!client) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 403, headers });
  }

  const params = request.nextUrl.searchParams;
  const page = Number(params.get("page") ?? 1);
  const need = params.get("need");
  if (!Number.isSafeInteger(page) || page < 1 || page > 100000 ||
      (need && !Object.prototype.hasOwnProperty.call(medicinesNeeds, need))) {
    return NextResponse.json({ error: "Invalid filters." }, { status: 400, headers });
  }

  const city = (params.get("city") ?? "").trim().slice(0, 80);
  const from = (page - 1) * pageSize;
  let query = client.from("medicines_delivery_interest").select(
    "patient_id, city, needs, created_at, updated_at, patient:users!patient_id(name, phone)",
    { count: "exact" },
  );
  if (need) query = query.contains("needs", [need]);
  if (city) query = query.ilike("city", `%${city.replace(/[\\%_*]/g, "\\$&")}%`);

  const { data, error, count } = await query.order("updated_at", { ascending: false })
    .order("patient_id").range(from, from + pageSize - 1);
  if (error) {
    return NextResponse.json(
      { error: "Could not load delivery interests." },
      { status: 500, headers },
    );
  }
  return NextResponse.json({ entries: data ?? [], total: count ?? 0, pageSize }, { headers });
}
