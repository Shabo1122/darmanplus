import { randomUUID } from "node:crypto";
import { NextResponse } from "next/server";
import { paymentMethods, type PaymentAccount, type PaymentMethod } from "../../../wallet-payment-accounts";
import { authorizePaymentAdmin } from "../_payment-auth";

const table = "wallet_payment_accounts";
const bucket = "wallet-payment-logos";
const columns = "code,holder,holder_fa,iban,account_number,card_number,sheba,enabled,updated_at,logo_path";

type AdminClient = NonNullable<Awaited<ReturnType<typeof authorizePaymentAdmin>>>;
type StoredAccount = Omit<PaymentAccount, "logo_url"> & { logo_path: string | null };

function json(data: unknown, status = 200) {
  return NextResponse.json(data, { status, headers: { "Cache-Control": "no-store" } });
}

async function withLogo(client: AdminClient, { logo_path, ...account }: StoredAccount) {
  const logo = logo_path ? await client.storage.from(bucket).createSignedUrl(logo_path, 600) : null;
  return { ...account, logo_url: logo?.data?.signedUrl ?? null };
}

export async function GET(request: Request) {
  const client = await authorizePaymentAdmin(request);
  if (!client) return json({ error: "Unauthorized" }, 403);
  const { data, error } = await client.from(table).select(columns);
  if (error) return json({ error: "Could not load payment accounts." }, 503);
  return json({ accounts: await Promise.all(data.map(row => withLogo(client, row as StoredAccount))) });
}

export async function POST(request: Request) {
  const client = await authorizePaymentAdmin(request);
  if (!client) return json({ error: "Unauthorized" }, 403);
  const form = await request.formData().catch(() => null);
  const code = form?.get("code");
  if (!form || typeof code !== "string" || !Object.hasOwn(paymentMethods, code)) {
    return json({ error: "Choose a payment account." }, 422);
  }
  const field = (key: string) => {
    const value = form.get(key);
    return typeof value === "string" ? value.trim() : "";
  };
  const version = field("updated_at");
  if (!version || !Number.isFinite(Date.parse(version))) {
    return json({ error: "Reload this account and try again." }, 422);
  }
  const { data: previous, error: lookupError } = await client.from(table)
    .select("logo_path").eq("code", code).eq("updated_at", version).maybeSingle();
  if (lookupError) return json({ error: "Could not load the payment account." }, 503);
  if (!previous) return json({ error: "This account was edited. Reload it before saving." }, 409);

  const identifiers = Object.fromEntries(paymentMethods[code as PaymentMethod].fields.map(key => [
    key, field(key).replace(/\s/g, "").toUpperCase(),
  ]));
  const file = form.get("logo");
  const storage = client.storage.from(bucket);
  let uploaded: string | null = null;
  if (file instanceof File && file.size) {
    if (file.size > 1048576) return json({ error: "Choose a logo up to 1 MB." }, 422);
    const bytes = Buffer.from(await file.arrayBuffer());
    const format = detectImage(bytes);
    if (!format) return json({ error: "Choose a PNG, JPG, or WebP logo." }, 422);
    uploaded = `${code}/${randomUUID()}.${format.extension}`;
    const { error } = await storage.upload(uploaded, bytes, {
      contentType: format.mime, upsert: false, cacheControl: "600",
    });
    if (error) return json({ error: "The logo could not be uploaded." }, 503);
  }

  const { data, error } = await client.from(table).update({
    ...identifiers,
    holder: field("holder"),
    holder_fa: field("holder_fa"),
    logo_path: uploaded ?? (field("remove_logo") === "on" ? null : previous.logo_path),
    enabled: field("enabled") === "on",
    updated_at: new Date().toISOString(),
  }).eq("code", code).eq("updated_at", version).select(columns).maybeSingle();
  if (error || !data) {
    if (uploaded && (!error || error.code === "23514")) await storage.remove([uploaded]);
    if (!error) return json({ error: "This account was edited. Reload it before saving." }, 409);
    return error.code === "23514"
      ? json({ error: "Check the account details and fill in every required field before enabling it." }, 422)
      : json({ error: "The account could not be saved." }, 503);
  }
  if (previous.logo_path && previous.logo_path !== data.logo_path) {
    await storage.remove([previous.logo_path]);
  }
  return json({ account: await withLogo(client, data as StoredAccount) });
}

function detectImage(bytes: Buffer) {
  if (bytes.subarray(0, 8).equals(Buffer.from("89504e470d0a1a0a", "hex"))) {
    return { extension: "png", mime: "image/png" };
  }
  if (bytes.subarray(0, 3).equals(Buffer.from("ffd8ff", "hex"))) {
    return { extension: "jpg", mime: "image/jpeg" };
  }
  if (bytes.toString("ascii", 0, 4) === "RIFF" && bytes.toString("ascii", 8, 12) === "WEBP") {
    return { extension: "webp", mime: "image/webp" };
  }
  return null;
}
