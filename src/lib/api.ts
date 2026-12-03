import { supabase } from './supabase'

export async function searchFlights(params: any) {
  const { data, error } = await supabase.rpc('search_flights', {
    p_origin: params.origin, p_destination: params.destination, p_date: params.date,
    p_passengers: Number(params.passengers || 1), p_seat_class: params.seatClass || 'economy',
    p_max_price: params.maxPrice ? Number(params.maxPrice) : null,
    p_airline_id: params.airlineId || null, p_sort: params.sort || 'price_asc',
    p_limit: params.limit || 20, p_offset: params.offset || 0,
  })
  if (error) throw error
  return data || []
}

export async function getFlightById(id: string) {
  const { data, error } = await supabase.from('flights').select('*, airline:airlines(*), origin:airports!flights_origin_airport_id_fkey(*), destination:airports!flights_destination_airport_id_fkey(*)').eq('id', id).single()
  if (error) throw error
  return data
}

export async function getSeats(flightId: string) {
  const { data, error } = await supabase.from('seats').select('*').eq('flight_id', flightId).order('seat_number')
  if (error) throw error
  return data || []
}

export async function createBooking(payload: any) {
  const { data, error } = await supabase.rpc('create_booking_atomic', payload)
  if (error) throw error
  return data
}

export async function processPayment(payload: any) {
  const { data, error } = await supabase.rpc('process_payment_simulated', payload)
  if (error) throw error
  return data
}

export async function cancelBooking(bookingId: string, userId: string, reason='Cancelado por usuario') {
  const { data, error } = await supabase.rpc('cancel_booking', { p_booking_id: bookingId, p_user_id: userId, p_reason: reason })
  if (error) throw error
  return data
}

export async function checkinBooking(bookingId: string, userId: string) {
  const { data, error } = await supabase.rpc('checkin_booking', { p_booking_id: bookingId, p_user_id: userId })
  if (error) throw error
  return data
}
