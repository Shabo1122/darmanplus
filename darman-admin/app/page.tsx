"use client";

import { Suspense, useCallback, useEffect, useRef, useState } from "react";
import { usePathname, useSearchParams } from "next/navigation";
import Image from "next/image";
import Link from "next/link";
import {
  ArrowUpRight,
  BellRing,
  ArrowRight,
  BadgeCheck,
  ChevronDown,
  ChevronRight,
  Banknote,
  CalendarClock,
  CheckCircle2,
  ClipboardList,
  Eye,
  EyeOff,
  Menu,
  LayoutDashboard,
  LogOut,
  PackageSearch,
  ReceiptText,
  Search,
  X,
  Stethoscope,
  TrendingUp,
  UserRound,
  Users,
  WalletCards,
  XCircle,
} from "./components/material-icons";
import { createClient, Session } from "@supabase/supabase-js";
import StorageImage from "./components/storage-image";
import DoctorWithdrawals from "./components/doctor-withdrawals";
import Announcements from "./components/announcements";
import MedicinesInterest from "./components/medicines-interest";
import ConsultationAnalytics from "./components/consultation-analytics";
import NeedsAttention from "./components/needs-attention";
import WalletPaymentSettings from "./components/wallet-payment-settings";

type U = {
  uid: string;
  name: string;
  email?: string;
  phone?: string;
  profile_image?: string;
  specialization?: string;
  is_doctor_verified?: boolean;
  is_profile_completed?: boolean;
};
type C = {
  id: string;
  status: string;
  consultation_fee: number;
  created_at: string;
  completed_at?: string;
  admin_refunded_at?: string;
  follow_up_date?: string;
  doctor: U | null;
  patient: U | null;
};
type D = {
  doctors: U[];
  patients: U[];
  consultations: C[];
  stats: Record<string, number>;
  pagination: { page: number; pageSize: number; total: number; totalPages: number };
};
type TopUp = {
  payment_account_code?: string | null;
  payment_country?: string;
  submitted_at?: string;
  id: string;
  user_id: string;
  amount: number | null;
  currency: string;
  receipt_url: string;
  receipt_signed_url: string;
  status: string;
  response_message?: string;
  created_at: string;
  completed_at?: string;
  user: {
    uid: string;
    name: string;
    email?: string;
    phone?: string;
    profile_image?: string;
    wallet_balance?: number;
  } | null;
};
type FinanceData = {
  summary: {
    topUps: number;
    topUpCount: number;
    revenue: number;
    grossConsultations: number;
    consultationCount: number;
    doctorEarnings: number;
    effectiveCommissionRate: number;
    doctorPayable: number;
    patientFunds: number;
    patientAvailable: number;
    patientReserved: number;
    patientFundHolders: number;
    reservedPatientCount: number;
    totalLiabilities: number;
  };
  doctors: { id: string; name: string; email?: string; profileImage?: string; unpaid: number }[];
  patientFunds: {
    id: string;
    name: string;
    email?: string;
    profileImage?: string;
    available: number;
    reserved: number;
    total: number;
  }[];
  recentTopUps: {
    id: string;
    amount: number;
    description: string;
    created_at: string;
  }[];
  recentActivity: {
    id: string;
    transaction_type: string;
    amount: number;
    description: string;
    created_at: string;
    userName?: string;
  }[];
};
type Section =
  | "overview"
  | "doctors"
  | "patients"
  | "verification"
  | "consultations"
  | "consultation-analytics"
  | "followups"
  | "finance"
  | "manual-topups"
  | "doctor-withdrawals"
  | "payment-qr"
  | "announcements"
  | "medicines-interest";

const sb =
  process.env.NEXT_PUBLIC_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY
    ? createClient(process.env.NEXT_PUBLIC_SUPABASE_URL, process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY)
    : null;

const sections = {
  overview: { label: "Overview", icon: LayoutDashboard },
  doctors: { label: "Doctors", icon: Stethoscope },
  patients: { label: "Patients", icon: Users },
  verification: { label: "Verification", icon: BadgeCheck },
  consultations: { label: "Consultations", icon: ClipboardList },
  "consultation-analytics": { label: "Consultation analytics", icon: TrendingUp },
  followups: { label: "Follow-ups", icon: CalendarClock },
  finance: { label: "Finance", icon: Banknote },
  "manual-topups": { label: "Manual top-ups", icon: ReceiptText },
  "doctor-withdrawals": { label: "Doctor withdrawals", icon: ArrowUpRight },
  "payment-qr": { label: "Payment accounts", icon: WalletCards },
  announcements: { label: "Announcements", icon: BellRing },
  "medicines-interest": { label: "Store interests", icon: PackageSearch },
} satisfies Record<Section, { label: string; icon: typeof LayoutDashboard }>;

const navigation: { label: string; items: Section[] }[] = [
  { label: "Care", items: ["consultations", "consultation-analytics", "followups", "doctors", "verification", "patients"] },
  { label: "Payments", items: ["finance", "manual-topups", "doctor-withdrawals", "payment-qr"] },
  { label: "Outreach", items: ["announcements", "medicines-interest"] },
];

const count = new Intl.NumberFormat("en-PK");
const recordDate = new Intl.DateTimeFormat("en-PK", {
  day: "numeric", month: "short", year: "numeric",
});

function recordStatus(record: C) {
  return record.admin_refunded_at ? "refunded" : record.status;
}

function Status({ record }: { record: C }) {
  const status = recordStatus(record);
  const labels: Record<string, string> = {
    pending: "Pending", accepted: "Accepted", inProgress: "In progress",
    completed: "Completed", cancelled: "Cancelled", canceled: "Cancelled", refunded: "Refunded",
  };
  return <span className={`status ${status}`}>{labels[status] ?? status}</span>;
}

function Wordmark() {
  return (
    <div className="admin-wordmark">
      <Image src="/darman-v2/wordmark.svg" alt="Darman" width={104} height={21} unoptimized />
      <span>Admin</span>
    </div>
  );
}

