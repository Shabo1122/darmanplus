import assert from 'node:assert/strict'
import test from 'node:test'
import { publicDoctorCatalogue } from '../../supabase/functions/public-doctors/catalogue.ts'

const doctor = (uid, values = {}) => ({
  uid, role: 'doctor', is_profile_completed: true, is_doctor_verified: true,
  is_available: true, specialization: 'Cardiologist', name: uid,
  phone: 'private fixture', doctor_documents: ['private fixture'], ...values,
})

function fixture({ missingSchema = false, brokenAudience = false, extraDoctors = [], extraAudience = [] } = {}) {
  const rows = {
    users: [doctor('public', { name_fa: 'دکتر نمونه' }), doctor('restricted', { name_fa: 'پزشک خصوصی' }), doctor('unverified', { is_doctor_verified: false }),
      doctor('undecided'), doctor('non-doctor', { role: 'patient' }), ...extraDoctors],
    doctor_catalogue_audience: [{ doctor_id: 'restricted', patient_id: 'allowed-patient' }, ...extraAudience],
    doctor_spoken_language_preferences: [
      { doctor_id: 'public', language_codes: ['en', 'fa'], source: 'doctor_selected' },
      { doctor_id: 'restricted', language_codes: ['en', 'ur', 'bal'], source: 'initial_default' },
    ],
  }
  const requestedPreferences = []
  const requestedNames = []
  return {
    requestedPreferences,
    requestedNames,
    admin: {
      auth: { getUser: async token => ({ data: { user: token === 'allowed' ? { id: 'allowed-patient' } : null } }) },
      from(table) {
        const filters = []
        let columns
        let start = 0
        let end
        const query = {
          select(value) { columns = value.split(',').map(name => name.trim()).filter(Boolean); return query },
          eq(key, value) { filters.push(row => row[key] === value); return query },
          neq(key, value) { filters.push(row => row[key] !== value); return query },
          in(key, values) {
            if (table === 'doctor_spoken_language_preferences') requestedPreferences.push(values)
            else {
              assert.equal(table, 'users')
              assert.equal(key, 'uid')
              requestedNames.push(values)
            }
            filters.push(row => values.includes(row[key])); return query
          },
          order() { return query },
          range(from, to) { start = from; end = to + 1; return query },
          then(resolve) {
            if (table === 'doctor_catalogue_audience' && brokenAudience) {
              return resolve({ error: { message: 'isolated test' } })
            }
            if (table === 'users' && columns.includes('name_fa') && missingSchema) {
              return resolve({ error: { code: '42703' } })
            }
            if (table === 'doctor_spoken_language_preferences' && missingSchema) {
              return resolve({ error: { code: 'PGRST205' } })
            }
            return resolve({ data: rows[table].filter(row => filters.every(check => check(row)))
              .slice(start, end)
              .map(row => Object.fromEntries(columns.filter(key => key in row).map(key => [key, row[key]]))) })
          },
        }
        return query
      },
    },
  }
}

async function fetchDirectory(setup, body = {}, token) {
  return publicDoctorCatalogue(() => setup.admin)(new Request('https://fixture.invalid/public-doctors', {
    method: 'POST', body: JSON.stringify(body),
    headers: token ? { Authorization: `Bearer ${token}` } : {},
  }))
}

test('projects explicit languages and requests preferences only for visible doctors', async () => {
  const setup = fixture()
  const response = await fetchDirectory(setup, { specialization: 'Cardiologist' })
  assert.equal(response.status, 200)
  const { doctors } = await response.json()
  assert.deepEqual(doctors.map(doc => doc.uid), ['public', 'undecided'])
  assert.deepEqual(doctors.map(doc => doc.spoken_language_codes), [['en', 'fa'], []])
  assert.deepEqual(setup.requestedPreferences, [['public', 'undecided']])
  assert.deepEqual(setup.requestedNames, [['public', 'undecided']])
  assert.deepEqual(doctors.map(doc => doc.name_fa), ['دکتر نمونه', null])
  for (const doctor of doctors) {
    assert.equal('phone' in doctor || 'doctor_documents' in doctor || 'source' in doctor || 'patient_id' in doctor, false)
  }
})

test('entitled audience sees stored defaults, without inferred Persian', async () => {
  const { doctors } = await (await fetchDirectory(fixture(), {}, 'allowed')).json()
  assert.deepEqual(doctors.find(doc => doc.uid === 'restricted').spoken_language_codes, ['en', 'ur', 'bal'])
})

test('single-doctor lookup honors the same directory audience and never serves cached private results', async () => {
  const doctorId = '00000000-0000-4000-8000-000000000001'
  const setup = fixture({
    extraDoctors: [doctor(doctorId, { consultation_fee: 500 })],
    extraAudience: [{ doctor_id: doctorId, patient_id: 'allowed-patient' }],
  })
  const lookup = { doctor_id: doctorId }
  assert.deepEqual((await (await fetchDirectory(setup, lookup)).json()).doctors, [])
  const response = await fetchDirectory(setup, lookup, 'allowed')
  assert.equal(response.headers.get('Cache-Control'), 'private, no-store')
  assert.equal(response.headers.get('Vary'), 'Authorization')
  assert.deepEqual((await response.json()).doctors, [{
    uid: doctorId, name: doctorId, role: 'doctor', is_available: true, consultation_fee: 500,
  }])
  assert.deepEqual(setup.requestedNames, [])
  assert.deepEqual(setup.requestedPreferences, [])
  assert.equal((await fetchDirectory(setup, { doctor_id: 'invalid' })).status, 400)
})

test('later catalogue pages can contribute new specialties without exposing restricted doctors', async () => {
  const extraDoctors = Array.from({ length: 105 }, (_, index) => doctor(`extra-${index}`))
  extraDoctors.push(doctor('last', { specialization: 'Radiologist' }))
  const setup = fixture({ extraDoctors })
  const { doctors } = await (await fetchDirectory(setup)).json()
  assert.equal(doctors.length, 108)
  assert.equal(doctors.at(-1).specialization, 'Radiologist')
  assert.equal(doctors.some(doc => doc.uid === 'restricted'), false)
  assert.deepEqual(setup.requestedPreferences.map(ids => ids.length), [100, 8])
  assert.deepEqual(doctors.at(-1).spoken_language_codes, [])
})

test('supports the earlier schema and fails closed when audience rules are unavailable', async () => {
  const { doctors } = await (await fetchDirectory(fixture({ missingSchema: true }))).json()
  assert.ok(doctors.every(doctor => !('spoken_language_codes' in doctor)))
  assert.ok(doctors.every(doctor => doctor.name_fa === null))
  const broken = fixture({ brokenAudience: true })
  assert.equal((await fetchDirectory(broken)).status, 500)
  assert.deepEqual(broken.requestedPreferences, [])
  assert.deepEqual(broken.requestedNames, [])
  assert.equal((await fetchDirectory(fixture(), null)).status, 400)
})
