export const analyticsPresets = [
  { days: 30, label: "Last 30 days" },
  { days: 90, label: "Last 90 days" },
  { days: 180, label: "Last 180 days" },
] as const;

export const maxAnalyticsDays = 366;
export type AnalyticsRange = { from: string; to: string };
export type GenderGroup = "female" | "male" | "other" | "unknown";

export type AnalyticsTotals = {
  completed: number;
  patients: number;
  doctors: number;
};

export type ConsultationAnalyticsData = {
  range: AnalyticsRange;
  comparison: AnalyticsRange;
  totals: AnalyticsTotals;
  previous: AnalyticsTotals;
  weekly: { from: string; to: string; completed: number; patients: number }[];
  doctors: { id: string; name: string; completed: number; patients: number }[];
  unrankedCompletions: number;
  patients: { firstTime: number; returning: number; repeatWithinPeriod: number };
  gender: Record<GenderGroup, number>;
  missingPatientBookings: number;
};

const dayMs = 86_400_000;
const pakistanOffset = 5 * 60 * 60 * 1000;

function midnightUtc(day: string) {
  return Date.parse(`${day}T00:00:00Z`);
}

export function analyticsDay(now = new Date()) {
  return new Date(now.getTime() + pakistanOffset).toISOString().slice(0, 10);
}

export function shiftAnalyticsDay(day: string, days: number) {
  return new Date(midnightUtc(day) + dayMs * days).toISOString().slice(0, 10);
}

export function getAnalyticsRange(days = 30, today = analyticsDay()): AnalyticsRange {
  return { from: shiftAnalyticsDay(today, -days), to: shiftAnalyticsDay(today, -1) };
}

function isDate(value: string): boolean {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const timestamp = midnightUtc(value);
  return Number.isFinite(timestamp) && new Date(timestamp).toISOString().slice(0, 10) === value;
}

export function analyticsRangeDays(range: AnalyticsRange) {
  return (midnightUtc(range.to) - midnightUtc(range.from)) / dayMs + 1;
}

export function isAnalyticsRange(range: AnalyticsRange, today = analyticsDay()) {
  if (!isDate(range.from) || !isDate(range.to) || range.from < "2000-01-01" || range.to > today) return false;
  const days = analyticsRangeDays(range);
  return days >= 1 && days <= maxAnalyticsDays;
}