function WorkspaceNavigation({
  section,
  email,
  onNavigate,
  onSignOut,
}: {
  section: Section;
  email?: string;
  onNavigate: (next: Section) => void;
  onSignOut: () => void;
}) {
  const [open, setOpen] = useState<"account" | "navigation" | null>(null);
  const toolbar = useRef<HTMLElement>(null);
  const sidebar = useRef<HTMLElement>(null);
  const trigger = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    if (!open) return;
    function dismissOutside(event: PointerEvent) {
      if (!(event.target instanceof Node)) return;
      if (!toolbar.current?.contains(event.target) && !sidebar.current?.contains(event.target)) {
        setOpen(null);
      }
    }
    function dismissWithEscape(event: KeyboardEvent) {
      if (event.key !== "Escape") return;
      setOpen(null);
      trigger.current?.focus();
    }
    document.addEventListener("pointerdown", dismissOutside);
    document.addEventListener("keydown", dismissWithEscape);
    return () => {
      document.removeEventListener("pointerdown", dismissOutside);
      document.removeEventListener("keydown", dismissWithEscape);
    };
  }, [open]);

  function toggle(name: "account" | "navigation", event: React.MouseEvent<HTMLButtonElement>) {
    trigger.current = event.currentTarget;
    setOpen((current) => current === name ? null : name);
  }

  function select(next: Section) {
    setOpen(null);
    onNavigate(next);
  }

  function sectionLink(id: Section) {
    const { icon: Icon, label } = sections[id];
    return (
      <Link
        key={id}
        href={sectionHref(id)}
        aria-current={section === id ? "page" : undefined}
        className="workspace-link"
        onNavigate={() => select(id)}
      >
        <Icon aria-hidden="true" />
        <span>{label}</span>
      </Link>
    );
  }

  return (
    <>
      <header className="workspace-topbar" ref={toolbar}>
        <Link className="workspace-brand" href="/" onNavigate={() => select("overview")}>
          <Wordmark />
        </Link>
        <div className="workspace-actions">
          <div className="workspace-account">
            <button
              type="button"
              className="workspace-account-button"
              aria-label="Account"
              aria-controls="workspace-account-actions"
              aria-expanded={open === "account"}
              onClick={(event) => toggle("account", event)}
            >
              <span className="workspace-account-icon"><UserRound aria-hidden="true" /></span>
              <span className="workspace-account-label">Account</span>
              <ChevronDown aria-hidden="true" />
            </button>
            <div className="workspace-popover" id="workspace-account-actions" hidden={open !== "account"}>
              {email && <span className="workspace-account-email" dir="auto">{email}</span>}
              <button type="button" className="workspace-link workspace-signout" onClick={onSignOut}>
                <LogOut aria-hidden="true" /> Sign out
              </button>
            </div>
          </div>
          <button
            type="button"
            className="workspace-menu"
            aria-label="Navigation"
            aria-controls="workspace-navigation"
            aria-expanded={open === "navigation"}
            onClick={(event) => toggle("navigation", event)}
          >
            {open === "navigation" ? <X aria-hidden="true" /> : <Menu aria-hidden="true" />}
          </button>
        </div>
      </header>
      <nav
        id="workspace-navigation"
        className="workspace-sidebar"
        aria-label="Admin navigation"
        data-open={open === "navigation"}
        ref={sidebar}
      >
        {sectionLink("overview")}
        {navigation.map(({ label, items }) => (
          <div className="workspace-group" key={label}>
            <p>{label}</p>
            {items.map(sectionLink)}
          </div>
        ))}
      </nav>
    </>
  );
}

function sectionHref(section: Section) {
  return section === "overview" ? "/" : `/${section}`;
}

type ListResponse = { key: string; data: D } | { key: string; error: string };

