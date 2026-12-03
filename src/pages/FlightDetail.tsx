import { useState } from 'react'
import { useParams, useSearchParams, useNavigate } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { getFlightById, getSeats, createBooking, processPayment } from '@/lib/api'
import { supabase } from '@/lib/supabase'
import { useAuth } from '@/context/AuthContext'
import { Button, Card, Input, Label, Select, Badge } from '@/components/ui'
import { formatCurrency } from '@/lib/utils'

type Passenger = { first_name:string; last_name:string; document_type:string; document_number:string; birth_date:string; nationality:string }

export default function FlightDetail(){
  const {id=''} = useParams(); const [sp]=useSearchParams(); const nav=useNavigate(); const {user}=useAuth()
  const passengersCount = Math.max(1, Number(sp.get('passengers')||'1'))
  const seatClass = (sp.get('seatClass')||'economy') as 'economy'|'business'|'first'
  const flightQ=useQuery({queryKey:['flight',id], queryFn:()=>getFlightById(id), enabled:!!id})
  const seatsQ=useQuery({queryKey:['seats',id], queryFn:()=>getSeats(id), enabled:!!id})
  const baggageQ=useQuery({queryKey:['baggage'], queryFn: async()=>{const {data,error}=await supabase.from('baggage_options').select('*').eq('active',true).order('price'); if(error) throw error; return data}})
  const [selected,setSelected]=useState<string[]>([])
  const [coupon,setCoupon]=useState('')
  const [step,setStep]=useState<'seats'|'passengers'|'payment'>('seats')
  const [booking,setBooking]=useState<any>(null)
  const [paying,setPaying]=useState(false)
  const [error,setError]=useState('')
  const [card,setCard]=useState({number:'4242424242424242',exp:'12/28',cvc:'123',name:'',simulateFail:false})
  const [passengers,setPassengers]=useState<Passenger[]>(()=>Array.from({length:passengersCount},()=>({first_name:'',last_name:'',document_type:'DNI',document_number:'',birth_date:'',nationality:'PE'})))
  const [baggage,setBaggage]=useState<Record<number,string>>({})

  const seats=(seatsQ.data||[]).filter((s:any)=>s.seat_class===seatClass)
  const seatPrice=seats[0]?.price || 0
  const baggageTotal=Object.values(baggage).reduce((sum,code)=>{const opt=(baggageQ.data||[]).find((b:any)=>b.code===code); return sum + Number(opt?.price||0)},0)
  const total=selected.length*Number(seatPrice)+baggageTotal

  const toggleSeat=(seat:any)=>{
    if(!seat.is_available) return
    setSelected(prev=> prev.includes(seat.id) ? prev.filter(x=>x!==seat.id) : prev.length<passengersCount ? [...prev,seat.id] : prev)
  }

  const submitBooking=async()=>{
    if(!user) return nav('/login')
    setError('')
    try{
      const bagPayload = passengers.map((p,i)=> baggage[i] ? {document_number:p.document_number,baggage_option_id:(baggageQ.data||[]).find((b:any)=>b.code===baggage[i])?.id,quantity:1} : null).filter(Boolean)
      const res:any = await createBooking({
        p_user_id:user.id, p_flight_id:id, p_return_flight_id:null,
        p_seat_ids:selected, p_return_seat_ids:[], p_passengers:passengers, p_contact_email:user.email, p_contact_phone:null,
        p_coupon_code: coupon||null, p_baggage: bagPayload
      })
      setBooking(res); setStep('payment')
    }catch(e:any){ setError(e.message||'Error creando reserva') }
  }

  const submitPayment=async()=>{
    if(!user||!booking) return
    setPaying(true); setError('')
    try{
      const key = 'pay_'+booking.booking_id+'_'+(card.simulateFail?'fail':'ok')
      const res:any = await processPayment({p_booking_id:booking.booking_id,p_user_id:user.id,p_idempotency_key:key,p_card_last4:card.number.slice(-4),p_card_brand:'VISA',p_simulate_fail:card.simulateFail})
      if(res.status==='paid') nav('/bookings/'+booking.booking_id)
      else setError('Pago rechazado (simulado). Puedes intentar nuevamente.')
    }catch(e:any){ setError(e.message) } finally{ setPaying(false) }
  }

  if(flightQ.isLoading) return <Card>Cargando vuelo...</Card>
  if(flightQ.error || !flightQ.data) return <Card className="text-red-600">No se pudo cargar el vuelo.</Card>
  const f:any=flightQ.data

  return <div className="space-y-4">
    <Card>
      <div className="flex justify-between gap-4 flex-col md:flex-row">
        <div>
          <h1 className="text-2xl font-bold">{f.airline?.name} <Badge>{f.flight_number}</Badge></h1>
          <p>{f.origin?.city} ({f.origin?.code}) ? {f.destination?.city} ({f.destination?.code})</p>
          <p className="text-sm text-slate-600 dark:text-slate-300">{new Date(f.departure_at).toLocaleString()} - {new Date(f.arrival_at).toLocaleString()}</p>
        </div>
        <div className="text-right"><div className="text-sm">Clase: {seatClass}</div><div className="text-2xl font-bold text-sky-700 dark:text-sky-400">{formatCurrency(Number(seatPrice),'USD')} <span className="text-sm font-normal">/ pasajero</span></div></div>
      </div>
    </Card>

    {step==='seats' && <Card>
      <h2 className="font-semibold mb-3">1. Selecciona {passengersCount} asiento(s)</h2>
      <div className="grid grid-cols-6 gap-2 max-w-md">
        {seats.map((s:any)=>(
          <button key={s.id} onClick={()=>toggleSeat(s)} disabled={!s.is_available} className={`p-2 rounded text-xs border ${selected.includes(s.id)?'bg-sky-600 text-white':s.is_available?'bg-green-50 dark:bg-green-950 border-green-300':'bg-slate-200 dark:bg-slate-800 opacity-50'}`}>
            {s.seat_number}
          </button>
        ))}
      </div>
      <div className="mt-4 flex gap-3 items-center"><div>Total estimado: <b>{formatCurrency(total,'USD')}</b></div><Button disabled={selected.length!==passengersCount} onClick={()=>setStep('passengers')}>Continuar</Button></div>
    </Card>}

    {step==='passengers' && <Card>
      <h2 className="font-semibold mb-3">2. Datos de pasajeros</h2>
      <div className="space-y-4">{passengers.map((p,i)=>(
        <div key={i} className="border rounded p-3 grid md:grid-cols-3 gap-2">
          <div className="md:col-span-3 font-medium">Pasajero {i+1} - Asiento {seats.find((s:any)=>s.id===selected[i])?.seat_number}</div>
          <div><Label>Nombres</Label><Input value={p.first_name} onChange={(e:any)=>{const n=[...passengers]; n[i].first_name=e.target.value; setPassengers(n)}} required/></div>
          <div><Label>Apellidos</Label><Input value={p.last_name} onChange={(e:any)=>{const n=[...passengers]; n[i].last_name=e.target.value; setPassengers(n)}} required/></div>
          <div><Label>Documento</Label><Select value={p.document_type} onChange={(e:any)=>{const n=[...passengers]; n[i].document_type=e.target.value; setPassengers(n)}}><option>DNI</option><option>Pasaporte</option><option>CE</option></Select></div>
          <div><Label>Nro. documento</Label><Input value={p.document_number} onChange={(e:any)=>{const n=[...passengers]; n[i].document_number=e.target.value; setPassengers(n)}} required/></div>
          <div><Label>Fecha nacimiento</Label><Input type="date" value={p.birth_date} onChange={(e:any)=>{const n=[...passengers]; n[i].birth_date=e.target.value; setPassengers(n)}} required/></div>
          <div><Label>Equipaje extra</Label><Select value={baggage[i]||'CABIN'} onChange={(e:any)=>setBaggage({...baggage,[i]:e.target.value})}>{(baggageQ.data||[]).map((b:any)=><option key={b.id} value={b.code}>{b.name} (+{formatCurrency(Number(b.price),'USD')})</option>)}</Select></div>
        </div>
      ))}</div>
      <div className="mt-4 grid md:grid-cols-3 gap-3 items-end">
        <div><Label>Cupón (opcional)</Label><Input value={coupon} onChange={(e:any)=>setCoupon(e.target.value.toUpperCase())} placeholder="BIENVENIDO"/></div>
        <div className="text-sm">Total estimado: <b>{formatCurrency(total,'USD')}</b> + extras</div>
        <div className="flex gap-2"><Button className="bg-slate-200 text-slate-900 hover:bg-slate-300" onClick={()=>setStep('seats')}>Volver</Button><Button onClick={submitBooking} disabled={passengers.some(p=>!p.first_name||!p.last_name||!p.document_number||!p.birth_date)}>Crear reserva</Button></div>
      </div>
      {error && <p className="text-red-600 text-sm mt-2">{error}</p>}
    </Card>}

    {step==='payment' && booking && <Card>
      <h2 className="font-semibold mb-3">3. Pago simulado</h2>
      <p className="text-sm mb-3">Reserva <b>{booking.booking_code}</b> por {formatCurrency(Number(booking.total_amount),'USD')}. Expira: {new Date(booking.expires_at).toLocaleString()}</p>
      <div className="grid md:grid-cols-2 gap-3 max-w-xl">
        <div className="md:col-span-2"><Label>Nombre en tarjeta</Label><Input value={card.name} onChange={(e:any)=>setCard({...card,name:e.target.value})}/></div>
        <div className="md:col-span-2"><Label>número tarjeta (prueba)</Label><Input value={card.number} onChange={(e:any)=>setCard({...card,number:e.target.value})}/></div>
        <div><Label>Expira</Label><Input value={card.exp} onChange={(e:any)=>setCard({...card,exp:e.target.value})}/></div>
        <div><Label>CVC</Label><Input value={card.cvc} onChange={(e:any)=>setCard({...card,cvc:e.target.value})}/></div>
        <label className="text-sm flex gap-2 items-center"><input type="checkbox" checked={card.simulateFail} onChange={(e:any)=>setCard({...card,simulateFail:e.target.checked})}/> Simular pago fallido</label>
      </div>
      {error && <p className="text-red-600 text-sm mt-2">{error}</p>}
      <Button className="mt-4" onClick={submitPayment} disabled={paying}>{paying?'Procesando...':'Pagar ahora'}</Button>
    </Card>}
  </div>
}
