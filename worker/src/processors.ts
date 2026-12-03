import type { SupabaseClient } from '@supabase/supabase-js'
import { getMailProvider } from './mail'

type Job = { id: string; type: string; payload: any }

async function getBooking(supabase: SupabaseClient, bookingId: string) {
  const { data, error } = await supabase
    .from('bookings')
    .select('*, profiles:profiles(email,full_name), flight:flights(*, airline:airlines(name), origin:airports!flights_origin_airport_id_fkey(code,city,name), destination:airports!flights_destination_airport_id_fkey(code,city,name)), tickets(*), booking_passengers(*)')
    .eq('id', bookingId)
    .single()
  if (error) throw error
  return data as any
}

async function sendConfirmationEmail(supabase: SupabaseClient, payload: any) {
  const booking = await getBooking(supabase, payload.booking_id)
  const to = booking.contact_email || booking.profiles?.email
  if (!to) throw new Error('Reserva sin correo de contacto')
  const flight = booking.flight
  const route = `${flight?.origin?.code} → ${flight?.destination?.code}`
  const subject = `Confirmación de reserva ${booking.booking_code}`
  const text = `Hola ${booking.profiles?.full_name || ''},\n\nTu reserva ${booking.booking_code} fue confirmada.\nVuelo: ${flight?.airline?.name || ''} ${flight?.flight_number || ''}\nRuta: ${route}\nSalida: ${new Date(flight?.departure_at).toLocaleString()}\nTotal: ${booking.currency} ${booking.total_amount}\n\nGracias por volar con AeroPerú.`
  const html = `<div style="font-family:Arial,sans-serif;line-height:1.5"><h2>Reserva confirmada</h2><p>Hola ${booking.profiles?.full_name || 'cliente'},</p><p>Tu reserva <b>${booking.booking_code}</b> fue confirmada.</p><ul><li><b>Vuelo:</b> ${flight?.airline?.name || ''} ${flight?.flight_number || ''}</li><li><b>Ruta:</b> ${route}</li><li><b>Salida:</b> ${new Date(flight?.departure_at).toLocaleString()}</li><li><b>Total:</b> ${booking.currency} ${booking.total_amount}</li></ul><p>Gracias por volar con AeroPerú.</p></div>`
  await getMailProvider().send({ to, subject, text, html })
}

async function generateTicketPdf(supabase: SupabaseClient, payload: any) {
  // El PDF se genera on-demand en el frontend; aquí registramos la emisión.
  const { error } = await supabase.from('notifications').insert({
    user_id: payload.user_id ?? (await getBooking(supabase, payload.booking_id)).user_id,
    type: 'system',
    title: 'Boleto disponible',
    body: 'Tu boleto electrónico está listo para descargar.',
    data: { booking_id: payload.booking_id, ticket_id: payload.ticket_id },
  })
  if (error) throw error
}

async function flightReminder(supabase: SupabaseClient, payload: any) {
  const booking = await getBooking(supabase, payload.booking_id)
  if (!['paid', 'checked_in'].includes(booking.status)) return
  const { error } = await supabase.from('notifications').insert({
    user_id: booking.user_id,
    type: 'flight_reminder',
    title: 'Recordatorio de vuelo',
    body: `Tu vuelo ${booking.flight?.flight_number || ''} sale el ${new Date(booking.flight?.departure_at).toLocaleString()}.`,
    data: { booking_id: booking.id, flight_id: booking.flight_id },
  })
  if (error) throw error
}

async function processRefund(supabase: SupabaseClient, payload: any) {
  const booking = await getBooking(supabase, payload.booking_id)
  const to = booking.contact_email || booking.profiles?.email
  if (to) {
    await getMailProvider().send({
      to,
      subject: `Reembolso procesado ${booking.booking_code}`,
      text: `Tu reembolso para la reserva ${booking.booking_code} fue procesado. Monto: ${booking.currency} ${payload.amount ?? booking.total_amount}.`,
      html: `<p>Tu reembolso para la reserva <b>${booking.booking_code}</b> fue procesado.</p><p>Monto: <b>${booking.currency} ${payload.amount ?? booking.total_amount}</b></p>`,
    })
  }
  const { error } = await supabase.from('notifications').insert({
    user_id: booking.user_id,
    type: 'refund_processed',
    title: 'Reembolso procesado',
    body: `Se procesó el reembolso de ${booking.currency} ${payload.amount ?? booking.total_amount} para ${booking.booking_code}.`,
    data: { booking_id: booking.id, amount: payload.amount, reason: payload.reason },
  })
  if (error) throw error
}

async function expireBooking(supabase: SupabaseClient, payload: any) {
  if (payload?.booking_id) {
    const { data } = await supabase.from('bookings').select('id,status,expires_at').eq('id', payload.booking_id).maybeSingle()
    if (!data || data.status !== 'pending') return
    if (data.expires_at && new Date(data.expires_at) > new Date()) return
  }
  const { error } = await supabase.rpc('expire_pending_bookings')
  if (error) throw error
}

export async function processJob(supabase: SupabaseClient, job: Job) {
  switch (job.type) {
    case 'send_confirmation_email':
      return sendConfirmationEmail(supabase, job.payload)
    case 'generate_ticket_pdf':
      return generateTicketPdf(supabase, job.payload)
    case 'flight_reminder_24h':
      return flightReminder(supabase, job.payload)
    case 'process_refund':
      return processRefund(supabase, job.payload)
    case 'expire_booking':
      return expireBooking(supabase, job.payload)
    default:
      throw new Error(`Tipo de trabajo no soportado: ${job.type}`)
  }
}