export default function Home() {
  const pathname = usePathname();
  const slug = pathname.slice(1);
  const section = Object.hasOwn(sections, slug) ? (slug as Section) : "overview";
  const tabContent = useRef<HTMLElement>(null);
  const [session, setSession] = useState<Session | null>(null);
  const [authChecking, setAuthChecking] = useState(true);
  const [authError, setAuthError] = useState(false);
  const [authAttempt, setAuthAttempt] = useState(0);
  const [response, setResponse] = useState<ListResponse | null>(null);
  const [filters, setFilters] = useState({ section, search: "", page: 1 });
  const [refresh, setRefresh] = useState(0);

  useEffect(() => {
    tabContent.current?.scrollTo(0, 0);
  }, [section]);

  const q = filters.section === section ? filters.search : "";
  const page = filters.section === section ? filters.page : 1;
  const isDirectory = section === "doctors" || section === "patients" || section === "verification";
  const isHistory = section === "consultations" || section === "followups";
  const loadsRecords = isDirectory || isHistory || section === "overview";
  const serverSearch = isDirectory ? q.trim() : "";
  const dataUrl = recordsUrl(section, page, serverSearch);
  const accessToken = session?.access_token;

  useEffect(() => {
    const client = sb;
    if (!client) return;
    let authorization: AbortController | undefined;
    const { data: { subscription } } = client.auth.onAuthStateChange((_, current) => {
      authorization?.abort();
      setAuthError(false);
      if (!current) {
        setSession(null);
        setResponse(null);
        setAuthChecking(false);
        return;
      }
      const controller = new AbortController();
      authorization = controller;
      void (async () => {
        try {
          const url = recordsUrl("overview", 1, "");
          const result = await fetch(url, {
            headers: { Authorization: `Bearer ${current.access_token}` },
            signal: controller.signal,
          });
          if (result.status === 401 || result.status === 403) {
            if (controller.signal.aborted) return;
            setSession(null);
            setResponse(null);
            await client.auth.signOut();
            return;
          }
          if (!result.ok) throw new Error("Admin authorization is temporarily unavailable.");
          const data: D = await result.json();
          if (controller.signal.aborted) return;
          setResponse({ key: url, data });
          setSession(current);
        } catch {
          if (controller.signal.aborted) return;
          setSession(null);
          setResponse(null);
          setAuthError(true);
        } finally {
          if (!controller.signal.aborted) setAuthChecking(false);
        }
      })();
    });
    return () => {
      authorization?.abort();
      subscription.unsubscribe();
    };
  }, [authAttempt]);

  useEffect(() => {
    if (!accessToken || !loadsRecords) return;
    const controller = new AbortController();
    const timer = setTimeout(async () => {
      try {
        const result = await fetch(dataUrl, {
          headers: { Authorization: `Bearer ${accessToken}` },
          signal: controller.signal,
        });
        if (result.status === 401 || result.status === 403) {
          if (!controller.signal.aborted) {
            setResponse(null);
            void sb?.auth.signOut();
          }
          return;
        }
        if (!result.ok) throw new Error("These records could not be loaded.");
        const data: D = await result.json();
        if (!controller.signal.aborted) setResponse({ key: dataUrl, data });
      } catch {
        if (!controller.signal.aborted) {
          setResponse({ key: dataUrl, error: "These records could not be loaded." });
        }
      }
    }, 180);
    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  }, [accessToken, dataUrl, loadsRecords, refresh]);

  function resetSection(next: Section) {
    if (next !== section) {
      setFilters({ section: next, search: "", page: 1 });
    }
  }

  if (!sb) return <main className="setup"><h1>Configure Darman Admin</h1></main>;
  if (authChecking) return <main className="loading"><i /><p>Opening Darman Admin…</p></main>;
  if (authError) return (
    <main className="setup">
      <h1>Darman Admin is temporarily unavailable</h1>
      <button className="blue" onClick={() => {
        setAuthChecking(true);
        setAuthAttempt((n) => n + 1);
      }}>Try again</button>
    </main>
  );
  if (!session) return <Login />;

  const current = response?.key === dataUrl ? response : undefined;
  const data = current && "data" in current ? current.data : null;
  const loadError = current && "error" in current ? current.error : null;
  const verified = data?.stats.verifiedDoctors ?? 0;
  const pending = data?.stats.pendingDoctors ?? 0;
  const incomplete = data?.stats.incompleteDoctors ?? 0;
  const people = section === "patients" ? data?.patients ?? [] : data?.doctors ?? [];
  const consultations = (data?.consultations ?? []).filter((row) => !q.trim() || [
    row.id, row.doctor?.name, row.patient?.name, recordStatus(row),
  ].some((value) => value?.toLowerCase().includes(q.trim().toLowerCase())));
  const total = data?.pagination.total;
  return (
    <div className="workspace">
      <a className="workspace-skip" href="#workspace-content">Skip to content</a>
      <WorkspaceNavigation section={section} email={session.user.email} onNavigate={resetSection} onSignOut={() => void sb.auth.signOut()} />
      <main id="workspace-content" className="content workspace-content" ref={tabContent} tabIndex={0}>
        <header className="workspace-header">
          {section !== "overview" && (
            <nav className="workspace-breadcrumb" aria-label="Breadcrumb">
              <Link href="/" onNavigate={() => resetSection("overview")}>Overview</Link>
              <ChevronRight aria-hidden="true" />
              <span aria-current="page">{sections[section].label}</span>
            </nav>
          )}
          <h1>{sections[section].label}</h1>
        </header>

        {section === "overview" && <NeedsAttention key={session.user.id} token={session.access_token} />}
        {section === "overview" && !data ? (
          <div className="panel workspace-empty" aria-live="polite">
            {loadError ? (
              <>
                <p>{loadError}</p>
                <button className="blue" onClick={() => setRefresh((n) => n + 1)}>Try again</button>
              </>
            ) : <p>Loading records…</p>}
          </div>
        ) : section === "overview" && data ? (
          <Overview data={data} />
        ) : section === "manual-topups" || section === "doctor-withdrawals" ? (
          <Suspense fallback={<p className="detail-empty">Opening wallet reviews…</p>}>
            <WalletReview token={session.access_token} section={section} />
          </Suspense>
        ) : section === "announcements" ? (
          <Announcements token={session.access_token} />
        ) : section === "medicines-interest" ? (
          <MedicinesInterest key={session.user.id} token={session.access_token} />
        ) : section === "consultation-analytics" ? (
          <ConsultationAnalytics key={session.user.id} token={session.access_token} />
        ) : section === "payment-qr" ? (
          <WalletPaymentSettings token={session.access_token} />
        ) : section === "finance" ? (
          <Finance token={session.access_token} />
        ) : (
          <section className="panel workspace-records">
            <div className="workspace-toolbar">
              <label className="workspace-search">
                <Search aria-hidden="true" />
                <input
                  aria-label={isHistory ? "Search this page" : "Search by name, email or phone"}
                  value={q}
                  type="search"
                  onChange={(event) => setFilters({
                    section, search: event.target.value, page: isHistory ? page : 1,
                  })}
                  placeholder={isHistory ? "Search this page" : "Search by name, email or phone"}
                />
              </label>
              <div className="workspace-list-summary" aria-live="polite">
                {section === "doctors" ? (
                  <><span>{count.format(verified)} verified</span><span>{count.format(incomplete)} profiles incomplete</span></>
                ) : section === "verification" ? (
                  <span>{count.format(pending)} pending review</span>
                ) : typeof total === "number" ? (
                  <span>{count.format(total)} {total === 1 ? "record" : "records"}</span>
                ) : null}
              </div>
            </div>
            {!data ? (
              <div className="workspace-empty" aria-live="polite">
                <p>{loadError ?? "Loading records…"}</p>
                {loadError && <button className="blue" onClick={() => setRefresh((n) => n + 1)}>Try again</button>}
              </div>
            ) : isHistory ? <History rows={consultations} showFollowUp={section === "followups"} /> : (
              <div className="directory">
                {people.map((person) => (
                  <article className="directory-row" key={person.uid}>
                    <div className="directory-person">
                      {person.profile_image ? (
                        <StorageImage src={person.profile_image} size={42} />
                      ) : <span className="directory-avatar" aria-hidden="true">{(person.name || "U")[0]}</span>}
                      <div>
                        <h2 dir="auto">{person.name || "Unnamed account"}</h2>
                        <p dir="auto">{person.specialization || person.phone || person.email || "No details provided"}</p>
                      </div>
                    </div>
                    {section !== "patients" && (
                      <div className="directory-status">
                        <span className={`status ${person.is_doctor_verified ? "completed" : "pending"}`}>
                          {person.is_doctor_verified ? "Verified" : "Pending review"}
                        </span>
                        {person.is_doctor_verified && !person.is_profile_completed && (
                          <span className="status status-neutral">Profile incomplete</span>
                        )}
                      </div>
                    )}
                    {section === "patients" ? (
                      <Link className="workspace-secondary" href={`/patients/${person.uid}`}>
                        Open profile <ChevronRight aria-hidden="true" />
                      </Link>
                    ) : (
                      <Link
                        className="workspace-secondary"
                        href={`/doctors/${person.uid}${section === "verification" ? "?from=verification" : ""}`}
                      >
                        {section === "verification" ? "Review profile" : "Open profile"} <ChevronRight aria-hidden="true" />
                      </Link>
                    )}
                  </article>
                ))}
                {people.length === 0 && <p className="detail-empty">No matching records.</p>}
              </div>
            )}
            {data && data.pagination.totalPages > 1 && (
              <Pagination
                page={data.pagination.page}
                totalPages={data.pagination.totalPages}
                total={data.pagination.total}
                onChange={(next) => setFilters({ section, search: q, page: next })}
              />
            )}
          </section>
        )}
      </main>
    </div>
  );
}

