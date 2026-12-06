"use client";

import { useEffect, useId, useState, type CSSProperties, type FormEvent } from "react";
import Link from "next/link";
import {
  analyticsDay,
  analyticsPresets,
  getAnalyticsRange,
  isAnalyticsRange,
  maxAnalyticsDays,
  type AnalyticsRange,
  type ConsultationAnalyticsData,
  type GenderGroup,
} from "../consultation-analytics";
import { ChevronRight, ClipboardList, RefreshCw, Stethoscope, Users } from "./material-icons";
import V2Select from "./v2-select";
import "./consultation-analytics.css";

const number = new Intl.NumberFormat("en-PK");
const percent = new Intl.NumberFormat("en-PK", { style: "percent", maximumFractionDigits: 1 });
const date = new Intl.DateTimeFormat("en-PK", { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" });
const shortDate = new Intl.DateTimeFormat("en-PK", { day: "numeric", month: "short", timeZone: "UTC" });

function dateValue(value: string) {
  return new Date(`${value}T00:00:00Z`);
}

function rangeLabel(range: AnalyticsRange) {
  return date.formatRange(dateValue(range.from), dateValue(range.to));
}

const genderLabels: { key: GenderGroup; label: string }[] = [
  { key: "female", label: "Female" },
  { key: "male", label: "Male" },
  { key: "other", label: "Other recorded value" },
  { key: "unknown", label: "Unknown" },
];

type Result = { key: string; data: ConsultationAnalyticsData } | { key: string; error: string };

export default function ConsultationAnalytics({ token }: { token: string }) {
  const [today] = useState(analyticsDay);
  const [range, setRange] = useState(() => getAnalyticsRange(30, today));
  const [preset, setPreset] = useState("30");
  const [draft, setDraft] = useState(range);
  const [rangeError, setRangeError] = useState("");
  const [refresh, setRefresh] = useState(0);
  const [result, setResult] = useState<Result>();
  const dateErrorId = useId();
  const requestKey = `${range.from}:${range.to}:${refresh}`;
  const current = result?.key === requestKey ? result : undefined;
  const report = current && "data" in current ? current.data : undefined;
  const error = current && "error" in current ? current.error : undefined;

  useEffect(() => {
    const controller = new AbortController();
    const params = new URLSearchParams({ from: range.from, to: range.to });
    void fetch(`/api/admin/consultation-analytics?${params}`, {
      headers: { Authorization: `Bearer ${token}` },
      cache: "no-store",
      signal: controller.signal,
    }).then(async (response) => {
      if (!response.ok) {
        throw new Error(response.status === 403
          ? "Your session could not be verified. Sign in again to view analytics."
          : "Could not load consultation analytics.");
      }
      const data: ConsultationAnalyticsData = await response.json();
      if (!controller.signal.aborted) setResult({ key: requestKey, data });
    }).catch((cause: unknown) => {
      if (!controller.signal.aborted) {
        setResult({ key: requestKey, error: cause instanceof Error ? cause.message : "Could not load consultation analytics." });
      }
    });
    return () => controller.abort();
  }, [range.from, range.to, requestKey, token]);

  function choosePreset(value: string) {
    setPreset(value);
    setRangeError("");
    if (value === "custom") {
      setDraft(range);
      return;
    }
    setRange(getAnalyticsRange(Number(value), analyticsDay()));
  }

  function applyCustom(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!isAnalyticsRange(draft)) {
      setRangeError(`Choose an end date on or after the start date, with up to ${maxAnalyticsDays} days.`);
      return;
    }
    setRangeError("");
    setRange(draft);
  }

  return (
    <div className="consultation-analytics">
      <form className="analytics-filters" onSubmit={applyCustom}>
        <label className="analytics-field">
          <span>Date range</span>
          <V2Select value={preset} onChange={(event) => choosePreset(event.target.value)}>
            {analyticsPresets.map(({ days, label }) => <option key={days} value={days}>{label}</option>)}
            <option value="custom">Custom range</option>
          </V2Select>
        </label>
        {preset === "custom" && (
          <>
            <label className="analytics-field">
              <span>From</span>
              <input type="date" required min="2000-01-01" max={draft.to || today} value={draft.from}
                aria-describedby={rangeError ? dateErrorId : undefined}
                onChange={(event) => { setDraft({ ...draft, from: event.target.value }); setRangeError(""); }} />
            </label>
            <label className="analytics-field">
              <span>Through</span>
              <input type="date" required min={draft.from || "2000-01-01"} max={today} value={draft.to}
                aria-describedby={rangeError ? dateErrorId : undefined}
                onChange={(event) => { setDraft({ ...draft, to: event.target.value }); setRangeError(""); }} />
            </label>
            <button className="blue" type="submit">Apply dates</button>
          </>
        )}
        <p className="analytics-range" aria-live="polite">{rangeLabel(range)} <span>PKT</span></p>
        {rangeError && <p className="analytics-filter-error" id={dateErrorId} role="alert">{rangeError}</p>}
      </form>

      {error ? (
        <div className="panel workspace-empty" role="status">
          <p>{error}</p>
          <button className="blue" type="button" onClick={() => setRefresh((value) => value + 1)}>
            <RefreshCw /> Try again
          </button>
        </div>
      ) : !report ? (
        <div className="panel workspace-empty" role="status"><p>Loading consultation analytics…</p></div>
      ) : (
        <Report key={requestKey} report={report} />
      )}
    </div>
  );
}

function Report({ report }: { report: ConsultationAnalyticsData }) {
  const { totals, previous, comparison, patients, gender, doctors, weekly } = report;

  return (
    <>
      <section aria-label="Consultation totals">
        <div className="analytics-summary">
          <Summary label="Completed consultations" value={totals.completed} previous={previous.completed} icon={<ClipboardList />} />
          <Summary label="Patients served" value={totals.patients} previous={previous.patients} icon={<Users />} />
          <Summary label="Doctors with completions" value={totals.doctors} previous={previous.doctors} icon={<Stethoscope />} />
        </div>
        <p className="analytics-comparison">Compared with {rangeLabel(comparison)}</p>
      </section>
      {totals.completed ? (
        <div className="analytics-grid">
          <WeeklyChart weeks={weekly} />
          <PatientMix totals={patients} count={totals.patients} />
          <DoctorRankings doctors={doctors} total={totals.completed} unranked={report.unrankedCompletions} />
          <GenderChart counts={gender} total={totals.patients} />
        </div>
      ) : (
        <div className="panel workspace-empty"><p>No completed consultations in this period.</p></div>
      )}
      <p className="analytics-method">
        Counts use completed, non-refunded consultations, excluding known test accounts.
        Patient counts use unique accounts. Free follow-ups on the same booking count once.
        {report.missingPatientBookings > 0 && (
          <> {number.format(report.missingPatientBookings)} completed bookings have no patient ID and are omitted from patient breakdowns.</>
        )}
      </p>
    </>
  );
}

function Summary({ label, value, previous, icon }: { label: string; value: number; previous: number; icon: React.ReactNode }) {
  const delta = value - previous;
  return (
    <article className="panel analytics-summary-card">
      <div><h2>{label}</h2><span className="analytics-summary-icon">{icon}</span></div>
      <strong>{number.format(value)}</strong>
      <p>{delta ? `${number.format(Math.abs(delta))} ${delta > 0 ? "more" : "fewer"}` : "No change"} · Previous {number.format(previous)}</p>
    </article>
  );
}

function useChartPoint<Key extends string>() {
  const [hovered, setHovered] = useState<Key | null>(null);
  const [focused, setFocused] = useState<Key | null>(null);
  const [selected, setSelected] = useState<Key | null>(null);
  const active = hovered ?? focused ?? selected;

  function point(key: Key) {
    return {
      "aria-pressed": selected === key,
      "data-active": active === key,
      onMouseEnter: () => setHovered(key),
      onMouseLeave: () => setHovered(null),
      onFocus: (event: React.FocusEvent<HTMLButtonElement>) => {
        if (event.currentTarget.matches(":focus-visible")) setFocused(key);
      },
      onBlur: () => setFocused(null),
      onClick: () => setSelected((current) => current === key ? null : key),
      onKeyDown: (event: React.KeyboardEvent<HTMLButtonElement>) => {
        if (event.key === "Escape") {
          setHovered(null);
          setFocused(null);
          setSelected(null);
        }
      },
    };
  }

  return { active, point, setHovered };
}

function WeeklyChart({ weeks }: { weeks: ConsultationAnalyticsData["weekly"] }) {
  const peak = Math.max(1, ...weeks.map(({ completed }) => completed));
  const chart = useChartPoint<string>();
  const active = weeks.find((week) => week.from === chart.active);
  return (
    <section className="panel analytics-panel" aria-labelledby="analytics-weekly-heading">
      <header className="analytics-panel-heading">
        <div><h2 id="analytics-weekly-heading">Weekly consultations</h2><p>Completed per week</p></div>
      </header>
      <div className="analytics-week-scroll" tabIndex={0} role="region" aria-label="Weekly consultation chart">
        <ol className="analytics-weeks" style={{ "--week-count": weeks.length } as CSSProperties}>
          {weeks.map((week) => (
            <li key={week.from}>
              <button type="button" className="analytics-chart-point analytics-week-point" {...chart.point(week.from)}
                aria-label={`${rangeLabel(week)}. ${week.completed} completed, ${week.patients} unique patients.`}>
                <span className="analytics-week-column" aria-hidden="true">
                  <span>{number.format(week.completed)}</span>
                  <i style={{ height: `${week.completed / peak * 77}%` }} />
                </span>
                <time aria-hidden="true" dateTime={week.from}>{shortDate.format(dateValue(week.from))}</time>
              </button>
            </li>
          ))}
        </ol>
      </div>
      <div className="analytics-chart-readout" data-active={Boolean(active)}>
        {active ? (
          <><strong>{rangeLabel(active)}</strong><span>{number.format(active.completed)} completed · {number.format(active.patients)} {active.patients === 1 ? "patient" : "patients"}</span></>
        ) : <span>Select a week to see how many patients completed a consultation.</span>}
      </div>
    </section>
  );
}

function PatientMix({ totals, count }: { totals: ConsultationAnalyticsData["patients"]; count: number }) {
  const chart = useChartPoint<"firstTime" | "returning">();
  const returningShare = count ? totals.returning / count : 0;
  const patientSegments = [
    { key: "firstTime", label: "First-time", count: totals.firstTime },
    { key: "returning", label: "Returning", count: totals.returning },
  ] as const;
  const active = patientSegments.find((segment) => segment.key === chart.active);
  return (
    <section className="panel analytics-panel" aria-labelledby="analytics-patients-heading">
      <header className="analytics-panel-heading">
        <div><h2 id="analytics-patients-heading">First-time vs returning</h2><p>Patients who completed a consultation</p></div>
      </header>
      {!count ? <p className="analytics-empty">No linked patient records in this period.</p> : (
        <>
          <div className="analytics-patient-mix">
            <div className="analytics-donut" aria-hidden="true"
              data-active={chart.active}
              style={{ "--returning": `${returningShare * 100}%` } as CSSProperties}
              onMouseMove={(event) => {
                const bounds = event.currentTarget.getBoundingClientRect();
                const x = event.clientX - bounds.left - bounds.width / 2;
                const y = event.clientY - bounds.top - bounds.height / 2;
                const angle = (Math.atan2(x, -y) / (2 * Math.PI) + 1) % 1;
                chart.setHovered(Math.hypot(x, y) < bounds.width * .37 ? null : angle < returningShare ? "returning" : "firstTime");
              }}
              onMouseLeave={() => chart.setHovered(null)}>
              <div><strong>{number.format(active?.count ?? count)}</strong><span>{active?.label ?? "Patients"}</span></div>
            </div>
            <ul className="analytics-mix-legend">
              {patientSegments.map((segment) => (
                <li key={segment.key}>
                  <button type="button" className="analytics-chart-point" {...chart.point(segment.key)}>
                    <span>{segment.label}</span><strong>{number.format(segment.count)} <small>{percent.format(segment.count / count)}</small></strong>
                  </button>
                </li>
              ))}
            </ul>
          </div>
          <p className="analytics-panel-note">
            Returning patients had a completion before this period.
            {" "}{number.format(totals.repeatWithinPeriod)} completed two or more in this period.
          </p>
        </>
      )}
    </section>
  );
}

function DoctorRankings({ doctors, total, unranked }: {
  doctors: ConsultationAnalyticsData["doctors"]; total: number; unranked: number;
}) {
  const [expanded, setExpanded] = useState(false);
  const chart = useChartPoint<string>();
  const listId = useId();
  const visible = expanded ? doctors : doctors.slice(0, 6);
  const peak = Math.max(1, doctors[0]?.completed ?? 0);
  return (
    <section className="panel analytics-panel" aria-labelledby="analytics-doctors-heading">
      <header className="analytics-panel-heading">
        <div><h2 id="analytics-doctors-heading">Doctor rankings</h2><p>Currently verified doctors · selected dates</p></div>
      </header>
      {!doctors.length && <p className="analytics-empty">No verified doctors had completions in this period.</p>}
      <ol className="analytics-rankings" id={listId}>
        {visible.map(({ id, name, completed, patients }) => (
          <li key={id}>
            <div className="analytics-ranking-label">
              <Link href={`/doctors/${id}?from=analytics`}><span dir="auto">{name}</span><ChevronRight /></Link>
              <strong>{number.format(completed)}</strong>
            </div>
            <button type="button" className="analytics-chart-point analytics-ranking-point" {...chart.point(id)}
              aria-label={`${name}, ${completed} completions and ${patients} patients. ${percent.format(completed / total)} of all completions.`}>
              <span className="analytics-track" aria-hidden="true"><i style={{ width: `${completed / peak * 100}%` }} /></span>
              <span className="analytics-ranking-figures" aria-hidden="true">
                {number.format(patients)} {patients === 1 ? "patient" : "patients"} · {percent.format(completed / total)} of completions
              </span>
            </button>
          </li>
        ))}
      </ol>
      {doctors.length > 6 && (
        <button className="workspace-secondary analytics-show-more" type="button" aria-controls={listId}
          aria-expanded={expanded} onClick={() => setExpanded((value) => !value)}>
          {expanded ? "Show fewer" : `Show all ${number.format(doctors.length)}`}
        </button>
      )}
      {unranked > 0 && (
        <p className="analytics-panel-note">
          {number.format(unranked)} {unranked === 1 ? "completion" : "completions"} from unverified or unavailable profiles are included in the overall total.
        </p>
      )}
    </section>
  );
}

function GenderChart({ counts, total }: { counts: ConsultationAnalyticsData["gender"]; total: number }) {
  const chart = useChartPoint<GenderGroup>();
  const active = genderLabels.find(({ key }) => key === chart.active);
  return (
    <section className="panel analytics-panel" aria-labelledby="analytics-gender-heading">
      <header className="analytics-panel-heading">
        <div><h2 id="analytics-gender-heading">Patients by gender</h2><p>From patient profiles</p></div>
      </header>
      {total ? (
        <ul className="analytics-gender">
          {genderLabels.filter(({ key }) => key !== "other" || counts.other > 0).map(({ key, label }) => (
            <li key={key}>
              <button type="button" className="analytics-chart-point analytics-gender-row" {...chart.point(key)}
                aria-label={`${label}, ${counts[key]} of ${total} patients, ${percent.format(counts[key] / total)}`}>
                <span>{label}</span>
                <span className="analytics-gender-value"><strong>{number.format(counts[key])}</strong> {percent.format(counts[key] / total)}</span>
                <span className="analytics-track" aria-hidden="true"><i style={{ width: `${counts[key] / total * 100}%` }} /></span>
              </button>
            </li>
          ))}
        </ul>
      ) : <p className="analytics-empty">No linked patient records in this period.</p>}
      {total > 0 && (
        <div className="analytics-chart-readout" data-active={Boolean(active)}>
          {active ? <><strong>{active.label}</strong><span>{number.format(counts[active.key])} of {number.format(total)} patients</span></>
            : <span>{number.format(total)} {total === 1 ? "patient" : "patients"} in this period</span>}
        </div>
      )}
    </section>
  );
}
