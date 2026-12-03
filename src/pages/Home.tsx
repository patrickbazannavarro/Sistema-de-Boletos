import { useMemo, useState } from 'react'
import type { FormEvent, ReactNode } from 'react'
import { useQueries, useQuery } from '@tanstack/react-query'
import { Link, useSearchParams } from 'react-router-dom'
import { searchFlights } from '@/lib/api'
import { supabase } from '@/lib/supabase'
import { Button, Card, Input, Label, Select, Badge } from '@/components/ui'
import { useCurrency } from '@/context/CurrencyContext'

type TripType = 'oneway' | 'roundtrip' | 'multi'
type Leg = { origin: string; destination: string; date: string }

function addDays(date: string, days: number) {
  const d = new Date(date)
  d.setDate(d.getDate() + days)
  return d.toISOString().slice(0, 10)
}

function FlightRow({ f, money, action, selected }: { f: any; money: (amount: number, from?: string) => string; action: ReactNode; selected?: boolean }) {
  return <Card className={'flex flex-col md:flex-row md:items-center gap-4 justify-between ' + (selected ? 'ring-2 ring-sky-500' : '')}>
    <div>
      <div className="font-semibold">{f.airline_name} <Badge>{f.flight_number}</Badge></div>
      <div className="text-sm text-slate-600 dark:text-slate-300">{f.origin_city} ({f.origin_code}) → {f.destination_city} ({f.destination_code})</div>
      <div className="text-sm">{new Date(f.departure_at).toLocaleString()} - {new Date(f.arrival_at).toLocaleString()} · {Math.floor(f.duration_minutes / 60)}h {f.duration_minutes % 60}m</div>
      <div className="text-xs text-slate-500">Asientos disponibles: {f.available_seats}</div>
    </div>
    <div className="text-right">
      <div className="text-2xl font-bold text-sky-700 dark:text-sky-400">{money(Number(f.price))}</div>
      <div className="mt-2">{action}</div>
    </div>
  </Card>
}

