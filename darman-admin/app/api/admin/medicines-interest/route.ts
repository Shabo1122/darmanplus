import { NextRequest, NextResponse } from "next/server";
import { authorizeAdmin } from "../_admin-auth";
import {
  medicinesInterestPeriods,
  medicinesInterestSorts,
  medicinesNeeds,
  type MedicinesInterestSort,
} from "../../../medicines-interest";

const pageSize = 24;

export async function GET(request: NextRequest) {
  const headers = { "Cache-Control": "private, no-store" };
  const client = await authorizeAdmin(request);
  if (!client) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 403, headers });
  }

  const params = request.nextUrl.searchParams;
  const page = Number(params.get("page") ?? 1);
  const needs = [...new Set(params.getAll("need").filter(Boolean))];
  const period = params.get("days") ?? "";
  const sort = params.get("sort") ?? "recent";
  if (!Number.isSafeInteger(page) || page < 1 || page > 100000 ||
      needs.some((need) => !Object.hasOwn(medicinesNeeds, need)) ||
      (period && !medicinesInterestPeriods.some((days) => days === period)) ||
      !Object.hasOwn(medicinesInterestSorts, sort)) {
    return NextResponse.json({ error: "Invalid filters." }, { status: 400, headers });
  }

  const city = (params.get("city") ?? "").trim().slice(0, 80);
  const from = (page - 1) * pageSize;
  let query = client.from("medicines_delivery_interest").select(
    "patient_id, city, needs, created_at, updated_at, patient:users!patient_id(name, phone)",
    { count: "exact" },
  );
  if (needs.length) query = query.overlaps("needs", needs);
  if (city) query = query.ilike("city", `%${city.replace(/[\\%_*]/g, "\\$&")}%`);
  if (period) {
    const since = new Date(Date.now() - Number(period) * 86_400_000);
    query = query.gte("updated_at", since.toISOString());
  }

  const { column, ascending } = medicinesInterestSorts[sort as MedicinesInterestSort];
  const { data, error, count } = await query.order(column, { ascending })
    .order("patient_id").range(from, from + pageSize - 1);
  if (error) {
    return NextResponse.json(
      { error: "Could not load delivery interests." },
      { status: 500, headers },
    );
  }
  return NextResponse.json({ entries: data ?? [], total: count ?? 0, pageSize }, { headers });
}