function recordsUrl(section: Section, page: number, q: string) {
  const params = new URLSearchParams({ scope: section, page: String(page), pageSize: "24" });
  if (q) params.set("q", q);
  return `/api/admin/users?${params}`;
}

function Finance({ token }: { token: string }) {
  const [range, setRange] = useState<"all" | "today" | "week" | "month" | "custom">("all"),
    [from, setFrom] = useState(""),
    [to, setTo] = useState("");
  const [result, setResult] = useState<{ rangeKey: string; data?: FinanceData; error?: string }>();
  const [retry, setRetry] = useState(0);
  const rangeKey = `${range}:${from}:${to}:${retry}`;
  const invalidRange = range === "custom" && !!from && !!to && from > to;
  const current = result?.rangeKey === rangeKey ? result : undefined;
  const data = current?.data;

  useEffect(() => {
    if (invalidRange) return;
    const controller = new AbortController();
    const now = new Date();
    let start = "";
    let end = "";
    if (range === "today") {
      start = new Date(now.getFullYear(), now.getMonth(), now.getDate()).toISOString();
    } else if (range === "week") {
      start = new Date(now.getTime() - 7 * 86400000).toISOString();
    } else if (range === "month") {
      start = new Date(now.getFullYear(), now.getMonth(), 1).toISOString();
    } else if (range === "custom") {
      if (from) start = new Date(`${from}T00:00:00`).toISOString();
      if (to) end = new Date(`${to}T23:59:59`).toISOString();
    }
    const params = new URLSearchParams();
    if (start) params.set("from", start);
    if (end) params.set("to", end);
    fetch(`/api/admin/finance?${params}`, {
      headers: { Authorization: `Bearer ${token}` },
      signal: controller.signal,
    })
      .then(async (response) => {
        const result = await response.json();
        if (!response.ok) throw new Error(result.error ?? "Finance data could not be loaded.");
        if (!controller.signal.aborted) setResult({ rangeKey, data: result });
      })
      .catch(() => {
        if (!controller.signal.aborted) setResult({ rangeKey, error: "Finance data could not be loaded." });
      });
    return () => controller.abort();
  }, [token, range, from, to, rangeKey, invalidRange]);

  const money = (value: number) => `Rs. ${Number(value ?? 0).toLocaleString("en-PK")}`;
  const summary = data?.summary;

  return (
    <section className="finance-page">
      <div className="finance-heading">
        <div>
          <h2>Money position and movement</h2>
        </div>
        <div className="finance-toolbar"><div className="topup-tabs">
          {(["all", "today", "week", "month", "custom"] as const).map((option) => (
            <button key={option} aria-pressed={range === option} className={range === option ? "selected" : ""} onClick={() => setRange(option)}>
              {option === "all" ? "All time" : option}
            </button>
          ))}
        </div></div>
      </div>
      {range === "custom" && (
        <div className="finance-custom-row">
          <span>Transaction period</span>
          <div className="finance-dates">
            <input aria-label="From date" type="date" value={from} onInput={(event) => setFrom(event.currentTarget.value)} onChange={(event) => setFrom(event.currentTarget.value)} />
            <span>to</span>
            <input aria-label="To date" type="date" value={to} onInput={(event) => setTo(event.currentTarget.value)} onChange={(event) => setTo(event.currentTarget.value)} />
          </div>
        </div>
      )}

      {!data ? (
        <div className="panel workspace-empty" role="status">
          <p>{invalidRange ? "Choose an end date on or after the start date." : current?.error ?? "Loading finance overview…"}</p>
          {current?.error && <button className="blue" onClick={() => setRetry((n) => n + 1)}>Try again</button>}
        </div>
      ) : <>

      <div className="finance-position">
        <article className="finance-primary"><small>Darman revenue</small><strong>{money(summary?.revenue ?? 0)}</strong><span>Commission earned in selected period</span><em>{(summary?.effectiveCommissionRate ?? 0).toFixed(1)}% effective commission</em></article>
        <article><small>Total funds owed</small><strong>{money(summary?.totalLiabilities ?? 0)}</strong><span>Current patient funds and doctor balances</span></article>
        <div className="finance-liability-split"><span><small>Patient funds held</small><b>{money(summary?.patientFunds ?? 0)}</b><em>{money(summary?.patientAvailable ?? 0)} available · {money(summary?.patientReserved ?? 0)} reserved</em><em>{summary?.patientFundHolders ?? 0} patients</em></span><span><small>Doctor payables</small><b>{money(summary?.doctorPayable ?? 0)}</b></span></div>
      </div>

      <div className="finance-summary">
        <article><small>Patient top-ups</small><strong>{money(summary?.topUps ?? 0)}</strong><span>{summary?.topUpCount ?? 0} successful wallet credits</span></article>
        <article><small>Consultation volume</small><strong>{money(summary?.grossConsultations ?? 0)}</strong><span>{summary?.consultationCount ?? 0} completed settlements</span></article>
        <article><small>Doctor earnings</small><strong>{money(summary?.doctorEarnings ?? 0)}</strong><span>Earnings generated in period</span></article>
        <article><small>Reserved patient funds</small><strong>{money(summary?.patientReserved ?? 0)}</strong><span>{summary?.reservedPatientCount ?? 0} patients · {money(summary?.patientAvailable ?? 0)} available</span></article>
      </div>

      <div className="finance-grid">
        <div className="finance-column">
          <section className="panel finance-panel finance-liabilities-panel">
            <div className="finance-panel-head"><div><small>LIABILITIES</small><h2>Doctor payables</h2></div><b>{data?.doctors.length ?? 0} doctors</b></div>
            <div className="finance-list finance-people-list">
              {data?.doctors.map((doctor) => (
                <a className="finance-person" href={`/doctors/${doctor.id}`} key={doctor.id}>{doctor.profileImage ? <StorageImage src={doctor.profileImage} size={64} /> : <i>{(doctor.name || "D")[0]}</i>}<span><strong>{doctor.name || "Unnamed doctor"}</strong><small>View doctor profile</small></span><b>{money(doctor.unpaid)}</b><ArrowRight /></a>
              ))}
              {!data?.doctors.length && <p className="detail-empty">No unpaid doctor balances.</p>}
            </div>
          </section>
          <section className="panel finance-panel finance-patient-panel">
            <div className="finance-panel-head"><div><small>CUSTOMER FUNDS</small><h2>Patient funds held</h2></div><b>{data?.patientFunds.length ?? 0} patients</b></div>
            <div className="finance-list finance-people-list">
              {data?.patientFunds.map((patient) => (
                <a className="finance-person patient-fund-person" href={`/patients/${patient.id}`} key={patient.id}>{patient.profileImage ? <StorageImage src={patient.profileImage} size={64} /> : <i>{(patient.name || "P")[0]}</i>}<span><strong>{patient.name || "Unnamed patient"}</strong><small>{money(patient.available)} available · {money(patient.reserved)} reserved</small></span><b>{money(patient.total)}</b><ArrowRight /></a>
              ))}
              {!data?.patientFunds.length && <p className="detail-empty">No patient funds are currently held.</p>}
            </div>
          </section>
        </div>
        <section className="panel finance-panel finance-ledger-panel">
          <div className="finance-panel-head"><div><small>LEDGER</small><h2>Recent money movement</h2></div><b>{data?.recentActivity.length ?? 0} entries</b></div>
          <div className="finance-list">
            {data?.recentActivity.map((entry) => (
              <article key={entry.id}><i className={`finance-kind ${entry.transaction_type}`}>{entry.transaction_type.replaceAll("_", " ")}</i><span><strong>{entry.userName || entry.description}</strong><small>{new Date(entry.created_at).toLocaleString()}</small></span><b className={entry.amount >= 0 ? "finance-positive" : "finance-negative"}>{entry.amount >= 0 ? "+" : "-"}{money(Math.abs(entry.amount))}</b></article>
            ))}
            {!data?.recentActivity.length && <p className="detail-empty">No financial activity in this period.</p>}
          </div>
        </section>
      </div>
      <p className="finance-note">Top-ups are customer funds, not Darman revenue. Current patient and doctor balances are shown regardless of the selected transaction period.</p>
      </>}
    </section>
  );
}

