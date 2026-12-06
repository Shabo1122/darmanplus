"use client";

import { useEffect, useState } from "react";
import { ArrowDown, ArrowUp, ArrowUpDown, ChevronDown, ListFilter, RefreshCw, Search, X } from "./material-icons";
import V2Select from "./v2-select";
import {
  medicinesInterestPeriods,
  medicinesNeeds,
  storeCategories,
  type StoreInterestSummary,
  type MedicinesInterestEntry,
  type MedicinesInterestSort,
  type MedicinesNeed,
} from "../medicines-interest";
import "./medicines-interest.css";

type Result = { entries: MedicinesInterestEntry[]; total: number; pageSize: number; summary: StoreInterestSummary | null };
const dateFormat = new Intl.DateTimeFormat("en", { dateStyle: "medium", timeStyle: "short" });
const categories = Object.keys(medicinesNeeds) as MedicinesNeed[];

export default function MedicinesInterest({ token }: { token: string }) {
  const [city, setCity] = useState("");
  const [needs, setNeeds] = useState<MedicinesNeed[]>([]);
  const [days, setDays] = useState("");
  const [status, setStatus] = useState("");
  const [sort, setSort] = useState<MedicinesInterestSort>("recent");
  const [page, setPage] = useState(1);
  const [refresh, setRefresh] = useState(0);
  const [result, setResult] = useState<{ key: string; data?: Result; error?: string }>();
  const query = new URLSearchParams({ city: city.trim(), days, status, sort, page: String(page) });
  for (const need of needs) query.append("need", need);
  const params = query.toString();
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
    }, 200);
    return () => {
      clearTimeout(timer);
      controller.abort();
    };
  }, [key, params, token]);

  const current = result?.key === key ? result : undefined;
  const data = current?.data;
  const pages = Math.max(1, Math.ceil((data?.total ?? 0) / (data?.pageSize ?? 24)));
  const filtersActive = Boolean(city.trim() || needs.length || days || status);
  const citySort = sort === "city" || sort === "city-desc";
  const updateNeed = (need: MedicinesNeed) => {
    setNeeds((currentNeeds) => currentNeeds.includes(need)
      ? currentNeeds.filter((item) => item !== need)
      : [...currentNeeds, need]);
    setPage(1);
  };
  const clearFilters = () => {
    setCity("");
    setNeeds([]);
    setDays("");
    setStatus("");
    setPage(1);
  };

  return (
    <section className="medicine-interest-panel" aria-label="Store interest responses">
      {data?.summary && <InterestOverview summary={data.summary} />}
      <div className="medicine-interest-toolbar">
        <div className="medicine-interest-search">
          <Search size={16} aria-hidden="true" />
          <input aria-label="Search city or area" value={city} maxLength={80} placeholder="Search city or area"
            onChange={(event) => { setCity(event.target.value); setPage(1); }} />
        </div>
        <details className="medicine-interest-filters">
          <summary>
            <ListFilter size={16} aria-hidden="true" />
            Categories{needs.length > 0 && <span>{needs.length}</span>}
            <ChevronDown size={14} aria-hidden="true" />
          </summary>
          <fieldset>
            <legend>Match any category</legend>
            {categories.map((category) => (
              <label key={category}>
                <input type="checkbox" checked={needs.includes(category)} onChange={() => updateNeed(category)} />
                {medicinesNeeds[category]}
              </label>
            ))}
          </fieldset>
        </details>
        <label className="v2-select-field">
          Registration date
          <V2Select value={days} onChange={(event) => { setDays(event.target.value); setPage(1); }}>
            <option value="">Any date</option>
            {medicinesInterestPeriods.map((period) => (
              <option key={period} value={period}>Last {period} days</option>
            ))}
          </V2Select>
        </label>
        <label className="v2-select-field">
          Interest status
          <V2Select value={status} onChange={(event) => { setStatus(event.target.value); setPage(1); }}>
            <option value="">All statuses</option>
            <option value="active">Active</option>
            <option value="withdrawn">Withdrawn</option>
            <option value="legacy">Legacy</option>
          </V2Select>
        </label>
        <button type="button" className="medicine-interest-refresh"
          onClick={() => setRefresh((value) => value + 1)}>
          <RefreshCw size={15} aria-hidden="true" /> Refresh
        </button>
      </div>
      <div className="medicine-interest-selection">
        <span role="status">{data ? `${data.total} ${data.total === 1 ? "response" : "responses"}` : current ? "Responses unavailable" : "Loading responses…"}</span>
        {needs.map((need) => (
          <button type="button" key={need} aria-label={`Remove ${medicinesNeeds[need]} filter`}
            onClick={() => updateNeed(need)}>
            {medicinesNeeds[need]} <X size={13} aria-hidden="true" />
          </button>
        ))}
        {filtersActive && <button type="button" className="medicine-interest-clear"
          onClick={clearFilters}>Clear filters</button>}
      </div>
      <div className="medicine-interest-table" aria-busy={!current}>
        <table aria-label="Store interests">
          <thead>
            <tr>
              <th scope="col">Patient</th>
              <th scope="col" aria-sort={citySort ? sort === "city" ? "ascending" : "descending" : undefined}>
                <button type="button" onClick={() => {
                  setSort(sort === "city" ? "city-desc" : "city"); setPage(1);
                }}>
                  City or area <SortIcon direction={citySort ? sort === "city" ? "up" : "down" : undefined} />
                </button>
              </th>
              <th scope="col">Interested in</th>
              <th scope="col">Status</th>
              <th scope="col">Registered</th>
              <th scope="col" aria-sort={citySort ? undefined : sort === "oldest" ? "ascending" : "descending"}>
                <button type="button" onClick={() => {
                  setSort(sort === "recent" ? "oldest" : "recent"); setPage(1);
                }}>
                  Updated <SortIcon direction={citySort ? undefined : sort === "oldest" ? "up" : "down"} />
                </button>
              </th>
            </tr>
          </thead>
          <tbody>
            {data?.entries.length ? data.entries.map((entry) => (
              <tr key={entry.patient_id}>
                <td>
                  <a href={`/patients/${entry.patient_id}`} dir="auto">{entry.patient?.name || "View patient"}</a>
                  {entry.patient?.phone && <small dir="ltr">{entry.patient.phone}</small>}
                </td>
                <td><span dir="auto">{entry.city}</span></td>
                <td><div className="medicine-interest-needs">
                  {(entry.store_categories ?? entry.needs).map((item) => <span key={item}>{medicinesNeeds[item] ?? item}</span>)}
                </div></td>
                <td>
                  <span className="store-interest-status" data-active={Boolean(entry.store_consented_at && !entry.store_withdrawn_at)}>
                    {entry.store_withdrawn_at ? "Withdrawn" : entry.store_consented_at ? "Active" : "Legacy"}
                  </span>
                  {entry.store_consented_at && <small>Consent {dateFormat.format(new Date(entry.store_consented_at))}</small>}
                </td>
                <td><time dateTime={entry.created_at}>{dateFormat.format(new Date(entry.created_at))}</time></td>
                <td><time dateTime={entry.updated_at}>{dateFormat.format(new Date(entry.updated_at))}</time></td>
              </tr>
            )) : (
              <tr><td colSpan={6} className="medicine-interest-empty">
                {current?.error ? <span role="alert">{current.error}</span>
                  : !current ? "Loading interests…"
                    : filtersActive ? "No responses match these filters." : "No patients have shared interest yet."}
              </td></tr>
            )}
          </tbody>
        </table>
      </div>
      {data && (pages > 1 || page > 1) && <div className="pagination medicine-interest-pagination">
        <span>Page {page} of {pages}</span>
        <button type="button" disabled={page <= 1} onClick={() => setPage(page - 1)}>Previous</button>
        <button type="button" disabled={page >= pages} onClick={() => setPage(page + 1)}>Next</button>
      </div>}
    </section>
  );
}

