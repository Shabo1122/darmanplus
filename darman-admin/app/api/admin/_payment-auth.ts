import { createClient } from "@supabase/supabase-js";

const admins = new Set((process.env.DARMAN_ADMIN_EMAILS ?? "").split(",")
  .map(email => email.trim().toLowerCase()).filter(Boolean));

export async function authorizePaymentAdmin(request: Request) {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const service = process.env.SUPABASE_SERVICE_ROLE_KEY;
  const token = request.headers.get("authorization")?.match(/^Bearer\s+(\S+)$/i)?.[1];
  if (!url || !service || !token) return null;
  const client = createClient(url, service, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await client.auth.getUser(token);
  return !error && data.user?.email && admins.has(data.user.email.toLowerCase()) ? client : null;
}
