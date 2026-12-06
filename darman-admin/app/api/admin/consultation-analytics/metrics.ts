import {
  analyticsDay,
  analyticsRangeDays,
  shiftAnalyticsDay,
  type AnalyticsRange,
  type AnalyticsTotals,
  type ConsultationAnalyticsData,
  type GenderGroup,
} from "../../../consultation-analytics";
import type { authorizeAdmin } from "../_admin-auth";
import { testDoctorIds, testPatientIds } from "../_test-accounts";

type AdminClient = NonNullable<Awaited<ReturnType<typeof authorizeAdmin>>>;
type Booking = { id: string; patient_id: string | null; doctor_id: string | null; completed_at: string };
type Doctor = { uid: string; name: string | null; is_doctor_verified: boolean | null };
type Patient = { uid: string; gender: string | null };
const pageSize = 500;
const batchSize = 100;
const testDoctors = new Set(testDoctorIds);
const testPatients = new Set(testPatientIds);

function startOfDay(day: string) {
  return `${day}T00:00:00+05:00`;
}

function isBusinessBooking(booking: Booking) {
  return !testDoctors.has(booking.doctor_id ?? "") && !testPatients.has(booking.patient_id ?? "");
}

function batches(ids: Set<string>) {
  const values = [...ids];
  return Array.from({ length: Math.ceil(values.length / batchSize) }, (_, index) => (
    values.slice(index * batchSize, (index + 1) * batchSize)
  ));
}

async function completionPages(
  client: AdminClient,
  signal: AbortSignal,
  before: string,
  filter: { since: string } | { patientIds: string[] },
) {
  const result: Booking[] = [];
  let cursor: string | undefined;
  for (;;) {
    let query = client.from("bookings")
      .select("id,patient_id,doctor_id,completed_at")
      .eq("status", "completed")
      .is("admin_refunded_at", null)
      .lt("completed_at", before);
    query = "since" in filter
      ? query.gte("completed_at", filter.since)
      : query.in("patient_id", filter.patientIds);
    if (cursor) query = query.gt("id", cursor);

    const { data, error } = await query
      .order("id").limit(pageSize).abortSignal(signal).returns<Booking[]>();
    if (error) throw new Error("Could not read completed consultations.");
    result.push(...data.filter(isBusinessBooking));
    if (data.length < pageSize) return result;
    cursor = data[data.length - 1].id;
  }
}

function participants(bookings: Booking[], field: "patient_id" | "doctor_id") {
  const ids = bookings.map((booking) => booking[field]).filter((id): id is string => id !== null);
  return new Set(ids);
}

function totals(bookings: Booking[], patients: Set<string>, doctors: Set<string>): AnalyticsTotals {
  return { completed: bookings.length, patients: patients.size, doctors: doctors.size };
}

function genderGroup(gender: string | null | undefined): GenderGroup {
  const value = gender?.trim().toLowerCase();
  if (!value) return "unknown";
  if (["female", "f", "woman"].includes(value)) return "female";
  if (["male", "m", "man"].includes(value)) return "male";
  if (["unknown", "prefer not to say", "not specified", "unspecified"].includes(value)) return "unknown";
  return "other";
}

function monday(day: string) {
  const date = new Date(`${day}T00:00:00Z`);
  return shiftAnalyticsDay(day, -((date.getUTCDay() + 6) % 7));
}

function weeklyCompletions(bookings: Booking[], range: AnalyticsRange): ConsultationAnalyticsData["weekly"] {
  const groups = new Map<string, { completed: number; patients: Set<string> }>();
  for (const booking of bookings) {
    const week = monday(analyticsDay(new Date(booking.completed_at)));
    const group = groups.get(week) ?? { completed: 0, patients: new Set<string>() };
    group.completed++;
    if (booking.patient_id) group.patients.add(booking.patient_id);
    groups.set(week, group);
  }

  const weeks: ConsultationAnalyticsData["weekly"] = [];
  for (let week = monday(range.from); week <= range.to; week = shiftAnalyticsDay(week, 7)) {
    const group = groups.get(week);
    const sunday = shiftAnalyticsDay(week, 6);
    weeks.push({
      from: week > range.from ? week : range.from,
      to: sunday < range.to ? sunday : range.to,
      completed: group?.completed ?? 0,
      patients: group?.patients.size ?? 0,
    });
  }
  return weeks;
}

