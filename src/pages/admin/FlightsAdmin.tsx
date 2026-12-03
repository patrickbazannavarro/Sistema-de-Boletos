import { useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { supabase } from '@/lib/supabase'
import { Button, Card, Input, Label, Select } from '@/components/ui'

export default function FlightsAdmin() {
  const [form, setForm] = useState<any>({ flight_number: 'LA900', origin_airport_id: '', destination_airport_id: '', airline_id: '', departure_at: '', arrival_at: '', base_price_economy: 120, base_price_business: 220, base_price_first: 320, aircraft_model: 'Airbus A320', total_seats: 36 })
  const flightsQ = useQuery({ queryKey: ['admin-flights'], queryFn: async () => { const { data, error } = await supabase.from('flights').select('*, airline:airlines(name,code), origin:airports!flights_origin_airport_id_fkey(code,city), destination:airports!flights_destination_airport_id_fkey(code,city)').order('departure_at', { ascending: false }).limit(50); if (error) throw error; return data } })
  const airportsQ = useQuery({ queryKey: ['airports'], queryFn: async () => { const { data } = await supabase.from('airports').select('*').order('city'); return data || [] } })
  const airlinesQ = useQuery({ queryKey: ['airlines'], queryFn: async () => { const { data } = await supabase.from('airlines').select('*').order('name'); return data || [] } })

  const save = async () => {
    const payload = { ...form, status: 'scheduled', currency: 'USD', available_seats: Number(form.total_seats) }
    const { error } = await supabase.from('flights').insert(payload)
    if (error) alert(error.message)
    else { flightsQ.refetch(); alert('Vuelo creado') }
  }
  const remove = async (id: string) => {
    if (!confirm('Eliminar vuelo?')) return
    const { error } = await supabase.from('flights').delete().eq('id', id)
    if (error) alert(error.message)
    else flightsQ.refetch()
  }

  return <div className="space-y-4">
    <Card><h2 className="font-semibold mb-3">Crear vuelo</h2>
      <div className="grid md:grid-cols-4 gap-2">
        <div><Label>Aerolínea</Label><Select value={form.airline_id} onChange={(e: any) => setForm({ ...form, airline_id: e.target.value })}><option value="">Selecciona</option>{(airlinesQ.data || []).map((a: any) => <option key={a.id} value={a.id}>{a.name}</option>)}</Select></div>
        <div><Label>Número</Label><Input value={form.flight_number} onChange={(e: any) => setForm({ ...form, flight_number: e.target.value })} /></div>
        <div><Label>Origen</Label><Select value={form.origin_airport_id} onChange={(e: any) => setForm({ ...form, origin_airport_id: e.target.value })}><option value="">Selecciona</option>{(airportsQ.data || []).map((a: any) => <option key={a.id} value={a.id}>{a.city} ({a.code})</option>)}</Select></div>
        <div><Label>Destino</Label><Select value={form.destination_airport_id} onChange={(e: any) => setForm({ ...form, destination_airport_id: e.target.value })}><option value="">Selecciona</option>{(airportsQ.data || []).map((a: any) => <option key={a.id} value={a.id}>{a.city} ({a.code})</option>)}</Select></div>
        <div><Label>Salida</Label><Input type="datetime-local" value={form.departure_at} onChange={(e: any) => setForm({ ...form, departure_at: e.target.value })} /></div>
        <div><Label>Llegada</Label><Input type="datetime-local" value={form.arrival_at} onChange={(e: any) => setForm({ ...form, arrival_at: e.target.value })} /></div>
        <div><Label>Precio eco</Label><Input type="number" value={form.base_price_economy} onChange={(e: any) => setForm({ ...form, base_price_economy: Number(e.target.value) })} /></div>
        <div><Label>Asientos</Label><Input type="number" value={form.total_seats} onChange={(e: any) => setForm({ ...form, total_seats: Number(e.target.value) })} /></div>
      </div>
      <Button className="mt-3" onClick={save}>Guardar vuelo</Button>
    </Card>
    <Card><h2 className="font-semibold mb-3">Vuelos</h2>
      <div className="overflow-auto"><table className="w-full text-sm"><thead><tr className="text-left border-b"><th>Vuelo</th><th>Ruta</th><th>Salida</th><th>Estado</th><th>Precio</th><th></th></tr></thead><tbody>
        {(flightsQ.data || []).map((f: any) => <tr key={f.id} className="border-b last:border-0"><td>{f.airline?.code} {f.flight_number}</td><td>{f.origin?.code}-{f.destination?.code}</td><td>{new Date(f.departure_at).toLocaleString()}</td><td>{f.status}</td><td>USD {f.base_price_economy}</td><td><Button className="bg-red-600 hover:bg-red-700 px-2 py-1" onClick={() => remove(f.id)}>Eliminar</Button></td></tr>)}
      </tbody></table></div>
    </Card>
  </div>
}
