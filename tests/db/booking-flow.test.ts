import { beforeAll, describe, expect, it } from 'vitest'
import { createClient } from '@supabase/supabase-js'
import 'dotenv/config'

const url = process.env.VITE_SUPABASE_URL
const anon = process.env.VITE_SUPABASE_ANON_KEY
const service = process.env.SUPABASE_SERVICE_ROLE_KEY
const email = process.env.TEST_USER_EMAIL
const password = process.env.TEST_USER_PASSWORD

const canRun = Boolean(url && anon && service && email && password)

describe.skipIf(!canRun)('booking flow (db)', () => {
  const user = createClient(url!, anon!, { auth: { persistSession: false, autoRefreshToken: false } })
  const admin = createClient(url!, service!, { auth: { persistSession: false, autoRefreshToken: false } })
  let userId = ''
  let flightId = ''
  let seatIds: string[] = []

  beforeAll(async () => {
    const { data, error } = await user.auth.signInWithPassword({ email: email!, password: password! })
    if (error) throw error
    userId = data.user!.id
    const { data: flight } = await admin.from('flights').select('id').eq('status', 'scheduled').gte('departure_at', new Date().toISOString()).limit(1).single()
    flightId = flight!.id
    const { data: seats } = await admin.from('seats').select('id').eq('flight_id', flightId).eq('is_available', true).eq('seat_class', 'economy').limit(1)
    seatIds = (seats || []).map((s) => s.id)
  })

  it('creates and pays a booking', async () => {
    const bookingRes = await user.rpc('create_booking_atomic', {
      p_user_id: userId,
      p_flight_id: flightId,
      p_return_flight_id: null,
      p_seat_ids: seatIds,
      p_return_seat_ids: [],
      p_passengers: [{ first_name: 'Test', last_name: 'User', document_type: 'DNI', document_number: '99999999', birth_date: '1990-01-01', nationality: 'PE' }],
      p_contact_email: email,
      p_contact_phone: null,
      p_coupon_code: null,
      p_baggage: [],
    })
    expect(bookingRes.error).toBeNull()
    const booking = bookingRes.data as any
    expect(booking.status).toBe('pending')

    const payRes = await user.rpc('process_payment_simulated', {
      p_booking_id: booking.booking_id,
      p_user_id: userId,
      p_idempotency_key: `test-${booking.booking_id}`,
      p_card_last4: '4242',
      p_card_brand: 'VISA',
      p_simulate_fail: false,
    })
    expect(payRes.error).toBeNull()
    expect((payRes.data as any).status).toBe('paid')
  })
})