function doctorRankings(bookings: Booking[], profiles: Map<string, Doctor>): ConsultationAnalyticsData["doctors"] {
  const counts = new Map<string, { name: string; completed: number; patients: Set<string> }>();
  for (const booking of bookings) {
    const profile = booking.doctor_id ? profiles.get(booking.doctor_id) : undefined;
    if (!profile?.is_doctor_verified) continue;
    const row = counts.get(profile.uid) ?? {
      name: profile.name?.trim() || "Unnamed doctor",
      completed: 0,
      patients: new Set<string>(),
    };
    row.completed++;
    if (booking.patient_id) row.patients.add(booking.patient_id);
    counts.set(profile.uid, row);
  }

  return [...counts.entries()].map(([id, row]) => ({
    id,
    name: row.name,
    completed: row.completed,
    patients: row.patients.size,
  })).sort((a, b) => b.completed - a.completed || a.name.localeCompare(b.name));
}

export async function getConsultationAnalytics(
  client: AdminClient,
  range: AnalyticsRange,
  signal: AbortSignal,
): Promise<ConsultationAnalyticsData> {
  const comparison = {
    from: shiftAnalyticsDay(range.from, -analyticsRangeDays(range)),
    to: shiftAnalyticsDay(range.from, -1),
  };
  const windowStart = startOfDay(range.from);
  const endExclusive = startOfDay(shiftAnalyticsDay(range.to, 1));
  const allBookings = await completionPages(client, signal, endExclusive, { since: startOfDay(comparison.from) });
  const windowStartMs = Date.parse(windowStart);
  const selected: Booking[] = [];
  const previous: Booking[] = [];
  for (const booking of allBookings) {
    (Date.parse(booking.completed_at) >= windowStartMs ? selected : previous).push(booking);
  }

  const activePatients = participants(selected, "patient_id");
  const activeDoctors = participants(selected, "doctor_id");
  const earlierPatients = participants(previous, "patient_id");
  const needsHistory = new Set([...activePatients].filter((id) => !earlierPatients.has(id)));
  const [patientResults, doctorResults, history] = await Promise.all([
    Promise.all(batches(activePatients).map(async (ids) => {
      const { data, error } = await client.from("users").select("uid,gender")
        .eq("role", "patient").in("uid", ids).abortSignal(signal).returns<Patient[]>();
      if (error) throw new Error("Could not read patient demographics.");
      return data;
    })),
    Promise.all(batches(activeDoctors).map(async (ids) => {
      const { data, error } = await client.from("users").select("uid,name,is_doctor_verified")
        .eq("role", "doctor").in("uid", ids).abortSignal(signal).returns<Doctor[]>();
      if (error) throw new Error("Could not read doctor profiles.");
      return data;
    })),
    Promise.all(batches(needsHistory).map((patientIds) => (
      completionPages(client, signal, startOfDay(comparison.from), { patientIds })
    ))),
  ]);
  const patientProfiles = new Map(patientResults.flat().map((patient) => [patient.uid, patient]));
  const doctorProfiles = new Map(doctorResults.flat().map((doctor) => [doctor.uid, doctor]));
  for (const booking of history.flat()) {
    if (booking.patient_id) earlierPatients.add(booking.patient_id);
  }

  const gender: Record<GenderGroup, number> = { female: 0, male: 0, other: 0, unknown: 0 };
  let returning = 0;
  for (const id of activePatients) {
    gender[genderGroup(patientProfiles.get(id)?.gender)]++;
    if (earlierPatients.has(id)) returning++;
  }
  const completionsPerPatient = new Map<string, number>();
  for (const booking of selected) {
    if (booking.patient_id) {
      completionsPerPatient.set(booking.patient_id, (completionsPerPatient.get(booking.patient_id) ?? 0) + 1);
    }
  }

  const doctors = doctorRankings(selected, doctorProfiles);
  return {
    range,
    comparison,
    totals: totals(selected, activePatients, activeDoctors),
    previous: totals(previous, participants(previous, "patient_id"), participants(previous, "doctor_id")),
    weekly: weeklyCompletions(selected, range),
    doctors,
    unrankedCompletions: selected.length - doctors.reduce((total, doctor) => total + doctor.completed, 0),
    patients: {
      firstTime: activePatients.size - returning,
      returning,
      repeatWithinPeriod: [...completionsPerPatient.values()].filter((count) => count >= 2).length,
    },
    gender,
    missingPatientBookings: selected.filter(({ patient_id }) => !patient_id).length,
  };
}
