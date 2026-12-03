import { useQuery } from '@tanstack/react-query'
import { Link } from 'react-router-dom'
import { supabase } from '@/lib/supabase'
import { useAuth } from '@/context/AuthContext'
import { Card, Badge, Button } from '@/components/ui'
import { useCurrency } from '@/context/CurrencyContext'
import { cancelBooking, checkinBooking } from '@/lib/api'

export default function Bookings(){
  const {user}=useAuth()
  const { format: money }=useCurrency()
  const q=useQuery({queryKey:['my-bookings',user?.id], enabled:!!user, queryFn: async()=>{
    const {data,error}=await supabase.from('bookings').select('*, flight:flights(*, origin:airports!flights_origin_airport_id_fkey(code,city), destination:airports!flights_destination_airport_id_fkey(code,city), airline:airlines(name)), tickets(*)').eq('user_id',user!.id).order('created_at',{ascending:false})
    if(error) throw error; return data
  }})
  const onCancel=async(id:string)=>{ if(!user||!confirm('¿Cancelar reserva?')) return; await cancelBooking(id,user.id); q.refetch() }
  const onCheckin=async(id:string)=>{ if(!user) return; try{ await checkinBooking(id,user.id); q.refetch(); alert('Check-in realizado') }catch(e:any){ alert(e.message) } }
  return <div className="space-y-4"><h1 className="text-2xl font-bold">Mis reservas</h1>
    {q.isLoading && <Card>Cargando...</Card>}
    {q.error && <Card className="text-red-600">{(q.error as Error).message}</Card>}
    {(q.data||[]).length===0 && !q.isLoading && <Card>No tienes reservas aún.</Card>}
    {(q.data||[]).map((b:any)=>(
      <Card key={b.id} className="flex flex-col md:flex-row md:items-center justify-between gap-3">
        <div>
          <div className="font-semibold">{b.booking_code} <Badge>{b.status}</Badge></div>
          <div className="text-sm">{b.flight?.airline?.name} {b.flight?.flight_number} · {b.flight?.origin?.city} ({b.flight?.origin?.code}) → {b.flight?.destination?.city} ({b.flight?.destination?.code})</div>
          <div className="text-sm text-slate-500">Salida: {new Date(b.flight?.departure_at).toLocaleString()} · Total: {money(Number(b.total_amount),b.currency)}</div>
        </div>
        <div className="flex gap-2 flex-wrap">
          <Link to={'/bookings/'+b.id}><Button className="bg-slate-200 text-slate-900 hover:bg-slate-300">Ver</Button></Link>
          {['pending','paid'].includes(b.status) && <Button className="bg-red-600 hover:bg-red-700" onClick={()=>onCancel(b.id)}>Cancelar</Button>}
          {b.status==='paid' && <Button onClick={()=>onCheckin(b.id)}>Check-in</Button>}
        </div>
      </Card>
    ))}
  </div>
}
