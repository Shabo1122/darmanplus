import { NextRequest, NextResponse } from "next/server";
import { getAnalyticsRange, isAnalyticsRange, maxAnalyticsDays } from "../../../consultation-analytics";
import { authorizeAdmin } from "../_admin-auth";
import { getConsultationAnalytics } from "./metrics";

const headers = { "Cache-Control": "private, no-store" };

export async function GET(request: NextRequest) {
  try {
    const client = await authorizeAdmin(request);
    if (!client) return NextResponse.json({ error: "Unauthorized" }, { status: 403, headers });

    const params = request.nextUrl.searchParams;
    const from = params.get("from");
    const to = params.get("to");
    const range = from === null && to === null ? getAnalyticsRange() : { from: from ?? "", to: to ?? "" };
    if (!isAnalyticsRange(range)) {
      return NextResponse.json({
        error: `Choose a valid date range of up to ${maxAnalyticsDays} days ending today or earlier.`,
      }, { status: 400, headers });
    }

    const data = await getConsultationAnalytics(client, range, request.signal);
    return NextResponse.json(data, { headers });
  } catch {
    return NextResponse.json({ error: "Could not load consultation analytics." }, { status: 500, headers });
  }
}
