import type { SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.39.0"

const headers = {
  "Content-Type": "application/json",
  "Cache-Control": "private, no-store",
  "Vary": "Authorization",
}
const PLAY_REVIEW_DOCTOR_ID = "9b9dd1ed-c6a2-459a-9035-a209f350c0b8"
const PLAY_REVIEW_PATIENT_ID = "364705c0-2319-468d-8871-d17bb2a33c25"
const PAGE_SIZE = 100
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers })

async function readPages<T, E>(
  load: (from: number, to: number) => PromiseLike<{ data: T[] | null; error: E | null }>,
) {
  const rows: T[] = []
  for (let from = 0; ; from += PAGE_SIZE) {
    const { data, error } = await load(from, from + PAGE_SIZE - 1)
    if (error) return { data: null, error }
    const page = data ?? []
    rows.push(...page)
    if (page.length < PAGE_SIZE) return { data: rows, error: null }
  }
}

export function publicDoctorCatalogue(getAdmin: () => SupabaseClient | null) {
  return async (request: Request): Promise<Response> => {
    if (request.method !== "POST") return json({ error: "method_not_allowed" }, 405)

    let body: unknown
    try { body = await request.json() } catch { return json({ error: "invalid_json" }, 400) }
    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return json({ error: "invalid_json" }, 400)
    }
    const filters = body as Record<string, unknown>
    const value = filters.specialization
    const specialization = typeof value === "string" ? value.trim() : ""
    if (specialization.length > 100) {
      return json({ error: "invalid_specialization" }, 400)
    }
    const doctorId = filters.doctor_id
    if (doctorId !== undefined && (typeof doctorId !== "string" ||
      !/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(doctorId))) {
      return json({ error: "invalid_doctor_id" }, 400)
    }

    const admin = getAdmin()
    if (!admin) return json({ error: "server_misconfigured" }, 500)

    let requesterId = ""
    const authorization = request.headers.get("Authorization")
    const accessToken = authorization?.replace(/^Bearer\s+/i, "").trim()
    if (accessToken) {
      const { data: { user } } = await admin.auth.getUser(accessToken)
      requesterId = user?.id ?? ""
    }

    const audience = admin
      .from("doctor_catalogue_audience")
      .select("doctor_id, patient_id")
      .order("doctor_id")
      .order("patient_id")
    const { data: audienceRows, error: audienceError } = await readPages(
      (from, to) => audience.range(from, to),
    )

    // Fail closed: a missing/broken access list must never make a restricted
    // doctor visible to the public catalogue.
    if (audienceError) {
      console.error("[public-doctors] audience query failed", audienceError.message)
      return json({ error: "doctor_catalogue_failed" }, 500)
    }

    const restrictedDoctorIds = new Set(
      (audienceRows ?? []).map((row) => String(row.doctor_id)),
    )
    const allowedRestrictedDoctorIds = new Set(
      (audienceRows ?? [])
        .filter((row) => String(row.patient_id) === requesterId)
        .map((row) => String(row.doctor_id)),
    )

    let query = admin
      .from("users")
      .select(`
        uid,
        name,
        role,
        profile_image,
        is_profile_completed,
        gender,
        title,
        specialization,
        qualification,
        experience_years,
        consultation_fee,
        bio,
        intro_video_url,
        is_doctor_verified,
        is_available,
        doctor_rating,
        doctor_review_count,
        doctor_completed_consultation_count
      `)
      .eq("role", "doctor")
      .eq("is_doctor_verified", true)
      .eq("is_profile_completed", true)
      // Keep unavailable doctors discoverable, but always place currently
      // available doctors first. Rating decides the order inside each group.
      .order("is_available", { ascending: false, nullsFirst: false })
      .order("doctor_rating", { ascending: false, nullsFirst: false })
      .order("doctor_review_count", { ascending: false, nullsFirst: false })
      .order("uid")

    if (requesterId === PLAY_REVIEW_PATIENT_ID) {
      query = query.eq("uid", PLAY_REVIEW_DOCTOR_ID)
    } else {
      query = query.neq("uid", PLAY_REVIEW_DOCTOR_ID)
    }
    if (specialization) query = query.eq("specialization", specialization)
    if (typeof doctorId === "string") query = query.eq("uid", doctorId)
    const { data, error } = await readPages((from, to) => query.range(from, to))

    if (error) {
      console.error("[public-doctors] query failed", error.message)
      return json({ error: "doctor_catalogue_failed" }, 500)
    }

    const visibleDoctors = (data ?? []).filter((doctor) => {
      const doctorId = String(doctor.uid)
      return !restrictedDoctorIds.has(doctorId) ||
        allowedRestrictedDoctorIds.has(doctorId)
    })

    if (typeof doctorId === "string") {
      return json({ doctors: visibleDoctors.map((doctor) => ({
        uid: doctor.uid,
        name: doctor.name,
        role: doctor.role,
        is_available: doctor.is_available,
        consultation_fee: doctor.consultation_fee,
      })) })
    }

    if (visibleDoctors.length === 0) return json({ doctors: visibleDoctors })

    // Enrich only the rows that passed the existing catalogue and audience rules.
    const languagesByDoctor = new Map<string, string[]>()
    const namesByDoctor = new Map<string, string>()
    let languagesAvailable = true
    for (let start = 0; start < visibleDoctors.length; start += PAGE_SIZE) {
      const ids = visibleDoctors.slice(start, start + PAGE_SIZE).map((doctor) => String(doctor.uid))
      const { data: names, error: nameError } = await admin
        .from("users")
        .select("uid, name_fa")
        .in("uid", ids)
      if (nameError && nameError.code !== "42703" && nameError.code !== "PGRST204") {
        console.error("[public-doctors] Persian name query failed", nameError.code)
      }
      for (const row of names ?? []) {
        const localized = typeof row.name_fa === "string" ? row.name_fa.trim() : ""
        if (localized) namesByDoctor.set(String(row.uid), localized)
      }

      const { data: preferences, error: languageError } = await admin
        .from("doctor_spoken_language_preferences")
        .select("doctor_id, language_codes")
        .in("doctor_id", ids)
      if (languageError) {
        // An older deployment may not expose the additive preferences table yet.
        if (languageError.code !== "42P01" && languageError.code !== "PGRST205") {
          console.error("[public-doctors] language query failed", languageError.code)
        }
        languagesAvailable = false
        continue
      }
      for (const id of ids) languagesByDoctor.set(id, [])
      for (const row of preferences ?? []) {
        languagesByDoctor.set(String(row.doctor_id), row.language_codes)
      }
    }

    return json({
      doctors: visibleDoctors.map((doctor) => ({
        ...doctor,
        name_fa: namesByDoctor.get(String(doctor.uid)) ?? null,
        ...(languagesAvailable
          ? { spoken_language_codes: languagesByDoctor.get(String(doctor.uid)) }
          : {}),
      })),
    })
  }
}
