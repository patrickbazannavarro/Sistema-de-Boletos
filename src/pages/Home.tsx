import { useMemo, useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { Link, useSearchParams } from 'react-router-dom'
import { searchFlights } from '@/lib/api'
import { supabase } from '@/lib/supabase'
import { Button, Card, Input, Label, Select, Badge } from '@/components/ui'
import { formatCurrency } from '@/lib/utils'

export default function Home(){
  const [sp,setSp]=useSearchParams()
  const [form,setForm]=useState({
    origin: sp.get('origin')||'LIM', destination: sp.get('destination')||'CUZ', date: sp.get('date')||new Date(Date.now()+86400000).toISOString().slice(0,10),
    passengers: sp.get('passengers')||'1', seatClass: sp.get('seatClass')||'economy', sort: sp.get('sort')||'price_asc', maxPrice: sp.get('maxPrice')||'', airlineId: sp.get('airlineId')||'', page: Number(sp.get('page')||'0')
  })
  const airportsQ=useQuery({queryKey:['airports'], queryFn: async()=>{const {data,error}=await supabase.from('airports').select('*').order('city'); if(error) throw error; return data}})
  const airlinesQ=useQuery({queryKey:['airlines'], queryFn: async()=>{const {data,error}=await supabase.from('airlines').select('*').order('name'); if(error) throw error; return data}})
  const params=useMemo(()=>({...form, offset: form.page*20, limit:20}),[form])
  const flightsQ=useQuery({queryKey:['flights',params], queryFn:()=>searchFlights(params)})

  const submit=(e:React.FormEvent)=>{e.preventDefault(); const next=new URLSearchParams(); Object.entries({...form,page:0}).forEach(([k,v])=>{if(v!==''&&v!==null) next.set(k,String(v))}); setSp(next); setForm(f=>({...f,page:0}))}
  const list=flightsQ.data||[]
  const total=Number(list[0]?.total_count||0)
  const pages=Math.max(1,Math.ceil(total/20))

  return <div className="space-y-6">
    <section className="rounded-2xl bg-gradient-to-r from-sky-700 to-cyan-600 text-white p-8">
      <h1 className="text-3xl font-bold mb-2">Encuentra tu próximo vuelo</h1>
      <p className="opacity-90">Busca, reserva, paga y recibe tu boleto electrónico.</p>
    </section>
    <Card>
      <form onSubmit={submit} className="grid md:grid-cols-6 gap-3 items-end">
        <div><Label>Origen</Label><Select value={form.origin} onChange={(e:any)=>setForm({...form,origin:e.target.value})}>{airportsQ.data?.map(a=><option key={a.id} value={a.code}>{a.city} ({a.code})</option>)}</Select></div>
        <div><Label>Destino</Label><Select value={form.destination} onChange={(e:any)=>setForm({...form,destination:e.target.value})}>{airportsQ.data?.map(a=><option key={a.id} value={a.code}>{a.city} ({a.code})</option>)}</Select></div>
        <div><Label>Fecha ida</Label><Input type="date" value={form.date} onChange={(e:any)=>setForm({...form,date:e.target.value})} required/></div>
        <div><Label>Pasajeros</Label><Input type="number" min={1} max={6} value={form.passengers} onChange={(e:any)=>setForm({...form,passengers:e.target.value})}/></div>
        <div><Label>Clase</Label><Select value={form.seatClass} onChange={(e:any)=>setForm({...form,seatClass:e.target.value})}><option value="economy">Económica</option><option value="business">Ejecutiva</option><option value="first">Primera</option></Select></div>
        <Button type="submit">Buscar</Button>
        <div><Label>Orden</Label><Select value={form.sort} onChange={(e:any)=>setForm({...form,sort:e.target.value})}><option value="price_asc">Precio ↑</option><option value="price_desc">Precio ↓</option><option value="duration_asc">Duración</option><option value="departure_asc">Hora salida ↑</option><option value="departure_desc">Hora salida ↓</option></Select></div>
        <div><Label>Precio máx USD</Label><Input type="number" min={0} value={form.maxPrice} onChange={(e:any)=>setForm({...form,maxPrice:e.target.value})}/></div>
        <div><Label>Aerolínea</Label><Select value={form.airlineId} onChange={(e:any)=>setForm({...form,airlineId:e.target.value})}><option value="">Todas</option>{airlinesQ.data?.map(a=><option key={a.id} value={a.id}>{a.name}</option>)}</Select></div>
      </form>
    </Card>

    <div className="space-y-3">
      {flightsQ.isLoading && <Card>Cargando vuelos...</Card>}
      {flightsQ.error && <Card className="text-red-600">Error: {(flightsQ.error as Error).message}</Card>}
      {!flightsQ.isLoading && list.length===0 && <Card>No se encontraron vuelos. Verifica que hayas ejecutado schema.sql y seed.sql en Supabase.</Card>}
      {list.map((f:any)=>(
        <Card key={f.flight_id} className="flex flex-col md:flex-row md:items-center gap-4 justify-between">
          <div>
            <div className="font-semibold">{f.airline_name} <Badge>{f.flight_number}</Badge></div>
            <div className="text-sm text-slate-600 dark:text-slate-300">{f.origin_city} ({f.origin_code}) → {f.destination_city} ({f.destination_code})</div>
            <div className="text-sm">{new Date(f.departure_at).toLocaleString()} - {new Date(f.arrival_at).toLocaleString()} ? {Math.floor(f.duration_minutes/60)}h {f.duration_minutes%60}m</div>
            <div className="text-xs text-slate-500">Asientos disponibles: {f.available_seats}</div>
          </div>
          <div className="text-right">
            <div className="text-2xl font-bold text-sky-700 dark:text-sky-400">{formatCurrency(Number(f.price), 'USD')}</div>
            <Link to={'/flights/'+f.flight_id+'?passengers='+form.passengers+'&seatClass='+form.seatClass}><Button className="mt-2">Seleccionar</Button></Link>
          </div>
        </Card>
      ))}
    </div>
    {pages>1 && <div className="flex gap-2 justify-center">{Array.from({length:pages}).slice(0,8).map((_,i)=><Button key={i} className={i===form.page?'':'bg-slate-200 text-slate-900 hover:bg-slate-300 dark:bg-slate-800 dark:text-white'} onClick={()=>{setForm(f=>({...f,page:i})); setSp(p=>{p.set('page',String(i)); return p})}}>{i+1}</Button>)}</div>}
  </div>
}
