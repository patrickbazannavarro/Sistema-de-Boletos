import { useState } from 'react'
import { useParams, useSearchParams, useNavigate } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { getFlightById, getSeats, createBooking, processPayment } from '@/lib/api'
import { supabase } from '@/lib/supabase'
import { useAuth } from '@/context/AuthContext'
import { useCurrency } from '@/context/CurrencyContext'
import { Button, Card, Input, Label, Select, Badge } from '@/components/ui'

type Passenger = { first_name: string; last_name: string; document_type: string; document_number: string; birth_date: string; nationality: string }

export default function FlightDetail() {
  const { id = '' } = useParams(); const [sp] = useSearchParams(); const nav = useNavigate(); const { user } = useAuth(); const { format: money } = useCurrency()
  const passengersCount = Math.max(1, Number(sp.get('passengers') || '1'))
  const seatClass = (sp.get('seatClass') || 'economy') as 'economy' | 'business' | 'first'
  const returnId = sp.get('return') || ''
  const flightQ = useQuery({ queryKey: ['flight', id], queryFn: () => getFlightById(id), enabled: !!id })
  const seatsQ = useQuery({ queryKey: ['seats', id], queryFn: () => getSeats(id), enabled: !!id })
  const returnFlightQ = useQuery({ queryKey: ['flight', returnId], queryFn: () => getFlightById(returnId), enabled: !!returnId })
  const returnSeatsQ = useQuery({ queryKey: ['seats', returnId], queryFn: () => getSeats(returnId), enabled: !!returnId })
  const baggageQ = useQuery({ queryKey: ['baggage'], queryFn: async () => { const { data, error } = await supabase.from('baggage_options').select('*').eq('active', true).order('price'); if (error) throw error; return data } })
  const [selected, setSelected] = useState<string[]>([])
  const [selectedReturn, setSelectedReturn] = useState<string[]>([])
  const [coupon, setCoupon] = useState('')
  const [step, setStep] = useState<'seats' | 'passengers' | 'payment'>('seats')
  const [booking, setBooking] = useState<any>(null)
  const [paying, setPaying] = useState(false)
  const [error, setError] = useState('')
  const [card, setCard] = useState({ number: '4242424242424242', exp: '12/28', cvc: '123', name: '', simulateFail: false })
  const [passengers, setPassengers] = useState<Passenger[]>(() => Array.from({ length: passengersCount }, () => ({ first_name: '', last_name: '', document_type: 'DNI', document_number: '', birth_date: '', nationality: 'PE' })))
  const [baggage, setBaggage] = useState<Record<number, string>>({})

  const seats = (seatsQ.data || []).filter((s: any) => s.seat_class === seatClass)
  const returnSeats = (returnSeatsQ.data || []).filter((s: any) => s.seat_class === seatClass)
  const seatPrice = seats[0]?.price || 0
  const returnSeatPrice = returnSeats[0]?.price || 0
  const baggageTotal = Object.values(baggage).reduce((sum, code) => { const opt = (baggageQ.data || []).find((b: any) => b.code === code); return sum + Number(opt?.price || 0) }, 0)
  const total = selected.length * Number(seatPrice) + selectedReturn.length * Number(returnSeatPrice) + baggageTotal

  const toggleSeat = (seat: any) => {
    if (!seat.is_available) return
    setSelected(prev => prev.includes(seat.id) ? prev.filter(x => x !== seat.id) : prev.length < passengersCount ? [...prev, seat.id] : prev)
  }
  const toggleReturnSeat = (seat: any) => {
    if (!seat.is_available) return
    setSelectedReturn(prev => prev.includes(seat.id) ? prev.filter(x => x !== seat.id) : prev.length < passengersCount ? [...prev, seat.id] : prev)
  }

  const submitBooking = async () => {
    if (!user) { nav('/login'); return }
    setError('')
    try {
      const bagPayload = passengers.map((p, i) => baggage[i] ? { document_number: p.document_number, baggage_option_id: (baggageQ.data || []).find((b: any) => b.code === baggage[i])?.id, quantity: 1 } : null).filter(Boolean)
      const res: any = await createBooking({
        p_user_id: user.id, p_flight_id: id, p_return_flight_id: returnId || null,
        p_seat_ids: selected, p_return_seat_ids: returnId ? selectedReturn : [], p_passengers: passengers, p_contact_email: user.email, p_contact_phone: null,
        p_coupon_code: coupon || null, p_baggage: bagPayload
      })
      setBooking(res); setStep('payment')
    } catch (e: any) { setError(e.message || 'Error creando reserva') }
  }

  const submitPayment = async () => {
    if (!user || !booking) return
    setPaying(true); setError('')
    try {
      const key = 'pay_' + booking.booking_id + '_' + (card.simulateFail ? 'fail' : 'ok')
      const res: any = await processPayment({ p_booking_id: booking.booking_id, p_user_id: user.id, p_idempotency_key: key, p_card_last4: card.number.slice(-4), p_card_brand: 'VISA', p_simulate_fail: card.simulateFail })
      if (res.status === 'paid') nav('/bookings/' + booking.booking_id)
      else setError('Pago rechazado (simulado). Puedes intentar nuevamente.')
    } catch (e: any) { setError(e.message) } finally { setPaying(false) }
  }

  if (flightQ.isLoading || (returnId && returnFlightQ.isLoading)) return <Card>Cargando vuelo...</Card>
  if (flightQ.error || !flightQ.data) return <Card className="text-red-600">No se pudo cargar el vuelo.</Card>
  if (returnId && (returnFlightQ.error || !returnFlightQ.data)) return <Card className="text-red-600">No se pudo cargar el vuelo de vuelta.</Card>
  const f: any = flightQ.data
  const rf: any = returnFlightQ.data

  return <div className="space-y-4">
    <Card>
      <div className="flex justify-between gap-4 flex-col md:flex-row">
        <div>
          <h1 className="text-2xl font-bold">{f.airline?.name} <Badge>{f.flight_number}</Badge></h1>
          <p>{f.origin?.city} ({f.origin?.code}) → {f.destination?.city} ({f.destination?.code})</p>
          <p className="text-sm text-slate-600 dark:text-slate-300">Ida: {new Date(f.departure_at).toLocaleString()} - {new Date(f.arrival_at).toLocaleString()}</p>
          {rf && <>
            <p className="mt-2">{rf.airline?.name} <Badge>{rf.flight_number}</Badge></p>
            <p>{rf.origin?.city} ({rf.origin?.code}) → {rf.destination?.city} ({rf.destination?.code})</p>
            <p className="text-sm text-slate-600 dark:text-slate-300">Vuelta: {new Date(rf.departure_at).toLocaleString()} - {new Date(rf.arrival_at).toLocaleString()}</p>
          </>}
        </div>
        <div className="text-right">
          <div className="text-sm">Clase: {seatClass}</div>
          <div className="text-2xl font-bold text-sky-700 dark:text-sky-400">{money(Number(seatPrice))} <span className="text-sm font-normal">/ pasajero</span></div>
          {rf && <div className="text-sm text-slate-500">Vuelta: {money(Number(returnSeatPrice))} / pasajero</div>}
        </div>
      </div>
    </Card>

    {step === 'seats' && <Card>
      <h2 className="font-semibold mb-3">1. Selecciona {passengersCount} asiento(s)</h2>
      <div className="space-y-6">
        <div>
          <h3 className="font-medium mb-2">Ida · {f.origin?.city} ({f.origin?.code}) → {f.destination?.city} ({f.destination?.code})</h3>
          <div className="grid grid-cols-6 gap-2 max-w-md">
            {seats.map((s: any) => (
              <button key={s.id} onClick={() => toggleSeat(s)} disabled={!s.is_available} className={`p-2 rounded text-xs border ${selected.includes(s.id) ? 'bg-sky-600 text-white' : s.is_available ? 'bg-green-50 dark:bg-green-950 border-green-300' : 'bg-slate-200 dark:bg-slate-800 opacity-50'}`}>
                {s.seat_number}
              </button>
            ))}
          </div>
        </div>
        {returnId && rf && <div>
          <h3 className="font-medium mb-2">Vuelta · {rf.origin?.city} ({rf.origin?.code}) → {rf.destination?.city} ({rf.destination?.code})</h3>
          <div className="grid grid-cols-6 gap-2 max-w-md">
            {returnSeats.map((s: any) => (
              <button key={s.id} onClick={() => toggleReturnSeat(s)} disabled={!s.is_available} className={`p-2 rounded text-xs border ${selectedReturn.includes(s.id) ? 'bg-sky-600 text-white' : s.is_available ? 'bg-green-50 dark:bg-green-950 border-green-300' : 'bg-slate-200 dark:bg-slate-800 opacity-50'}`}>
                {s.seat_number}
              </button>
            ))}
          </div>
        </div>}
      </div>
      <div className="mt-4 flex gap-3 items-center"><div>Total estimado: <b>{money(total)}</b></div><Button disabled={selected.length !== passengersCount || (!!returnId && selectedReturn.length !== passengersCount)} onClick={() => setStep('passengers')}>Continuar</Button></div>
    </Card>}

    {step === 'passengers' && <Card>
      <h2 className="font-semibold mb-3">2. Datos de pasajeros</h2>
      <div className="space-y-4">{passengers.map((p, i) => (
        <div key={i} className="border rounded p-3 grid md:grid-cols-3 gap-2">
          <div className="md:col-span-3 font-medium">Pasajero {i + 1} - Asiento ida {seats.find((s: any) => s.id === selected[i])?.seat_number}{returnId && ` · Asiento vuelta ${returnSeats.find((s: any) => s.id === selectedReturn[i])?.seat_number || '-'}`}</div>
          <div><Label>Nombres</Label><Input value={p.first_name} onChange={(e: any) => { const n = [...passengers]; n[i].first_name = e.target.value; setPassengers(n) }} required /></div>
          <div><Label>Apellidos</Label><Input value={p.last_name} onChange={(e: any) => { const n = [...passengers]; n[i].last_name = e.target.value; setPassengers(n) }} required /></div>
          <div><Label>Documento</Label><Select value={p.document_type} onChange={(e: any) => { const n = [...passengers]; n[i].document_type = e.target.value; setPassengers(n) }}><option>DNI</option><option>Pasaporte</option><option>CE</option></Select></div>
          <div><Label>Nro. documento</Label><Input value={p.document_number} onChange={(e: any) => { const n = [...passengers]; n[i].document_number = e.target.value; setPassengers(n) }} required /></div>
          <div><Label>Fecha nacimiento</Label><Input type="date" value={p.birth_date} onChange={(e: any) => { const n = [...passengers]; n[i].birth_date = e.target.value; setPassengers(n) }} required /></div>
          <div><Label>Equipaje extra</Label><Select value={baggage[i] || 'CABIN'} onChange={(e: any) => setBaggage({ ...baggage, [i]: e.target.value })}>{(baggageQ.data || []).map((b: any) => <option key={b.id} value={b.code}>{b.name} (+{money(Number(b.price))})</option>)}</Select></div>
        </div>
      ))}</div>
      <div className="mt-4 grid md:grid-cols-3 gap-3 items-end">
        <div><Label>Cupón (opcional)</Label><Input value={coupon} onChange={(e: any) => setCoupon(e.target.value.toUpperCase())} placeholder="BIENVENIDO" /></div>
        <div className="text-sm">Total estimado: <b>{money(total)}</b> + extras</div>
        <div className="flex gap-2"><Button className="bg-slate-200 text-slate-900 hover:bg-slate-300" onClick={() => setStep('seats')}>Volver</Button><Button onClick={submitBooking} disabled={passengers.some(p => !p.first_name || !p.last_name || !p.document_number || !p.birth_date)}>Crear reserva</Button></div>
      </div>
      {error && <p className="text-red-600 text-sm mt-2">{error}</p>}
    </Card>}

    {step === 'payment' && booking && <Card>
      <h2 className="font-semibold mb-3">3. Pago simulado</h2>
      <p className="text-sm mb-3">Reserva <b>{booking.booking_code}</b> por {money(Number(booking.total_amount))}. Expira: {new Date(booking.expires_at).toLocaleString()}</p>
      <div className="grid md:grid-cols-2 gap-3 max-w-xl">
        <div className="md:col-span-2"><Label>Nombre en tarjeta</Label><Input value={card.name} onChange={(e: any) => setCard({ ...card, name: e.target.value })} /></div>
        <div className="md:col-span-2"><Label>número tarjeta (prueba)</Label><Input value={card.number} onChange={(e: any) => setCard({ ...card, number: e.target.value })} /></div>
        <div><Label>Expira</Label><Input value={card.exp} onChange={(e: any) => setCard({ ...card, exp: e.target.value })} /></div>
        <div><Label>CVC</Label><Input value={card.cvc} onChange={(e: any) => setCard({ ...card, cvc: e.target.value })} /></div>
        <label className="text-sm flex gap-2 items-center"><input type="checkbox" checked={card.simulateFail} onChange={(e: any) => setCard({ ...card, simulateFail: e.target.checked })} /> Simular pago fallido</label>
      </div>
      {error && <p className="text-red-600 text-sm mt-2">{error}</p>}
      <Button className="mt-4" onClick={submitPayment} disabled={paying}>{paying ? 'Procesando...' : 'Pagar ahora'}</Button>
    </Card>}
  </div>
}
