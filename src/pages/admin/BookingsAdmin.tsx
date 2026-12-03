import { useQuery } from '@tanstack/react-query'
import { useState } from 'react'
import { supabase } from '@/lib/supabase'
import { Button, Card, Select } from '@/components/ui'
import { formatCurrency } from '@/lib/utils'

export default function BookingsAdmin() {
  const [status, setStatus] = useState('')
  const q = useQuery({
    queryKey: ['admin-bookings', status],
    queryFn: async () => {
      let req = supabase.from('bookings').select('*, profiles(full_name,email), flight:flights(flight_number)').order('created_at', { ascending: false }).limit(100)
      if (status) req = req.eq('status', status)
      const { data, error } = await req
      if (error) throw error
      return data
    },
  })
  const refund = async (id: string) => {
    const booking: any = q.data?.find((b: any) => b.id === id)
    const { error } = await supabase.rpc('cancel_booking', { p_booking_id: id, p_user_id: booking?.user_id, p_reason: 'Reembolso por admin' })
    if (error) alert(error.message)
    else q.refetch()
  }
  return <div className="space-y-4">
    <Card className="flex gap-3 items-center"><div className="font-semibold">Filtro estado</div><Select value={status} onChange={(e: any) => setStatus(e.target.value)} className="max-w-xs"><option value="">Todos</option><option value="pending">pending</option><option value="paid">paid</option><option value="cancelled">cancelled</option><option value="refunded">refunded</option><option value="expired">expired</option></Select></Card>
    <Card className="overflow-auto"><table className="w-full text-sm"><thead><tr className="text-left border-b"><th>Código</th><th>Cliente</th><th>Vuelo</th><th>Estado</th><th>Total</th><th></th></tr></thead><tbody>
      {(q.data || []).map((b: any) => <tr key={b.id} className="border-b last:border-0"><td>{b.booking_code}</td><td>{b.profiles?.full_name || b.profiles?.email}</td><td>{b.flight?.flight_number}</td><td>{b.status}</td><td>{formatCurrency(Number(b.total_amount), b.currency)}</td><td>{b.status === 'paid' && <Button className="px-2 py-1" onClick={() => refund(b.id)}>Reembolsar</Button>}</td></tr>)}
    </tbody></table></Card>
  </div>
}
