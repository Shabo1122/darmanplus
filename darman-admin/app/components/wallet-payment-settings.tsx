"use client";

import { useCallback, useEffect, useState, type FormEvent } from "react";
import Image from "next/image";
import { accountFieldLabels, paymentMethods, type PaymentAccount, type PaymentMethod } from "../wallet-payment-accounts";
import PaymentQrSettings from "./payment-qr-settings";
import V2Select from "./v2-select";

const endpoint = "/api/admin/wallet-payment-accounts";

async function fetchAccounts(token: string, signal?: AbortSignal): Promise<PaymentAccount[]> {
  const response = await fetch(endpoint, { signal, headers: { Authorization: `Bearer ${token}` } });
  const body = await response.json();
  if (!response.ok) throw new Error(body.error || "Could not load payment accounts.");
  return body.accounts;
}

export default function WalletPaymentSettings({ token }: { token: string }) {
  const [accounts, setAccounts] = useState<PaymentAccount[]>([]);
  const [selected, setSelected] = useState<PaymentMethod>("ubl");
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [notice, setNotice] = useState("");
  const [legacyOpen, setLegacyOpen] = useState(false);
  const account = accounts.find(row => row.code === selected);
  const method = paymentMethods[selected];

  const load = useCallback((signal?: AbortSignal) => {
    void fetchAccounts(token, signal).then(
      rows => {
        if (signal?.aborted) return;
        setAccounts(rows);
        setLoading(false);
      },
      (error: unknown) => {
        if (signal?.aborted) return;
        setAccounts([]);
        setNotice(error instanceof Error ? error.message : "Could not load payment accounts.");
        setLoading(false);
      },
    );
  }, [token]);

  useEffect(() => {
    const controller = new AbortController();
    load(controller.signal);
    return () => controller.abort();
  }, [load]);

  function reload() {
    setLoading(true);
    setNotice("");
    load();
  }

  async function save(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const body = new FormData(event.currentTarget);
    setSaving(true);
    setNotice("");
    try {
      const response = await fetch(endpoint, { method: "POST", headers: { Authorization: `Bearer ${token}` }, body });
      const result = await response.json();
      if (!response.ok) throw new Error(result.error || "Could not save the payment account.");
      setAccounts(rows => rows.map(row => row.code === result.account.code ? result.account : row));
      setNotice("Saved. Patients see the update the next time they open Add money.");
    } catch (error) {
      setNotice(error instanceof Error ? error.message : "Could not save the payment account.");
    } finally {
      setSaving(false);
    }
  }

  return (
    <section className="payment-qr-page">
      <section className="payment-qr-intro">
        <p>Manage the account details and logos patients see in Add money.</p>
      </section>
      <label className="wallet-payment-field v2-select-field">
        Payment provider
        <V2Select value={selected} disabled={loading || saving} onChange={event => {
          setSelected(event.target.value as PaymentMethod);
          setNotice("");
        }}>
          {(Object.keys(paymentMethods) as PaymentMethod[]).map(code => (
            <option key={code} value={code}>{paymentMethods[code].country} · {paymentMethods[code].title}</option>
          ))}
        </V2Select>
      </label>
      {account && (
        <form key={`${account.code}:${account.updated_at}`} className="payment-qr-panel" onSubmit={save}>
          <div className="payment-qr-preview">
            {account.logo_url ? (
              <Image unoptimized src={account.logo_url} alt={`${method.title} logo`} width={200} height={200} />
            ) : <p>Default app logo</p>}
          </div>
          <fieldset className="wallet-payment-controls" disabled={loading || saving}>
            <legend>{method.title}</legend>
            <input type="hidden" name="code" value={account.code} />
            <input type="hidden" name="updated_at" value={account.updated_at} />
            <label className="wallet-payment-field">
              Account holder
              <input name="holder" defaultValue={account.holder} maxLength={120} />
            </label>
            {selected === "mehr_iran" && (
              <label className="wallet-payment-field">
                Account holder in Persian
                <input name="holder_fa" defaultValue={account.holder_fa} dir="rtl" maxLength={120} />
              </label>
            )}
            {method.fields.map(field => (
              <label key={field} className="wallet-payment-field">
                {accountFieldLabels[field]}
                <input name={field} defaultValue={account[field]} dir="ltr" maxLength={32}
                  inputMode={field === "iban" || field === "sheba" ? "text" : "numeric"} />
              </label>
            ))}
            <label className="payment-qr-file">
              Upload logo
              <input className="wallet-payment-file" name="logo" type="file" accept="image/png,image/jpeg,image/webp" />
            </label>
            {account.logo_url && <label><input type="checkbox" name="remove_logo" /> Restore the default logo</label>}
            <label><input type="checkbox" name="enabled" defaultChecked={account.enabled} /> Show in patient Wallet</label>
            {selected === "mehr_iran" && <small>Iran must also be enabled in the payment service.</small>}
            <div className="payment-qr-actions">
              <button type="button" onClick={reload}>Reload</button>
              <button className="blue" type="submit">{saving ? "Saving…" : "Save account"}</button>
            </div>
          </fieldset>
        </form>
      )}
      {loading && <p role="status">Loading payment accounts…</p>}
      {notice && <p className="payment-qr-notice" role="status">{notice}</p>}
      {!loading && !account && <button onClick={reload}>Reload</button>}
      <details onToggle={event => setLegacyOpen(event.currentTarget.open)}>
        <summary>JazzCash QR for older app versions</summary>
        {legacyOpen && <PaymentQrSettings token={token} />}
      </details>
    </section>
  );
}
