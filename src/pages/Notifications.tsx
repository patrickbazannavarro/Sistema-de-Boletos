import { useQuery } from '@tanstack/react-query'
import { supabase } from '@/lib/supabase'
import { useAuth } from '@/context/AuthContext'
import { Card, Button } from '@/components/ui'

export default function Notifications(){
  const {user}=useAuth()
  const q=useQuery({queryKey:['notifications',user?.id], enabled:!!user, queryFn: async()=>{
    const {data,error}=await supabase.from('notifications').select('*').eq('user_id',user!.id).order('created_at',{ascending:false}).limit(100)
    if(error) throw error; return data
  }})
  const markRead=async(id:string)=>{ await supabase.from('notifications').update({read_at:new Date().toISOString()}).eq('id',id); q.refetch() }
  const markAll=async()=>{ await supabase.from('notifications').update({read_at:new Date().toISOString()}).eq('user_id',user!.id).is('read_at',null); q.refetch() }
  return <div className="space-y-4"><div className="flex justify-between items-center"><h1 className="text-2xl font-bold">Notificaciones</h1><Button className="bg-slate-200 text-slate-900 hover:bg-slate-300" onClick={markAll}>Marcar todas leídas</Button></div>
    {(q.data||[]).map((n:any)=>(<Card key={n.id} className={n.read_at?'opacity-70':''}><div className="flex justify-between gap-3"><div><div className="font-medium">{n.title}</div><div className="text-sm text-slate-600 dark:text-slate-300">{n.body}</div><div className="text-xs text-slate-500">{new Date(n.created_at).toLocaleString()}</div></div>{!n.read_at && <Button className="bg-slate-200 text-slate-900 hover:bg-slate-300" onClick={()=>markRead(n.id)}>Leída</Button>}</div></Card>))}
    {!q.isLoading && (q.data||[]).length===0 && <Card>No tienes notificaciones.</Card>}
  </div>
}
