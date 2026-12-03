import { useQuery } from '@tanstack/react-query'
import { supabase } from '@/lib/supabase'
import { Card, Button, Badge } from '@/components/ui'

export default function JobsAdmin(){
  const q=useQuery({queryKey:['admin-jobs'], queryFn: async()=>{const {data,error}=await supabase.from('job_queue').select('*').order('created_at',{ascending:false}).limit(100); if(error) throw error; return data}, refetchInterval: 5000})
  const retry=async(id:string)=>{ const {error}=await supabase.rpc('retry_job',{p_job_id:id}); if(error) alert(error.message); else q.refetch() }
  const stats = (q.data||[]).reduce((acc:any,j:any)=>{acc[j.status]=(acc[j.status]||0)+1; return acc},{})
  return <div className="space-y-4">
    <div className="grid md:grid-cols-4 gap-3">{['pending','processing','completed','failed'].map(s=><Card key={s}><div className="text-sm text-slate-500">{s}</div><div className="text-2xl font-bold">{stats[s]||0}</div></Card>)}</div>
    <Card className="overflow-auto"><table className="w-full text-sm"><thead><tr className="text-left border-b"><th>Tipo</th><th>Estado</th><th>Intentos</th><th>Run at</th><th>Error</th><th></th></tr></thead><tbody>
      {(q.data||[]).map((j:any)=><tr key={j.id} className="border-b last:border-0 align-top"><td>{j.type}</td><td><Badge>{j.status}</Badge></td><td>{j.attempts}/{j.max_attempts}</td><td>{new Date(j.run_at).toLocaleString()}</td><td className="max-w-xs truncate" title={j.last_error||''}>{j.last_error}</td><td>{j.status==='failed' && <Button className="px-2 py-1" onClick={()=>retry(j.id)}>Reintentar</Button>}</td></tr>)}
    </tbody></table></Card>
  </div>
}
