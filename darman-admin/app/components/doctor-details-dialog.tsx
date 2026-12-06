"use client";

import { useCallback, useEffect, useState } from "react";
import { useRouter } from "next/navigation";
import { ArrowLeft, BadgeCheck, CalendarDays, Check, Clock3, Download, ExternalLink, FileText, Mail, Phone, ShieldCheck, Star, Stethoscope, Trash2, UserRound, WalletCards } from "./material-icons";
import StorageImage from "./storage-image";
import "./doctor-profile-v2.css";

type Detail = {
  doctor: Record<string, unknown> & { uid: string; name: string; profile_image: string | null; is_doctor_verified: boolean; is_available: boolean; doctor_documents: string[]; documents: { path: string; url: string | null }[] };
  bookings: Booking[];
  reportableCompletions?: number;
  ratings: Rating[];
  transactions: Transaction[];
};
type Person = { name?: string; profile_image?: string | null; phone?: string | null } | null;
type Booking = { id: string; patient_id: string; status: string; consultation_fee: number | null; gross_fee: number | null; commission_amount: number | null; doctor_earning: number | null; admin_refunded_at: string | null; admin_refund_reason: string | null; created_at: string; completed_at: string | null; follow_up_date: string | null; follow_up_ended_at: string | null; patient: Person };
type Rating = { id: string; patient_id: string; rating: number; review: string | null; created_at: string; patient: Person };
type Transaction = { id: string; transaction_type: string; amount: number; balance_after: number | null; description: string; created_at: string };

const money = (value: unknown) => `Rs. ${Number(value ?? 0).toLocaleString("en-PK", { maximumFractionDigits: 2 })}`;
const date = (value: unknown) => value ? new Intl.DateTimeFormat("en-PK", { dateStyle: "medium", timeStyle: "short" }).format(new Date(String(value))) : "—";
const label = (value: string) => value.replace(/([A-Z])/g, " $1").replace(/_/g, " ").replace(/^./, (letter) => letter.toUpperCase());

export default function DoctorDetailsDialog({
  doctorId, token, onClose, onVerified, onUnverified, onDeleted,
  returnLabel = "Back to doctors",
}: {
  doctorId: string;
  token: string;
  onClose: () => void;
  onVerified: (id: string) => Promise<void>;
  onUnverified: (id: string) => Promise<void>;
  onDeleted?: () => Promise<void>;
  returnLabel?: string;
}) {
  const router = useRouter();
  const [data, setData] = useState<Detail | null>(null);
  const [error, setError] = useState("");
  const [verifying, setVerifying] = useState(false);
  const [confirmUnverify, setConfirmUnverify] = useState(false);
  const [confirmDelete, setConfirmDelete] = useState(false);
  const [deleting, setDeleting] = useState(false);
  const load = useCallback(async (signal?: AbortSignal) => {
    try {
      const response = await fetch(`/api/admin/doctors/${doctorId}`, {
        headers: { Authorization: `Bearer ${token}` },
        signal,
      });
      const json = await response.json();
      if (!response.ok) throw Error(json.error ?? "Could not load the doctor profile.");
      if (!signal?.aborted) {
        setData(json);
        setError("");
      }
    } catch (cause) {
      if (!signal?.aborted) {
        setError(cause instanceof Error ? cause.message : "Could not load the doctor profile.");
      }
    }
  }, [doctorId, token]);
  useEffect(() => {
    const controller = new AbortController();
    const initialRequest = setTimeout(() => void load(controller.signal), 0);
    return () => {
      clearTimeout(initialRequest);
      controller.abort();
    };
  }, [load]);
  const verify = async () => {
    setVerifying(true);
    try { await onVerified(doctorId); await load(); } catch (cause) { setError(cause instanceof Error ? cause.message : "Doctor could not be verified."); } finally { setVerifying(false); }
  };
  const unverify = async () => {
    setVerifying(true);
    try { await onUnverified(doctorId); await load(); } catch (cause) { setError(cause instanceof Error ? cause.message : "Doctor could not be unverified."); } finally { setVerifying(false); }
  };
  const deleteDoctor = async () => {
    setDeleting(true);
    setError("");
    try {
      const response = await fetch(`/api/admin/doctors/${doctorId}`, {
        method: "DELETE",
        headers: { Authorization: `Bearer ${token}` },
      });
      const result = await response.json();
      if (!response.ok) throw Error(result.error ?? "Doctor account could not be deleted.");
      setConfirmDelete(false);
      if (typeof onDeleted === "function") {
        await onDeleted();
      } else {
        onClose();
        router.push("/verification");
      }
    } catch (cause) {
      setConfirmDelete(false);
      setError(cause instanceof Error ? cause.message : "Doctor account could not be deleted.");
    } finally {
      setDeleting(false);
    }
  };
  return <main className="doctor-page doctor-profile-v2">
    <article className="doctor-page-inner">
      <button className="detail-back" onClick={onClose}><ArrowLeft />{returnLabel}</button>
      {!data && !error && <div className="detail-loading"><span /><p>Loading complete doctor overview…</p></div>}
      {error && <div className="detail-error"><ShieldCheck /><h2>Profile could not be loaded</h2><p>{error}</p><button className="blue" onClick={() => void load()}>Try again</button></div>}
      {data && <Profile data={data} token={token} verify={verify} requestUnverify={() => setConfirmUnverify(true)} requestDelete={() => setConfirmDelete(true)} verifying={verifying} reload={load} />}
      {confirmUnverify && <div className="confirm-overlay"><section className="confirm-dialog"><h2>Unverify this doctor?</h2><p>This removes verified status and immediately sets the doctor offline. They will no longer be available for patient bookings.</p><div><button onClick={() => setConfirmUnverify(false)}>Keep verified</button><button className="danger-action" disabled={verifying} onClick={() => { setConfirmUnverify(false); void unverify(); }}>{verifying ? "Updating…" : "Unverify doctor"}</button></div></section></div>}
      {confirmDelete && <div className="confirm-overlay"><section className="confirm-dialog"><h2>Delete this doctor account?</h2><p>This permanently removes the unverified doctor’s login and profile. Accounts with consultations or wallet funds cannot be deleted.</p><div><button onClick={() => setConfirmDelete(false)}>Cancel</button><button className="danger-action" disabled={deleting} onClick={() => void deleteDoctor()}>{deleting ? "Deleting…" : "Delete permanently"}</button></div></section></div>}
    </article>
  </main>;
}