function Login() {
  const [email, setEmail] = useState(""),
    [password, setPassword] = useState(""),
    [showPassword, setShowPassword] = useState(false),
    [error, setError] = useState(""),
    [loading, setLoading] = useState(false);
  async function submit(e: React.FormEvent) {
    e.preventDefault();
    setError("");
    setLoading(true);
    const { data, error } = await sb!.auth.signInWithPassword({
      email: email.trim(),
      password,
    });
    if (error || !data.session) {
      setLoading(false);
      setError("Incorrect email or password.");
      return;
    }
    const authorization = await fetch("/api/admin/users", {
      headers: { Authorization: `Bearer ${data.session.access_token}` },
    });
    if (!authorization.ok) {
      await sb!.auth.signOut();
      setLoading(false);
      setError("This email is not authorized for Darman Admin.");
      return;
    }
    setLoading(false);
  }
  return (
    <main className="login">
      <section>
        <Wordmark />
        <div className="copy"><h1>Sign in</h1></div>
        <form onSubmit={submit}>
          <label>
            Email
            <input
              type="email"
              autoComplete="username"
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="admin@example.com"
              required
            />
          </label>
          <label>
            Password
            <span className="password-field">
              <input
                type={showPassword ? "text" : "password"}
                autoComplete="current-password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder="Password"
                required
              />
              <button
                type="button"
                onClick={() => setShowPassword((visible) => !visible)}
                aria-label={showPassword ? "Hide password" : "Show password"}
                title={showPassword ? "Hide password" : "Show password"}
              >
                {showPassword ? <EyeOff /> : <Eye />}
              </button>
            </span>
          </label>
          {error && <em>{error}</em>}
          <button disabled={loading}>
            {loading ? "Signing in..." : "Sign in"}
          </button>
        </form>
      </section>
    </main>
  );
}

const paymentProviders: Record<string, string> = {
  ubl: "UBL",
  sadapay: "SadaPay",
  easypaisa: "Easypaisa",
  mehr_iran: "Bank Mehr Iran",
};

function topUpMethod(row: TopUp) {
  const provider = row.payment_account_code
    ? paymentProviders[row.payment_account_code] ?? row.payment_account_code
    : "JazzCash";
  return `${row.payment_country === "IR" ? "Iran" : "Pakistan"} · ${provider}`;
}

function WalletReview({ token, section }: { token: string; section: "manual-topups" | "doctor-withdrawals" }) {
  const requestId = useSearchParams().get("request");
  return (
    <>
      {requestId !== null && (
        <nav className="attention-return" aria-label="Wallet review navigation">
          <Link href="/" className="workspace-secondary">Back to Overview</Link>
          <Link href={`/${section}`} className="workspace-secondary">
            {section === "manual-topups" ? "All top-ups" : "All withdrawals"}
          </Link>
        </nav>
      )}
      {section === "manual-topups"
        ? <ManualTopUps key={requestId} token={token} requestId={requestId} />
        : <DoctorWithdrawals key={requestId} token={token} requestId={requestId} />}
    </>
  );
}

