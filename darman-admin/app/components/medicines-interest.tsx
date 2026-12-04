"use client";

import { useEffect, useState } from "react";
import { RefreshCw, Search } from "lucide-react";
import { medicinesNeeds, type MedicinesInterestEntry } from "../medicines-interest";
import "./medicines-interest.css";

type Result = { entries: MedicinesInterestEntry[]; total: number; pageSize: number };
const dateFormat = new Intl.DateTimeFormat("en", { dateStyle: "medium" });

export default function MedicinesInterest({ token }: { token: string }) {
  const [city, setCity] = useState("");
  const [need, setNeed] = useState("");
  const [page, setPage] = useState(1);
  const [refresh, setRefresh] = useState(0);
  const [result, setResult] = useState<{ key: string; data?: Result; error?: string }>();
  const params = new URLSearchParams({ city, need, page: String(page) }).toString();
  const key = `${params}:${refresh}`;

  useEffect(() => {
    const controller = new AbortController();
    const timer = setTimeout(async () => {
      try {
        const response = await fetch(`/api/admin/medicines-interest?${params}`, {
          headers: { Authorization: `Bearer ${token}` },
          cache: "no-store",
          signal: controller.signal,
        });
        if (!response.ok) throw new Error("Could not load delivery interests.");
        const data: Result = await response.json();
        if (!controller.signal.aborted) setResult({ key, data });
      } catch {
        if (!controller.signal.aborted) {
          setResult({ key, error: "Could not load delivery interests. Try refreshing." });
        }
      }
    }, 220);
    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  }, [key, params, token]);

  const current = result?.key === key ? result : undefined;
  const data = current?.data;
  const pages = Math.max(1, Math.ceil((data?.total ?? 0) / (data?.pageSize ?? 24)));

  return (
    <section className="medicine-interest-panel">
      <div className="medicine-interest-toolbar">
        <label>
          City or area
          <span className="medicine-interest-search">
            <Search size={16} aria-hidden="true" />
            <input value={city} maxLength={80} placeholder="Search location"
              onChange={(event) => { setCity(event.target.value); setPage(1); }} />
          </span>
        </label>
        <label>
          What patients need
          <select value={need} onChange={(event) => { setNeed(event.target.value); setPage(1); }}>
            <option value="">All categories</option>
            {Object.entries(medicinesNeeds).map(([value, label]) => (
              <option key={value} value={value}>{label}</option>
            ))}
          </select>
        </label>
        <button type="button" onClick={() => setRefresh((value) => value + 1)}>
          <RefreshCw size={16} aria-hidden="true" /> Refresh
        </button>
      </div>
      {!current ? <p className="detail-empty" role="status">Loading interests…</p>
        : current.error ? <p className="detail-empty" role="alert">{current.error}</p>
          : data?.entries.length ? (
            <div className="medicine-interest-table">
              <table aria-label="Medicines delivery interests">
                <thead>
                  <tr><th>Patient</th><th>City or area</th><th>Interested in</th><th>Updated</th></tr>
                </thead>
                <tbody>
                  {data.entries.map((entry) => (
                    <tr key={entry.patient_id}>
                      <td>
                        <a href={`/patients/${entry.patient_id}`} dir="auto">
                          {entry.patient?.name || "View patient"}
                        </a>
                        {entry.patient?.phone && <small dir="ltr">{entry.patient.phone}</small>}
                      </td>
                      <td dir="auto">{entry.city}</td>
                      <td><div className="medicine-interest-needs">
                        {entry.needs.map((item) => <span key={item}>{medicinesNeeds[item]}</span>)}
                      </div></td>
                      <td>{dateFormat.format(new Date(entry.updated_at))}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          ) : <p className="detail-empty">No interests found.</p>}
      {data && <div className="pagination">
        <span role="status">{data.total} {data.total === 1 ? "patient" : "patients"}</span>
        {pages > 1 || page > 1 ? <>
          <button type="button" disabled={page <= 1} onClick={() => setPage(page - 1)}>Previous</button>
          <strong>Page {page}</strong>
          <button type="button" disabled={page >= pages} onClick={() => setPage(page + 1)}>Next</button>
        </> : null}
      </div>}
    </section>
  );
}