export default function Home() {
  const [sp, setSp] = useSearchParams()
  const { format: money } = useCurrency()
  const [today] = useState(() => new Date(Date.now() + 86400000).toISOString().slice(0, 10))
  const [tripType, setTripType] = useState<TripType>((sp.get('tripType') as TripType | null) || 'oneway')
  const [form, setForm] = useState({
    origin: sp.get('origin') || 'LIM', destination: sp.get('destination') || 'CUZ', date: sp.get('date') || today,
    passengers: sp.get('passengers') || '1', seatClass: sp.get('seatClass') || 'economy', sort: sp.get('sort') || 'price_asc', maxPrice: sp.get('maxPrice') || '', airlineId: sp.get('airlineId') || '', page: Number(sp.get('page') || '0')
  })
  const [returnDate, setReturnDate] = useState(sp.get('returnDate') || addDays(sp.get('date') || today, 7))
  const [legs, setLegs] = useState<Leg[]>(() => {
    const raw = sp.get('legs')
    if (raw) { try { const parsed = JSON.parse(raw); if (Array.isArray(parsed) && parsed.length >= 2) return parsed as Leg[] } catch { /* ignore */ } }
    return [
      { origin: sp.get('origin') || 'LIM', destination: sp.get('destination') || 'CUZ', date: sp.get('date') || today },
      { origin: 'CUZ', destination: 'LIM', date: addDays(sp.get('date') || today, 3) },
    ]
  })
  const [selectedOut, setSelectedOut] = useState<any>(null)
  const [selectedRet, setSelectedRet] = useState<any>(null)

  const airportsQ = useQuery({ queryKey: ['airports'], queryFn: async () => { const { data, error } = await supabase.from('airports').select('*').order('city'); if (error) throw error; return data } })
  const airlinesQ = useQuery({ queryKey: ['airlines'], queryFn: async () => { const { data, error } = await supabase.from('airlines').select('*').order('name'); if (error) throw error; return data } })
  const couponsQ = useQuery({ queryKey: ['coupons'], queryFn: async () => { const { data, error } = await supabase.from('coupons').select('code,description,discount_type,discount_value,min_amount,expires_at').eq('active', true).order('discount_value', { ascending: false }).limit(6); if (error) throw error; return data } })

  const params = useMemo(() => ({ ...form, offset: form.page * 20, limit: 20 }), [form])
  const flightsQ = useQuery({ queryKey: ['flights', params], queryFn: () => searchFlights(params), enabled: tripType !== 'multi' })

  const returnQ = useQuery({
    queryKey: ['flights-return', form.destination, form.origin, returnDate, form.passengers, form.seatClass, form.sort, form.maxPrice, form.airlineId],
    queryFn: () => searchFlights({ origin: form.destination, destination: form.origin, date: returnDate, passengers: form.passengers, seatClass: form.seatClass, sort: form.sort, maxPrice: form.maxPrice, airlineId: form.airlineId, limit: 20, offset: 0 }),
    enabled: tripType === 'roundtrip' && !!returnDate && form.origin !== form.destination,
  })

  const multiQueries = useQueries({
    queries: (tripType === 'multi' ? legs : []).map((leg, idx) => ({
      queryKey: ['multi', idx, leg.origin, leg.destination, leg.date, form.passengers, form.seatClass, form.sort, form.maxPrice, form.airlineId],
      queryFn: () => searchFlights({ origin: leg.origin, destination: leg.destination, date: leg.date, passengers: form.passengers, seatClass: form.seatClass, sort: form.sort, maxPrice: form.maxPrice, airlineId: form.airlineId, limit: 20, offset: 0 }),
      enabled: !!leg.origin && !!leg.destination && !!leg.date && leg.origin !== leg.destination,
    }))
  })

  const submit = (e: FormEvent) => {
    e.preventDefault()
    const next = new URLSearchParams()
    next.set('tripType', tripType)
    next.set('passengers', form.passengers)
    next.set('seatClass', form.seatClass)
    if (tripType === 'multi') {
      next.set('legs', JSON.stringify(legs))
    } else {
      next.set('origin', form.origin)
      next.set('destination', form.destination)
      next.set('date', form.date)
    }
    if (tripType === 'roundtrip') next.set('returnDate', returnDate)
    setSp(next)
    setForm(f => ({ ...f, page: 0 }))
    setSelectedOut(null)
    setSelectedRet(null)
  }

  const addLeg = () => setLegs(ls => [...ls, { origin: ls[ls.length - 1]?.destination || 'LIM', destination: 'CUZ', date: addDays(ls[ls.length - 1]?.date || today, 3) }])
  const updateLeg = (i: number, patch: Partial<Leg>) => setLegs(ls => ls.map((l, idx) => idx === i ? { ...l, ...patch } : l))
  const removeLeg = (i: number) => setLegs(ls => ls.length > 2 ? ls.filter((_, idx) => idx !== i) : ls)

  const list = flightsQ.data || []
  const total = Number(list[0]?.total_count || 0)
  const pages = Math.max(1, Math.ceil(total / 20))
  const airportOptions = airportsQ.data?.map((a: any) => <option key={a.id} value={a.code}>{a.city} ({a.code})</option>)

  return <div className="space-y-6">
    <section className="rounded-2xl bg-gradient-to-r from-sky-700 to-cyan-600 text-white p-8">
      <h1 className="text-3xl font-bold mb-2">Encuentra tu próximo vuelo</h1>
      <p className="opacity-90">Busca, reserva, paga y recibe tu boleto electrónico.</p>
    </section>

    <Card>
      <div className="flex flex-wrap gap-2 mb-4">
        {(['oneway', 'roundtrip', 'multi'] as TripType[]).map(t => <Button key={t} type="button" className={tripType === t ? '' : 'bg-slate-200 text-slate-900 hover:bg-slate-300 dark:bg-slate-800 dark:text-white'} onClick={() => { setTripType(t); setSelectedOut(null); setSelectedRet(null) }}>{t === 'oneway' ? 'Solo ida' : t === 'roundtrip' ? 'Ida y vuelta' : 'Multidestino'}</Button>)}
      </div>
      <form onSubmit={submit} className="space-y-3">
        {tripType !== 'multi' ? <>
          <div className="grid md:grid-cols-6 gap-3 items-end">
            <div><Label>Origen</Label><Select value={form.origin} onChange={(e: any) => setForm({ ...form, origin: e.target.value })}>{airportOptions}</Select></div>
            <div><Label>Destino</Label><Select value={form.destination} onChange={(e: any) => setForm({ ...form, destination: e.target.value })}>{airportOptions}</Select></div>
            <div><Label>Fecha ida</Label><Input type="date" value={form.date} onChange={(e: any) => setForm({ ...form, date: e.target.value })} required /></div>
            {tripType === 'roundtrip' && <div><Label>Fecha vuelta</Label><Input type="date" min={form.date} value={returnDate} onChange={(e: any) => setReturnDate(e.target.value)} required /></div>}
            <div><Label>Pasajeros</Label><Input type="number" min={1} max={6} value={form.passengers} onChange={(e: any) => setForm({ ...form, passengers: e.target.value })} /></div>
            <div><Label>Clase</Label><Select value={form.seatClass} onChange={(e: any) => setForm({ ...form, seatClass: e.target.value })}><option value="economy">Económica</option><option value="business">Ejecutiva</option><option value="first">Primera</option></Select></div>
          </div>
          <div className="grid md:grid-cols-6 gap-3 items-end">
            <div><Label>Orden</Label><Select value={form.sort} onChange={(e: any) => setForm({ ...form, sort: e.target.value })}><option value="price_asc">Precio ↑</option><option value="price_desc">Precio ↓</option><option value="duration_asc">Duración</option><option value="departure_asc">Hora salida ↑</option><option value="departure_desc">Hora salida ↓</option></Select></div>
            <div><Label>Precio máx USD</Label><Input type="number" min={0} value={form.maxPrice} onChange={(e: any) => setForm({ ...form, maxPrice: e.target.value })} /></div>
            <div><Label>Aerolínea</Label><Select value={form.airlineId} onChange={(e: any) => setForm({ ...form, airlineId: e.target.value })}><option value="">Todas</option>{airlinesQ.data?.map((a: any) => <option key={a.id} value={a.id}>{a.name}</option>)}</Select></div>
            <Button type="submit">Buscar</Button>
          </div>
        </> : <>
          <div className="space-y-3">
            {legs.map((leg, i) => <div key={i} className="grid md:grid-cols-6 gap-3 items-end">
              <div className="md:col-span-2"><Label>Tramo {i + 1} - Origen</Label><Select value={leg.origin} onChange={(e: any) => updateLeg(i, { origin: e.target.value })}>{airportOptions}</Select></div>
              <div className="md:col-span-2"><Label>Destino</Label><Select value={leg.destination} onChange={(e: any) => updateLeg(i, { destination: e.target.value })}>{airportOptions}</Select></div>
              <div><Label>Fecha</Label><Input type="date" value={leg.date} onChange={(e: any) => updateLeg(i, { date: e.target.value })} required /></div>
              <div className="flex gap-2">{legs.length > 2 && <Button type="button" className="bg-red-600 hover:bg-red-700" onClick={() => removeLeg(i)}>Quitar</Button>}</div>
            </div>)}
            <Button type="button" className="bg-slate-200 text-slate-900 hover:bg-slate-300 dark:bg-slate-800 dark:text-white" onClick={addLeg}>+ Agregar tramo</Button>
          </div>
          <div className="grid md:grid-cols-6 gap-3 items-end">
            <div><Label>Pasajeros</Label><Input type="number" min={1} max={6} value={form.passengers} onChange={(e: any) => setForm({ ...form, passengers: e.target.value })} /></div>
            <div><Label>Clase</Label><Select value={form.seatClass} onChange={(e: any) => setForm({ ...form, seatClass: e.target.value })}><option value="economy">Económica</option><option value="business">Ejecutiva</option><option value="first">Primera</option></Select></div>
            <div><Label>Orden</Label><Select value={form.sort} onChange={(e: any) => setForm({ ...form, sort: e.target.value })}><option value="price_asc">Precio ↑</option><option value="price_desc">Precio ↓</option><option value="duration_asc">Duración</option></Select></div>
            <div><Label>Precio máx USD</Label><Input type="number" min={0} value={form.maxPrice} onChange={(e: any) => setForm({ ...form, maxPrice: e.target.value })} /></div>
            <div><Label>Aerolínea</Label><Select value={form.airlineId} onChange={(e: any) => setForm({ ...form, airlineId: e.target.value })}><option value="">Todas</option>{airlinesQ.data?.map((a: any) => <option key={a.id} value={a.id}>{a.name}</option>)}</Select></div>
            <Button type="submit">Buscar</Button>
          </div>
        </>}
      </form>
    </Card>

    {couponsQ.data && couponsQ.data.length > 0 && <Card>
      <div className="flex items-center justify-between mb-3">
        <h2 className="text-lg font-bold">Ofertas y cupones</h2>
        <span className="text-xs text-slate-500">Usa el código al reservar</span>
      </div>
      <div className="grid sm:grid-cols-2 lg:grid-cols-3 gap-3">
        {couponsQ.data.map((c: any) => <div key={c.code} className="rounded-xl border border-dashed border-sky-300 dark:border-sky-800 bg-sky-50 dark:bg-sky-950/40 p-4">
          <div className="flex items-center justify-between gap-2">
            <span className="font-mono font-bold text-sky-700 dark:text-sky-400">{c.code}</span>
            <Badge>{c.discount_type === 'percent' ? `-${Number(c.discount_value)}%` : `-${money(Number(c.discount_value))}`}</Badge>
          </div>
          <p className="text-sm mt-1">{c.description}</p>
          <p className="text-xs text-slate-500 mt-1">Mínimo {money(Number(c.min_amount))}</p>
        </div>)}
      </div>
    </Card>}

    {tripType === 'oneway' && <div className="space-y-3">
      {flightsQ.isLoading && <Card>Cargando vuelos...</Card>}
      {flightsQ.error && <Card className="text-red-600">Error: {(flightsQ.error as Error).message}</Card>}
      {!flightsQ.isLoading && list.length === 0 && <Card>No se encontraron vuelos. Verifica que hayas ejecutado schema.sql y seed.sql en Supabase.</Card>}
      {list.map((f: any) => <FlightRow key={f.flight_id} f={f} money={money} action={<Link to={'/flights/' + f.flight_id + '?passengers=' + form.passengers + '&seatClass=' + form.seatClass}><Button>Seleccionar</Button></Link>} />)}
      {pages > 1 && <div className="flex gap-2 justify-center">{Array.from({ length: pages }).slice(0, 8).map((_, i) => <Button key={i} className={i === form.page ? '' : 'bg-slate-200 text-slate-900 hover:bg-slate-300 dark:bg-slate-800 dark:text-white'} onClick={() => { setForm(f => ({ ...f, page: i })); setSp(p => { p.set('page', String(i)); return p }) }}>{i + 1}</Button>)}</div>}
    </div>}

    {tripType === 'roundtrip' && <div className="space-y-4">
      <div>
        <h2 className="text-lg font-bold mb-2">Vuelo de ida · {form.origin} → {form.destination}</h2>
        <div className="space-y-3">
          {flightsQ.isLoading && <Card>Cargando vuelos de ida...</Card>}
          {flightsQ.error && <Card className="text-red-600">Error: {(flightsQ.error as Error).message}</Card>}
          {!flightsQ.isLoading && list.length === 0 && <Card>No hay vuelos de ida para esa fecha.</Card>}
          {list.map((f: any) => <FlightRow key={f.flight_id} f={f} money={money} selected={selectedOut?.flight_id === f.flight_id} action={<Button className={selectedOut?.flight_id === f.flight_id ? 'bg-green-600' : 'bg-slate-200 text-slate-900 hover:bg-slate-300 dark:bg-slate-800 dark:text-white'} onClick={() => setSelectedOut(f)}>{selectedOut?.flight_id === f.flight_id ? 'Seleccionado' : 'Seleccionar ida'}</Button>} />)}
        </div>
      </div>
      <div>
        <h2 className="text-lg font-bold mb-2">Vuelo de vuelta · {form.destination} → {form.origin}</h2>
        <div className="space-y-3">
          {returnQ.isLoading && <Card>Cargando vuelos de vuelta...</Card>}
          {returnQ.error && <Card className="text-red-600">Error: {(returnQ.error as Error).message}</Card>}
          {!returnQ.isLoading && (returnQ.data || []).length === 0 && <Card>No hay vuelos de vuelta para esa fecha.</Card>}
          {(returnQ.data || []).map((f: any) => <FlightRow key={f.flight_id} f={f} money={money} selected={selectedRet?.flight_id === f.flight_id} action={<Button className={selectedRet?.flight_id === f.flight_id ? 'bg-green-600' : 'bg-slate-200 text-slate-900 hover:bg-slate-300 dark:bg-slate-800 dark:text-white'} onClick={() => setSelectedRet(f)}>{selectedRet?.flight_id === f.flight_id ? 'Seleccionado' : 'Seleccionar vuelta'}</Button>} />)}
        </div>
      </div>
      {selectedOut && selectedRet && <Card className="sticky bottom-4 border-sky-300 ring-2 ring-sky-500">
        <div className="flex flex-col md:flex-row md:items-center justify-between gap-3">
          <div>
            <div className="font-semibold">Ida {selectedOut.flight_number} · Vuelta {selectedRet.flight_number}</div>
            <div className="text-sm text-slate-500">{selectedOut.origin_code}→{selectedOut.destination_code} · {selectedRet.origin_code}→{selectedRet.destination_code} · {form.passengers} pasajero(s)</div>
          </div>
          <div className="flex items-center gap-3">
            <div className="text-xl font-bold text-sky-700 dark:text-sky-400">{money((Number(selectedOut.price) + Number(selectedRet.price)) * Number(form.passengers))}</div>
            <Link to={`/flights/${selectedOut.flight_id}?return=${selectedRet.flight_id}&passengers=${form.passengers}&seatClass=${form.seatClass}`}><Button>Continuar</Button></Link>
          </div>
        </div>
      </Card>}
    </div>}

    {tripType === 'multi' && <div className="space-y-4">
      <Card className="text-sm text-slate-600 dark:text-slate-300">Multidestino: cada tramo se reserva por separado. Elige el vuelo de cada tramo y completa la compra.</Card>
      {legs.map((leg, i) => {
        const q = multiQueries[i]
        const rows = q?.data || []
        return <div key={i}>
          <h2 className="text-lg font-bold mb-2">Tramo {i + 1} · {leg.origin} → {leg.destination} · {leg.date}</h2>
          <div className="space-y-3">
            {q?.isLoading && <Card>Cargando...</Card>}
            {q?.error && <Card className="text-red-600">Error: {(q.error as Error).message}</Card>}
            {!q?.isLoading && rows.length === 0 && <Card>No hay vuelos para este tramo.</Card>}
            {rows.map((f: any) => <FlightRow key={f.flight_id} f={f} money={money} action={<Link to={`/flights/${f.flight_id}?passengers=${form.passengers}&seatClass=${form.seatClass}`}><Button>Seleccionar</Button></Link>} />)}
          </div>
        </div>
      })}
    </div>}
  </div>
}