function Profile({ data, token, verify, requestUnverify, requestDelete, verifying, reload }: {
  data: Detail;
  token: string;
  verify: () => Promise<void>;
  requestUnverify: () => void;
  requestDelete: () => void;
  verifying: boolean;
  reload: () => Promise<void>;
}) {
  const { doctor, bookings, ratings, transactions } = data;
  const completed = bookings.filter((booking) => booking.status === "completed" && !booking.admin_refunded_at);
  const cancelled = bookings.filter(({ status }) => status === "cancelled" || status === "canceled");
  const active = bookings.filter(({ status }) => ["pending", "accepted", "inProgress"].includes(status));
  const followUps = bookings.filter((booking) => booking.follow_up_date && !booking.follow_up_ended_at && !booking.admin_refunded_at);
  const totalEarned = completed.reduce((total, booking) => total + Number(booking.doctor_earning ?? 0), 0);
  const grossRevenue = completed.reduce((total, booking) => total + Number(booking.gross_fee ?? booking.consultation_fee ?? 0), 0);
  const totalCommission = completed.reduce((total, booking) => total + Number(booking.commission_amount ?? 0), 0);
  const rating = Number(doctor.doctor_rating ?? 0);
  const ratingCount = Number(doctor.doctor_review_count ?? ratings.length);
  const fee = doctor.consultation_fee == null ? null : money(doctor.consultation_fee);
  const identity = [doctor.title, doctor.specialization].filter(Boolean).map(String).join(" · ");

  function exportHistory() {
    const rows = [
      ["Patient", "Status", "Consultation fee", "Doctor earning", "Date", "Follow-up"],
      ...bookings.map((booking) => [
        booking.patient?.name ?? "Patient",
        booking.admin_refunded_at ? "Refunded" : label(booking.status),
        String(booking.consultation_fee ?? 0),
        String(booking.doctor_earning ?? 0),
        booking.completed_at ?? booking.created_at,
        booking.follow_up_date ?? "",
      ]),
    ];
    const csv = rows.map((row) => row.map((cell) => {
      const value = /^[\s]*[=+\-@]/.test(cell) ? "'" + cell : cell;
      return '"' + value.replaceAll('"', '""') + '"';
    }).join(",")).join("\n");
    const link = document.createElement("a");
    link.href = URL.createObjectURL(new Blob([csv], { type: "text/csv" }));
    link.download = String(doctor.name || "doctor").replaceAll(" ", "-").toLowerCase() + "-consultations.csv";
    link.click();
    URL.revokeObjectURL(link.href);
  }

  return <>
    <header className="profile-v2-header">
      <div className="profile-v2-avatar">
        {doctor.profile_image ? <StorageImage src={doctor.profile_image} size={96} /> : <UserRound />}
      </div>
      <div className="profile-v2-name">
        <h1 dir="auto">{String(doctor.name || "Unnamed doctor")}</h1>
        {identity && <p dir="auto">{identity}</p>}
        <div className="profile-v2-statuses">
          <span className={doctor.is_doctor_verified ? "status completed" : "status pending"}>
            {doctor.is_doctor_verified ? "Verified" : "Verification pending"}
          </span>
          <span className={doctor.is_available ? "status completed" : "status"}>
            {doctor.is_available ? "Available" : "Offline"}
          </span>
          {!doctor.is_profile_completed && <span className="status">Profile incomplete</span>}
        </div>
      </div>
      <div className="profile-v2-actions">
        {doctor.is_doctor_verified ? (
          <button className="workspace-secondary" disabled={verifying} onClick={requestUnverify}>
            {verifying ? "Updating…" : "Unverify doctor"}
          </button>
        ) : <>
          <button className="workspace-secondary profile-v2-danger" onClick={requestDelete}><Trash2 /> Delete</button>
          <button className="blue" disabled={verifying} onClick={() => void verify()}>
            <BadgeCheck /> {verifying ? "Verifying…" : "Verify doctor"}
          </button>
        </>}
      </div>
    </header>

    <section className="profile-v2-summary" aria-label="Doctor overview">
      <Metric label="Completed consultations" value={data.reportableCompletions?.toLocaleString("en-PK") ?? "—"}
        helper="All-time, excluding refunds and test bookings" />
      <Metric label="Patient rating" value={ratingCount > 0 ? rating.toFixed(1) + " / 5" : "—"}
        helper={ratingCount ? ratingCount + (ratingCount === 1 ? " rating" : " ratings") : "No ratings yet"} />
      <Metric label="Consultation fee" value={fee ?? "—"} helper={fee === null ? "Fee not set" : undefined} />
    </section>

    <div className="profile-v2-grid">
      <section className="profile-v2-panel">
        <h2><ShieldCheck /> Verification review</h2>
        <div className="profile-v2-checks">
          <CheckItem yes={Boolean(doctor.profile_image)} text="Profile photo" />
          <CheckItem yes={doctor.documents.length > 0} text="Verification documents" />
          <CheckItem yes={Boolean(doctor.specialization && doctor.qualification)} text="Specialty and qualification" />
        </div>
        {doctor.documents.length ? (
          <DocumentList doctorId={doctor.uid} documents={doctor.documents} token={token} onReplaced={reload} />
        ) : <Empty text="No verification documents uploaded." />}
        {rating > 0 && rating < 3.5 && <p className="profile-v2-attention">Rating is below the platform quality threshold.</p>}
        {cancelled.length >= 3 && <p className="profile-v2-attention">{cancelled.length} of the latest requests were cancelled.</p>}
      </section>

      <section className="profile-v2-panel">
        <h2><CalendarDays /> Recent consultations</h2>
        {bookings.length ? <>
          <dl className="profile-v2-activity">
            <ActivityCount label="Active requests" value={active.length} />
            <ActivityCount label="Completed" value={completed.length} />
            <ActivityCount label="Cancelled" value={cancelled.length} />
            <ActivityCount label="Open follow-ups" value={followUps.length} />
          </dl>
          <a className="profile-v2-text-link" href="#doctor-consultation-history">View consultation history</a>
        </> : <Empty text="No consultation requests yet." />}
      </section>

      <section className="profile-v2-panel profile-v2-record">
        <h2><UserRound /> Account and identity</h2>
        <Info label="Doctor ID" value={doctor.uid} />
        <Info label="Email" value={doctor.email} icon={<Mail />} />
        <Info label="Phone" value={doctor.phone} icon={<Phone />} />
        <Info label="Email verified" value={doctor.is_email_verified ? "Yes" : "No"} />
        <Info label="Phone verified" value={doctor.is_phone_verified ? "Yes" : "No"} />
        <Info label="Gender" value={doctor.gender} />
        <Info label="Date of birth" value={doctor.date_of_birth} />
        <Info label="Joined Darman" value={date(doctor.created_at)} />
        <Info label="Last updated" value={date(doctor.updated_at)} />
      </section>

      <section className="profile-v2-panel profile-v2-record">
        <h2><Stethoscope /> Professional information</h2>
        <Info label="Specialization" value={doctor.specialization} />
        <Info label="Title" value={doctor.title} />
        <Info label="Qualifications" value={doctor.qualification} />
        <Info label="Experience" value={doctor.experience_years == null ? null : String(doctor.experience_years) + " years"} />
        <Info label="Licence number" value={doctor.medical_license_number} />
        <Info label="Profile complete" value={doctor.is_profile_completed ? "Yes" : "No"} />
        <Info label="Bio" value={doctor.bio} />
        {typeof doctor.intro_video_url === "string" && doctor.intro_video_url && (
          <a className="profile-v2-text-link" href={doctor.intro_video_url} target="_blank" rel="noreferrer">
            Watch existing introduction <ExternalLink />
          </a>
        )}
      </section>
    </div>

    <section className="profile-v2-panel profile-v2-wallet">
      <h2><WalletCards /> Wallet and settlement</h2>
      <dl className="profile-v2-activity">
        <ActivityCount label="Wallet balance" value={money(doctor.wallet_balance)} />
        <ActivityCount label="Reserved" value={money(doctor.wallet_reserved_balance)} />
        <ActivityCount label="Recovery due" value={money(doctor.wallet_recovery_due)} />
      </dl>
      {completed.length > 0 && (
        <dl className="profile-v2-activity">
          <ActivityCount label="Recent consultation value" value={money(grossRevenue)} />
          <ActivityCount label="Recent commission" value={money(totalCommission)} />
          <ActivityCount label="Recent doctor earnings" value={money(totalEarned)} />
        </dl>
      )}
      <div className="transaction-list">
        <h3>Recent wallet activity</h3>
        {transactions.length ? transactions.slice(0, 5).map((transaction) => (
          <div key={transaction.id}>
            <span><b>{label(transaction.transaction_type)}</b><small>{transaction.description || date(transaction.created_at)}</small></span>
            <strong>{money(transaction.amount)}</strong>
          </div>
        )) : <Empty text="No wallet transactions yet." />}
      </div>
    </section>

    <section className="profile-v2-panel profile-v2-history" id="doctor-consultation-history">
      <div className="profile-v2-panel-title">
        <h2><CalendarDays /> Consultation history</h2>
        {bookings.length > 0 && <button className="workspace-secondary" onClick={exportHistory}><Download /> Export CSV</button>}
      </div>
      {bookings.length ? (
        <div className="history-table">
          <div className="history-head"><span>Patient</span><span>Status</span><span>Fee and earnings</span><span>Date</span><span>Follow-up</span></div>
          {bookings.map((booking) => (
            <a className="history-row consultation-link" href={"/consultations/" + booking.id} key={booking.id}>
              <span className="patient-cell">
                {booking.patient?.profile_image ? <StorageImage src={booking.patient.profile_image} size={40} /> : <UserRound />}
                {booking.patient?.name || "Patient record unavailable"}
              </span>
              <span className={"status " + (booking.admin_refunded_at ? "refunded" : booking.status)}>
                {booking.admin_refunded_at ? "Refunded" : label(booking.status)}
              </span>
              <span>{money(booking.consultation_fee)}<small>{booking.admin_refunded_at ? "Refund completed" : "Earned " + money(booking.doctor_earning)}</small></span>
              <span>{date(booking.completed_at ?? booking.created_at)}</span>
              <span>{booking.follow_up_date ? booking.follow_up_date + (booking.follow_up_ended_at ? " · ended" : "") : "—"}</span>
            </a>
          ))}
        </div>
      ) : <Empty text="This doctor has no consultation history yet." />}
    </section>

    <section className="profile-v2-panel">
      <h2><Star /> Patient reviews</h2>
      {ratings.length ? <div className="reviews">{ratings.map((entry) => (
        <article key={entry.id}>
          <div>
            <a className="review-patient-link" href={entry.patient ? "/patients/" + entry.patient_id : undefined}>{entry.patient?.name || "Patient"}</a>
            <span aria-label={entry.rating + " out of 5"}>{Array.from({ length: 5 }, (_, index) => (
              <Star key={index} className={index < entry.rating ? "filled" : ""} />
            ))}</span>
          </div>
          <p>{entry.review || "No written review."}</p>
          <small>{date(entry.created_at)}</small>
        </article>
      ))}</div> : <Empty text="No patient ratings have been submitted yet." />}
    </section>
    <DoctorOperations doctorId={doctor.uid} token={token} />
  </>;
}