function ManualTopUps({ token, requestId }: { token: string; requestId: string | null }) {
  const [rows, setRows] = useState<TopUp[]>([]),
    [loading, setLoading] = useState(true),
    [busy, setBusy] = useState(""),
    [message, setMessage] = useState(""),
    [filter, setFilter] = useState<"pending" | "approved" | "rejected" | "all">(
      "pending",
    ),
    [search, setSearch] = useState(""),
    [from, setFrom] = useState(""),
    [to, setTo] = useState(""),
    [draft, setDraft] = useState({ amount: "", reason: "" }),
    [dialog, setDialog] = useState<{
      action: "approve" | "reject";
      row: TopUp;
    } | null>(null),
    [alerts, setAlerts] = useState(false);
  const known = useRef<Set<string>>(new Set()),
    ready = useRef(false);
  const load = useCallback(async (silent = false, signal?: AbortSignal) => {
    if (!silent) setLoading(true);
    try {
      const url = requestId === null ? "/api/admin/manual-topups" : `/api/admin/manual-topups?request=${encodeURIComponent(requestId)}`;
      const r = await fetch(url, {
        headers: { Authorization: `Bearer ${token}` },
        signal,
      });
      if (!r.ok) throw new Error("Payment requests could not be loaded.");
      const j = await r.json();
      if (signal?.aborted) return;
      const next: TopUp[] = j.requests ?? [];
    const fresh = next.filter(
      (x) =>
        ["pending", "submitted"].includes(x.status) && !known.current.has(x.id),
    );
    next.forEach((x) => known.current.add(x.id));
    if (
      ready.current &&
      fresh.length &&
      alerts &&
      typeof window !== "undefined" &&
      Notification.permission === "granted"
    ) {
      const x = fresh[0];
      new Notification("New manual payment request", {
        body: `${
          x.user?.name || "A patient"
        } uploaded a wallet top-up receipt.`,
      });
    }
    ready.current = true;
    setRows(next);
    } catch {
      if (!silent && !signal?.aborted) setMessage("Payment requests could not be loaded. Refresh the page to try again.");
    } finally {
      if (!silent && !signal?.aborted) setLoading(false);
    }
  }, [token, alerts, requestId]);
  useEffect(() => {
    const controller = new AbortController();
    const initial = setTimeout(() => void load(false, controller.signal), 0);
    const timer = setInterval(() => void load(true, controller.signal), 20000);
    return () => {
      controller.abort();
      clearTimeout(initial);
      clearInterval(timer);
    };
  }, [load]);
  async function enableAlerts() {
    if (typeof window === "undefined" || !("Notification" in window)) {
      setMessage("Browser notifications are not supported here.");
      return;
    }
    const permission = await Notification.requestPermission();
    setAlerts(permission === "granted");
    setMessage(
      permission === "granted"
        ? "Admin alerts enabled for new payment requests."
        : "Notification permission was not allowed.",
    );
  }
  async function decide() {
    if (!dialog) return;
    setBusy(dialog.row.id);
    setMessage("");
    const r = await fetch(`/api/admin/manual-topups/${dialog.row.id}`, {
        method: "PATCH",
        headers: {
          "Content-Type": "application/json",
          Authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({
          action: dialog.action,
          amount: draft.amount,
          reason: draft.reason,
        }),
      }),
      j = await r.json();
    setBusy("");
    if (!r.ok) {
      setMessage(j.error ?? "Could not update request.");
      return;
    }
    setMessage(
      dialog.action === "approve"
        ? "Wallet top-up approved and patient notified."
        : "Request rejected and patient notified.",
    );
    setDialog(null);
    setDraft({ amount: "", reason: "" });
    void load();
  }
  const pending = rows.filter((x) =>
      ["pending", "submitted"].includes(x.status),
    ).length,
    cash = (n: number | null | undefined) =>
      n == null ? "Amount pending" : `Rs. ${Number(n).toLocaleString("en-PK")}`;
  const visible = requestId !== null ? rows : rows
    .filter((x) =>
      filter === "all" ? true : filter === "pending"
        ? ["pending", "submitted"].includes(x.status)
        : filter === "approved"
        ? x.status === "succeeded"
        : x.status === "failed",
    )
    .filter((x) =>
      `${x.user?.name ?? ""} ${x.user?.phone ?? ""} ${x.user?.email ?? ""} ${
        x.user_id
      }`
        .toLowerCase()
        .includes(search.toLowerCase()),
    )
    .filter(
      (x) => !from || new Date(x.created_at) >= new Date(`${from}T00:00:00`),
    )
    .filter((x) => !to || new Date(x.created_at) <= new Date(`${to}T23:59:59`))
    .sort(
      (a, b) =>
        new Date(b.completed_at ?? b.created_at).getTime() -
        new Date(a.completed_at ?? a.created_at).getTime(),
    );
  return (
    <section className="manual-topups">
      {requestId === null && <div className="topup-summary">
        <article>
          <small>Pending review</small>
          <strong>{pending}</strong>
        </article>
        <article>
          <small>Approved payments</small>
          <strong>{rows.filter((x) => x.status === "succeeded").length}</strong>
        </article>
        <article>
          <small>Rejected receipts</small>
          <strong>{rows.filter((x) => x.status === "failed").length}</strong>
        </article>
        <article>
          <small>Total credited</small>
          <strong>
            {cash(
              rows
                .filter((x) => x.status === "succeeded")
                .reduce((n, x) => n + Number(x.amount ?? 0), 0),
            )}
          </strong>
        </article>
      </div>}
      <section className="panel">
        {requestId === null && <div className="topup-toolbar">
          <div className="topup-tabs">
            {(["pending", "approved", "rejected", "all"] as const).map((x) => (
              <button
                key={x}
                className={filter === x ? "selected" : ""}
                onClick={() => setFilter(x)}
              >
                {x}
              </button>
            ))}
          </div>
          <label>
            <Search />
            <input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              placeholder="Search patient, phone or email"
            />
          </label>
          <input
            type="date"
            value={from}
            onChange={(e) => setFrom(e.target.value)}
          />
          <input
            type="date"
            value={to}
            onChange={(e) => setTo(e.target.value)}
          />
          <button
            className={alerts ? "alert-enabled" : "alert-enable"}
            onClick={() => void enableAlerts()}
          >
            {alerts ? "Alerts on" : "Enable alerts"}
          </button>
        </div>}
        {message && <div className="topup-message">{message}</div>}
        {loading ? (
          <p className="detail-empty">Loading manual top-up requests...</p>
        ) : (
          <div className="topup-list">
            {visible.map((x) => (
              <article className="topup-row" key={x.id}>
                <div className="topup-user">
                  {x.user?.profile_image ? (
                    <StorageImage src={x.user.profile_image} size={80} />
                  ) : (
                    <b>{(x.user?.name || "U")[0]}</b>
                  )}
                  <span>
                    <strong>{x.user?.name || "Unknown user"}</strong>
                    <small>{x.user?.phone || x.user?.email || x.user_id}</small>
                  </span>
                </div>
                <span>
                  <small>Submitted</small>
                  <b>{new Date(x.submitted_at ?? x.created_at).toLocaleString()}</b>
                  <small>{topUpMethod(x)}</small>
                </span>
                <i className={`status ${x.status}`}>{x.status}</i>
                <span>
                  <small>Amount</small>
                  <b>{cash(x.amount)}</b>
                </span>
                <a
                  className="receipt-link"
                  href={x.receipt_signed_url}
                  target="_blank"
                >
                  <Eye />
                  View receipt
                </a>
                {["pending", "submitted"].includes(x.status) ? (
                  <div className="topup-actions">
                    <button
                      className="blue"
                      disabled={busy === x.id}
                      onClick={() => {
                        setDraft({ amount: "", reason: "" });
                        setDialog({ action: "approve", row: x });
                      }}
                    >
                      <CheckCircle2 />
                      Approve payment
                    </button>
                    <button
                      className="reject-topup"
                      disabled={busy === x.id}
                      onClick={() => {
                        setDraft({ amount: "", reason: "" });
                        setDialog({ action: "reject", row: x });
                      }}
                    >
                      <XCircle />
                      Reject
                    </button>
                  </div>
                ) : (
                  <small className="topup-note">
                    {x.response_message || "Processed"}
                  </small>
                )}
              </article>
            ))}
            {!visible.length && !message && (
              <p className="detail-empty">{requestId !== null ? "This top-up request could not be found." : "No manual top-up requests found."}</p>
            )}
          </div>
        )}
      </section>
      {dialog && (
        <div className="confirm-overlay">
          <article className="confirm-dialog topup-dialog">
            <h2>
              {dialog.action === "approve"
                ? "Approve manual payment"
                : "Reject manual payment"}
            </h2>
            <p>
              {dialog.row.user?.name || "This patient"} submitted a receipt
              for {topUpMethod(dialog.row)}. Review it before confirming.
            </p>
            <a
              className="receipt-link dialog-receipt"
              href={dialog.row.receipt_signed_url}
              target="_blank"
            >
              <Eye />
              Open receipt
            </a>
            {dialog.action === "approve" && dialog.row.payment_country === "IR" && (
              <p>Verify the Iranian receipt and its currency unit. Enter the final PKR credit you have approved manually.</p>
            )}
            {dialog.action === "approve" ? (
              <label>
                PKR Wallet credit
                <input
                  type="number"
                  min="0.01"
                  step="0.01"
                  value={draft.amount}
                  onChange={(e) =>
                    setDraft({ ...draft, amount: e.target.value })
                  }
                  placeholder="Enter amount in PKR"
                />
              </label>
            ) : (
              <label>
                Reason
                <input
                  value={draft.reason}
                  onChange={(e) =>
                    setDraft({ ...draft, reason: e.target.value })
                  }
                  placeholder="Receipt is invalid or amount not received"
                />
              </label>
            )}
            <div>
              <button onClick={() => setDialog(null)}>Cancel</button>
              <button
                className={
                  dialog.action === "approve" ? "blue" : "danger-action"
                }
                disabled={busy === dialog.row.id}
                onClick={() => void decide()}
              >
                {busy === dialog.row.id
                  ? "Saving..."
                  : dialog.action === "approve"
                  ? "Confirm credit"
                  : "Confirm rejection"}
              </button>
            </div>
          </article>
        </div>
      )}
    </section>
  );
}

function Overview({ data }: { data: D }) {
  const { stats, consultations, pagination } = data;
  const statusCounts = {
    completed: 0,
    open: 0,
    cancelled: 0,
    refunded: 0,
    other: 0,
  };
  for (const record of consultations) {
    switch (recordStatus(record)) {
      case "completed": statusCounts.completed++; break;
      case "pending":
      case "accepted":
      case "inProgress": statusCounts.open++; break;
      case "cancelled":
      case "canceled": statusCounts.cancelled++; break;
      case "refunded": statusCounts.refunded++; break;
      default: statusCounts.other++;
    }
  }
  const breakdown = [
    { label: "Completed", value: statusCounts.completed, tone: "completed" },
    { label: "Open", value: statusCounts.open, tone: "open" },
    { label: "Cancelled", value: statusCounts.cancelled, tone: "cancelled" },
    { label: "Refunded", value: statusCounts.refunded, tone: "other" },
    { label: "Other statuses", value: statusCounts.other, tone: "other" },
  ].filter(({ value }, index) => index < 3 || value > 0);

  return (
    <div className="operations">
      <section className="panel operations-priority" aria-labelledby="operations-priority-title">
        <div className="operations-panel-heading">
          <h2 id="operations-priority-title">Doctor verification</h2>
          <span className="operations-icon"><BadgeCheck aria-hidden="true" /></span>
        </div>
        <div className="operations-priority-body">
          <strong>{count.format(stats.pendingDoctors)}</strong>
          <p>Profiles awaiting review</p>
          <Link href="/verification" className="blue">
            Review queue <ArrowUpRight aria-hidden="true" />
          </Link>
        </div>
      </section>

      <section className="panel operations-totals" aria-labelledby="operations-totals-title">
        <div className="operations-panel-heading">
          <h2 id="operations-totals-title">Platform totals</h2>
          <span className="operations-icon"><Users aria-hidden="true" /></span>
        </div>
        <div className="operations-metrics">
          <Metric icon={<Users />} label="Registered patients" value={stats.patients} />
          <Metric icon={<BadgeCheck />} label="Verified doctors" value={stats.verifiedDoctors} />
          <Metric icon={<Stethoscope />} label="Doctors online" value={stats.availableDoctors} />
          <Metric icon={<ClipboardList />} label="Total consultations" value={pagination.total} />
        </div>
      </section>

      <section className="panel operations-breakdown" aria-labelledby="operations-breakdown-title">
        <div className="operations-panel-heading">
          <div>
            <h2 id="operations-breakdown-title">Consultation status</h2>
            {consultations.length > 0 && <p>Latest {count.format(consultations.length)} records</p>}
          </div>
          <span className="operations-icon"><ClipboardList aria-hidden="true" /></span>
        </div>
        {consultations.length ? (
          <div className="operations-breakdown-body">
            <div className="operations-status-bar" aria-hidden="true">
              {breakdown.filter(({ value }) => value > 0).map(({ label, value, tone }) => (
                <span key={label} data-tone={tone} style={{ flexGrow: value }} />
              ))}
            </div>
            <dl className="operations-status-list">
              {breakdown.map(({ label, value, tone }) => (
                <div className="operations-status-row" key={label} data-tone={tone}>
                  <dt>{label}</dt>
                  <dd>{count.format(value)}</dd>
                </div>
              ))}
            </dl>
          </div>
        ) : <p className="detail-empty">No consultations recorded yet.</p>}
      </section>

      <section className="panel operations-queue" aria-labelledby="operations-queue-title">
        <div className="operations-panel-heading">
          <h2 id="operations-queue-title">Care team</h2>
          <span className="operations-icon"><Stethoscope aria-hidden="true" /></span>
        </div>
        <Link className="operations-queue-row" href="/doctors">
          <span className="operations-record-icon"><BadgeCheck aria-hidden="true" /></span>
          <span className="operations-queue-label">
            <strong>Incomplete profiles</strong><small>Verified doctors</small>
          </span>
          <span className="operations-count">{count.format(stats.incompleteDoctors)}</span>
          <ChevronRight className="operations-arrow" aria-hidden="true" />
        </Link>
        <Link className="operations-queue-row" href="/followups">
          <span className="operations-record-icon"><CalendarClock aria-hidden="true" /></span>
          <span className="operations-queue-label">
            <strong>Follow-up consultations</strong>
          </span>
          <ChevronRight className="operations-arrow" aria-hidden="true" />
        </Link>
        <Link className="operations-queue-row" href="/patients">
          <span className="operations-record-icon"><Users aria-hidden="true" /></span>
          <span className="operations-queue-label"><strong>Patient directory</strong></span>
          <ChevronRight className="operations-arrow" aria-hidden="true" />
        </Link>
      </section>

      <section className="panel operations-activity" aria-labelledby="operations-activity-title">
        <div className="operations-panel-heading">
          <h2 id="operations-activity-title">Recent consultations</h2>
          <Link className="workspace-secondary" href="/consultations">View all <ChevronRight aria-hidden="true" /></Link>
        </div>
        {consultations.length ? (
          <div className="operations-activity-list">
            <div className="operations-activity-head" aria-hidden="true">
              <span>Consultation</span><span>Status</span><span>Fee</span><span>Date</span>
            </div>
            {consultations.slice(0, 5).map((record) => {
              const displayDate = record.completed_at ?? record.created_at;
              return (
                <Link key={record.id} className="operations-activity-row" href={`/consultations/${record.id}`}>
                  <span className="operations-activity-person">
                    <span className="operations-record-icon"><Stethoscope aria-hidden="true" /></span>
                    <span className="operations-queue-label">
                      <strong dir="auto">{record.doctor?.name || "Doctor"}</strong>
                      <small dir="auto">{record.patient?.name || "Patient"}</small>
                    </span>
                  </span>
                  <Status record={record} />
                  <strong className="operations-fee">Rs. {count.format(record.consultation_fee)}</strong>
                  <time dateTime={displayDate}>{recordDate.format(new Date(displayDate))}</time>
                  <ChevronRight className="operations-arrow" aria-hidden="true" />
                </Link>
              );
            })}
          </div>
        ) : <p className="detail-empty">No consultations recorded yet.</p>}
      </section>
    </div>
  );
}

function Metric({ icon, label, value }: { icon: React.ReactNode; label: string; value: number }) {
  return (
    <article className="operations-metric">
      <span className="operations-icon" aria-hidden="true">{icon}</span>
      <span className="operations-metric-label">{label}</span>
      <strong>{count.format(value)}</strong>
    </article>
  );
}

function History({ rows, showFollowUp }: { rows: C[]; showFollowUp: boolean }) {
  if (!rows.length) return <p className="detail-empty">No consultation records found.</p>;
  return (
    <div className="history-table">
      <div className="history-head" aria-hidden="true">
        <span>Doctor</span><span>Patient</span><span>Status</span><span>Fee</span><span>{showFollowUp ? "Follow-up date" : "Date"}</span>
      </div>
      {rows.map((record) => (
        <Link className="history-row consultation-link" href={`/consultations/${record.id}`} key={record.id}>
          <span dir="auto"><span className="workspace-sr-only">Doctor </span>{record.doctor?.name || "—"}</span>
          <span dir="auto"><span className="workspace-sr-only">Patient </span>{record.patient?.name || "—"}</span>
          <Status record={record} />
          <span>Rs. {count.format(record.consultation_fee)}</span>
          <time dateTime={showFollowUp ? record.follow_up_date : record.completed_at ?? record.created_at}>
            {showFollowUp && record.follow_up_date
              ? recordDate.format(new Date(`${record.follow_up_date.slice(0, 10)}T12:00:00`))
              : recordDate.format(new Date(record.completed_at ?? record.created_at))}
          </time>
        </Link>
      ))}
    </div>
  );
}

function Pagination({ page, totalPages, total, onChange }: {
  page: number;
  totalPages: number;
  total: number;
  onChange: (page: number) => void;
}) {
  return (
    <nav className="pagination" aria-label="Pagination">
      <span>{total.toLocaleString()} records</span>
      <button disabled={page <= 1} onClick={() => onChange(page - 1)}>Previous</button>
      <strong>{page} / {totalPages}</strong>
      <button disabled={page >= totalPages} onClick={() => onChange(page + 1)}>Next</button>
    </nav>
  );
}
