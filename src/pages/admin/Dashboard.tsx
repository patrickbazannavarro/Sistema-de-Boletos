import { useQuery } from '@tanstack/react-query'
import { supabase } from '@/lib/supabase'
import { Card } from '@/components/ui'
import { ResponsiveContainer, LineChart, Line, XAxis, YAxis, Tooltip, BarChart, Bar, CartesianGrid } from 'recharts'

export default function Dashboard(){
  const q = useQuery({queryKey:['admin-dashboard'], queryFn: async()=>{
    const {data,error} = await supabase.rpc('admin_dashboard', { p_days: 30 })
    if(error) throw error
    return data as any
  }})
  const d = q.data
  if(q.isLoading) return <Card>Cargando métricas...</Card>
  if(q.error) return <Card className="text-red-600">{(q.error as Error).message}</Card>
  return <div className="space-y-4">
    <div className="grid md:grid-cols-4 gap-3">
      <Card><div className="text-sm text-slate-500">Ingresos</div><div className="text-2xl font-bold">USD {Number(d?.totals?.revenue||0).toFixed(2)}</div></Card>
      <Card><div className="text-sm text-slate-500">Reservas</div><div className="text-2xl font-bold">{d?.totals?.bookings||0}</div></Card>
      <Card><div className="text-sm text-slate-500">Pagadas</div><div className="text-2xl font-bold">{d?.totals?.paid||0}</div></Card>
      <Card><div className="text-sm text-slate-500">Trabajos pendientes</div><div className="text-2xl font-bold">{d?.job_stats?.pending||0}</div></Card>
    </div>
    <Card><h2 className="font-semibold mb-2">Ventas por día</h2><div className="h-72"><ResponsiveContainer width="100%" height="100%"><LineChart data={d?.sales_by_day||[]}><CartesianGrid strokeDasharray="3 3"/><XAxis dataKey="day"/><YAxis/><Tooltip/><Line type="monotone" dataKey="revenue" stroke="#0284c7"/></LineChart></ResponsiveContainer></div></Card>
    <div className="grid md:grid-cols-2 gap-4">
      <Card><h2 className="font-semibold mb-2">Ocupación por vuelo</h2><div className="h-72"><ResponsiveContainer width="100%" height="100%"><BarChart data={d?.occupancy||[]}><CartesianGrid strokeDasharray="3 3"/><XAxis dataKey="flight_number"/><YAxis/><Tooltip/><Bar dataKey="occupancy_pct" fill="#0ea5e9"/></BarChart></ResponsiveContainer></div></Card>
      <Card><h2 className="font-semibold mb-2">Rutas más vendidas</h2><div className="space-y-2">{(d?.top_routes||[]).map((r:any)=><div key={r.route} className="flex justify-between text-sm border-b pb-1"><span>{r.label} ({r.route})</span><span>{r.bookings} / USD {Number(r.revenue).toFixed(2)}</span></div>)}</div></Card>
    </div>
  </div>
}