function ActivityCount({ label, value }: { label: string; value: number | string }) {
  return <div><dt>{label}</dt><dd>{value}</dd></div>;
}

function DocumentList({ doctorId, documents, token, onReplaced }: { doctorId: string; documents: { path: string; url: string | null }[]; token: string; onReplaced: () => Promise<void> }) {
  const [busy, setBusy] = useState("");
  const [message, setMessage] = useState("");
  const replace = async (path: string, file?: File) => {
    if (!file) return;
    setBusy(path); setMessage("");
    try {
      const form = new FormData(); form.append("previousPath", path); form.append("file", file);
      const response = await fetch(`/api/admin/doctors/${doctorId}/documents`, { method: "POST", headers: { Authorization: `Bearer ${token}` }, body: form });
      const result = await response.json();
      if (!response.ok) throw Error(result.error ?? "Document could not be replaced.");
      setMessage("Document replaced. Doctor verification now requires a fresh review.");
      await onReplaced();
    } catch (cause) { setMessage(cause instanceof Error ? cause.message : "Document could not be replaced."); }
    finally { setBusy(""); }
  };
  return <div className="documents document-manager">{documents.map((document, index) => <div className="document-item" key={document.path}>{document.url ? <a href={document.url} target="_blank" rel="noreferrer"><FileText /><span>Document {index + 1}<small>{document.path.split("/").pop()}</small></span><ExternalLink /></a> : <span>Document {index + 1} unavailable. Refresh to try again.</span>}<label className="replace-document"><input type="file" accept="application/pdf,image/jpeg,image/png" disabled={busy === document.path} onChange={event => { void replace(document.path, event.target.files?.[0]); event.currentTarget.value = ""; }} />{busy === document.path ? "Replacing…" : "Replace document"}</label></div>)}{message && <p className="document-message">{message}</p>}</div>;
}

