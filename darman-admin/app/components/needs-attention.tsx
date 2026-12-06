"use client";

import { useEffect, useState } from "react";
import Link from "next/link";
import { attentionPageSize, type AttentionFilter, type AttentionQueue } from "../needs-attention";
import { BadgeCheck, CalendarClock, ChevronRight, RefreshCw, WalletCards } from "./material-icons";

const filters = [
  { value: "all", label: "All" },
  { value: "verification", label: "Verification" },
  { value: "consultations", label: "Consultations" },
  { value: "wallet", label: "Wallet reviews" },
] as const;
const icons = { verification: BadgeCheck, consultations: CalendarClock, wallet: WalletCards };
const day = new Intl.DateTimeFormat("en-PK", { day: "numeric", month: "short", year: "numeric", timeZone: "Asia/Karachi" });
const time = new Intl.DateTimeFormat("en-PK", { hour: "numeric", minute: "2-digit", timeZone: "Asia/Karachi" });

export default function NeedsAttention({ token }: { token: string }) {
  const [filter, setFilter] = useState<AttentionFilter>("all");
  const [page, setPage] = useState(1);
  const [refresh, setRefresh] = useState(0);
  const url = `/api/admin/needs-attention?filter=${filter}&page=${page}`;
  const [result, setResult] = useState<{ url: string; refresh: number; queue?: AttentionQueue }>();
  const [counts, setCounts] = useState<AttentionQueue["counts"]>();
  const current = result?.url === url && result.refresh === refresh ? result : undefined;
  const queue = current?.queue;

  useEffect(() => {
    const controller = new AbortController();
    void (async () => {
      try {
        const response = await fetch(url, {
          headers: { Authorization: `Bearer ${token}` },
          cache: "no-store",
          signal: controller.signal,
        });
        if (!response.ok) throw new Error("Queue unavailable");
        const queue: AttentionQueue = await response.json();
        if (controller.signal.aborted) return;
        setCounts(queue.counts);
        setResult({ url, refresh, queue });
      } catch {
        if (!controller.signal.aborted) setResult({ url, refresh });
      }
    })();
    return () => controller.abort();
  }, [url, token, refresh]);

  return (
    <section className="panel attention-panel" aria-labelledby="attention-heading">
      <header className="attention-header">
        <h2 id="attention-heading">Needs attention</h2>
        <button type="button" className="workspace-secondary attention-refresh" onClick={() => setRefresh(value => value + 1)}>
          <RefreshCw aria-hidden="true" /> Refresh
        </button>
      </header>
      <div className="attention-filters" role="group" aria-label="Filter attention queue">
        {filters.map(({ value, label }) => (
          <button key={value} type="button" aria-pressed={filter === value} onClick={() => { setFilter(value); setPage(1); }}>
            {label}{counts && <span>{counts[value]}</span>}
          </button>
        ))}
      </div>
      <div aria-busy={!current}>
        {!current && <p className="attention-message" role="status">Loading attention queue…</p>}
        {current && !queue && <p className="attention-message" role="status">The attention queue could not load. Select Refresh to try again.</p>}
        {queue && !queue.items.length && (
          <p className="attention-message" role="status">{queue.counts[filter] ? "This page has cleared. Go to the previous page to see remaining records." : "No records need attention in this view."}</p>
        )}
        {!!queue?.items.length && (
          <ul className="attention-list">
            {queue.items.map(item => {
              const Icon = icons[item.category];
              const calendarDate = item.when.length === 10;
              return (
                <li key={item.id}>
                  <Link href={item.href} prefetch={false} className="attention-record">
                    <span className="attention-icon"><Icon aria-hidden="true" /></span>
                    <span className="attention-record-text"><strong>{item.title}</strong><span>{item.detail}</span></span>
                    {item.when && <time dateTime={item.when}>{item.dateLabel} {day.format(new Date(item.when))}{calendarDate ? "" : `, ${time.format(new Date(item.when))}`}</time>}
                    <ChevronRight className="attention-chevron" aria-hidden="true" />
                  </Link>
                </li>
              );
            })}
          </ul>
        )}
        {queue && (page > 1 || queue.hasMore) && (
          <footer className="attention-footer">
            <span>{queue.items.length ? `${(page - 1) * attentionPageSize + 1}–${(page - 1) * attentionPageSize + queue.items.length} of ${queue.counts[filter]}` : `Page ${page}`}</span>
            <button type="button" className="workspace-secondary" disabled={page === 1} onClick={() => setPage(value => value - 1)}>Previous</button>
            <button type="button" className="workspace-secondary" disabled={!queue.hasMore} onClick={() => setPage(value => value + 1)}>Next</button>
          </footer>
        )}
      </div>
    </section>
  );
}
