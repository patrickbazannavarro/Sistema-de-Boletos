import { useParams } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { supabase } from '@/lib/supabase'
import { useAuth } from '@/context/AuthContext'
import { Card, Badge, Button } from '@/components/ui'
import { useCurrency } from '@/context/CurrencyContext'
import { cancelBooking, checkinBooking } from '@/lib/api'
import { downloadTicketPdf } from '@/lib/ticket'

export default function BookingDetail(){
  const {id=''}=useParams(); const {user}=useAuth()
  const { format: money }=useCurrency()
  const q=useQuery({queryKey:['booking',id], enabled:!!id, queryFn: async()=>{
    const {data,error}=await supabase.from('bookings').select('*, flight:flights(*, origin:airports!flights_origin_airport_id_fkey(*), destination:airports!flights_destination_airport_id_fkey(*), airline:airlines(*)), passengers:booking_passengers(*, seat:seats(*)), tickets(*), payments(*)').eq('id',id).single()
    if(error) throw error; return data
  }})
  const b:any=q.data
  if(q.isLoading) return <Card>Cargando...</Card>
  if(q.error||!b) return <Card className="text-red-600">No se encontró la reserva.</Card>
  return <div className="space-y-4">
    <Card>
      <div className="flex justify-between gap-4 flex-col md:flex-row">
        <div>
          <h1 className="text-2xl font-bold">Reserva {b.booking_code} <Badge>{b.status}</Badge></h1>
          <p>{b.flight?.airline?.name} {b.flight?.flight_number}</p>
          <p>{b.flight?.origin?.city} ({b.flight?.origin?.code}) → {b.flight?.destination?.city} ({b.flight?.destination?.code})</p>
          <p className="text-sm text-slate-500">Salida: {new Date(b.flight?.departure_at).toLocaleString()}</p>
        </div>
        <div className="text-right">
          <div className="text-2xl font-bold">{money(Number(b.total_amount),b.currency)}</div>
          <div className="text-sm text-slate-500">Descuento: {money(Number(b.discount_amount||0),b.currency)}</div>
        </div>
      </div>
      <div className="mt-4 flex gap-2 flex-wrap">
        {b.tickets?.[0] && <Button onClick={()=>downloadTicketPdf(b)}>Descargar boleto PDF</Button>}
        {['pending','paid'].includes(b.status) && <Button className="bg-red-600 hover:bg-red-700" onClick={async()=>{if(!user) return; await cancelBooking(b.id,user.id); q.refetch()}}>Cancelar</Button>}
        {b.status==='paid' && <Button onClick={async()=>{if(!user) return; try{await checkinBooking(b.id,user.id); q.refetch()}catch(e:any){alert(e.message)}}}>Check-in</Button>}
      </div>
    </Card>
    <Card><h2 className="font-semibold mb-2">Pasajeros</h2>
      <div className="space-y-2">{(b.passengers||[]).map((p:any)=><div key={p.id} className="text-sm border-b pb-2 last:border-0"><b>{p.first_name} {p.last_name}</b> · {p.document_type} {p.document_number} · Nac: {p.birth_date} · Asiento: {p.seat?.seat_number||'-'}</div>)}</div>
    </Card>
    <Card><h2 className="font-semibold mb-2">Pagos</h2>
      {(b.payments||[]).length===0 ? <p className="text-sm">Sin pagos registrados.</p> : (b.payments||[]).map((p:any)=><div key={p.id} className="text-sm">{new Date(p.created_at).toLocaleString()} · {p.status} · {money(Number(p.amount),p.currency)} · ****{p.card_last4||''}</div>)}
    </Card>
  </div>
}