function Metric({ label, value, helper }: { label: string; value: string; helper?: string }) {
  return <article><h2>{label}</h2><strong>{value}</strong>{helper && <p>{helper}</p>}</article>;
}
function CheckItem({ yes, text }: { yes: boolean; text: string }) {
  return (
    <div className={yes ? "ready" : "missing"}>
      <i>{yes ? <Check /> : <Clock3 />}</i>
      <span>{text}</span>
      <small>{yes ? "On file" : "Missing"}</small>
    </div>
  );
}
function Info({ label, value, icon }: { label: string; value: unknown; icon?: React.ReactNode }) { return <div className="info"><small>{label}</small><span>{icon}{value ? String(value) : "—"}</span></div>; }
function Empty({ text }: { text: string }) { return <p className="detail-empty">{text}</p>; }

function DoctorOperations({ doctorId, token }: { doctorId: string; token: string }) {
  const [note, setNote] = useState("");
  const [message, setMessage] = useState("");
  const headers = { "Content-Type": "application/json", Authorization: `Bearer ${token}` };
  const act = async (action: string, value?: boolean) => { const response = await fetch(`/api/admin/doctors/${doctorId}/controls`, { method: "PATCH", headers, body: JSON.stringify({ action, value }) }); const json = await response.json(); setMessage(response.ok ? "Account control updated." : json.error ?? "Could not update account."); };
  const saveNote = async () => { if (!note.trim()) return; const response = await fetch(`/api/admin/doctors/${doctorId}/notes`, { method: "POST", headers, body: JSON.stringify({ body: note }) }); const json = await response.json(); if (response.ok) { setNote(""); setMessage("Internal note saved."); } else setMessage(json.error ?? "Could not save note."); };
  return <section className="profile-v2-panel admin-operations"><h2><ShieldCheck /> Admin operations</h2>{message && <p className="operation-message">{message}</p>}<div className="admin-operation-grid"><article><h3>Account controls</h3><p>Manage the doctor’s public availability and account access.</p><div><button onClick={() => void act("offline")}>Force offline</button><button onClick={() => void act("hide", true)}>Hide from catalogue</button><button className="danger-action" onClick={() => void act("suspend", true)}>Suspend account</button></div></article><article><h3>Internal admin note</h3><p>Visible only to authorised Darman staff.</p><textarea value={note} onChange={event => setNote(event.target.value)} placeholder="Add a private note about this doctor…" maxLength={2000} /><button className="blue" onClick={() => void saveNote()}>Save note</button></article></div></section>;
}
