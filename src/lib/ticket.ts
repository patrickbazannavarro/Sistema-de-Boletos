import QRCode from 'qrcode'
import jsPDF from 'jspdf'
import { formatCurrency } from './utils'

export async function downloadTicketPdf(booking: any) {
  const ticket = booking.tickets?.[0]
  const qrData = ticket?.qr_code || booking.booking_code
  const qr = await QRCode.toDataURL(qrData, { margin: 1, width: 256 })
  const doc = new jsPDF()
  doc.setFillColor(14, 116, 144)
  doc.rect(0, 0, 210, 28, 'F')
  doc.setTextColor(255,255,255)
  doc.setFontSize(20)
  doc.text('AeroPer? - Boleto electrónico', 14, 18)
  doc.setTextColor(20,20,20)
  doc.setFontSize(12)
  let y = 42
  const line = (label:string, value:string) => { doc.setFont('helvetica','bold'); doc.text(label,14,y); doc.setFont('helvetica','normal'); doc.text(value,70,y); y+=8 }
  line('código reserva:', booking.booking_code)
  line('Ticket:', ticket?.ticket_number || '-')
  line('Pasajero(s):', (booking.passengers||[]).map((p:any)=>p.first_name+' '+p.last_name).join(', ').slice(0,60))
  line('Vuelo:', `${booking.flight?.airline?.name||''} ${booking.flight?.flight_number||''}`)
  line('Ruta:', `${booking.flight?.origin?.city||''} (${booking.flight?.origin?.code||''}) -> ${booking.flight?.destination?.city||''} (${booking.flight?.destination?.code||''})`)
  line('Salida:', new Date(booking.flight?.departure_at).toLocaleString())
  line('Llegada:', new Date(booking.flight?.arrival_at).toLocaleString())
  line('Estado:', booking.status)
  line('Total:', formatCurrency(Number(booking.total_amount), booking.currency||'USD'))
  doc.addImage(qr, 'PNG', 150, 40, 40, 40)
  doc.setFontSize(10)
  doc.text('Presenta este código QR en el aeropuerto.', 14, 120)
  doc.text('Documento generado por AeroPer? - pago simulado.', 14, 126)
  doc.save(`boleto-${booking.booking_code}.pdf`)
}