function SortIcon({ direction }: { direction?: "up" | "down" }) {
  const Icon = direction === "up" ? ArrowUp : direction === "down" ? ArrowDown : ArrowUpDown;
  return <Icon size={14} aria-hidden="true" />;
}

function InterestOverview({ summary }: { summary: StoreInterestSummary }) {
  return (
    <div className="store-interest-overview">
      <dl>
        <div><dt>Active customers</dt><dd>{summary.active}</dd></div>
        <div><dt>Consented in the last 7 days</dt><dd>{summary.recent}</dd></div>
      </dl>
      <details>
        <summary>Demand by category and location</summary>
        <div className="store-interest-breakdowns">
          <div>
            <h2>Categories</h2>
            <p>Customers can choose multiple categories.</p>
            <ul>
              {Object.entries(storeCategories).map(([id, label]) => (
                <li key={id}><span>{label}</span><b>{summary.categories[id as keyof typeof storeCategories] ?? 0}</b></li>
              ))}
            </ul>
          </div>
          <div>
            <h2>Top cities or areas</h2>
            {summary.cities.length ? <ul>
              {summary.cities.map(({ city, total }) => (
                <li key={city}><span dir="auto">{city}</span><b>{total}</b></li>
              ))}
            </ul> : <p>City demand will appear as customers register.</p>}
          </div>
        </div>
      </details>
    </div>
  );
}
