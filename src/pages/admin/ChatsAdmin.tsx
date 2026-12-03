import { useEffect, useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { supabase } from '@/lib/supabase'
import { useAuth } from '@/context/AuthContext'
import { Card, Button, Input } from '@/components/ui'

export default function ChatsAdmin(){
  const {user}=useAuth(); const [active,setActive]=useState(''); const [text,setText]=useState('')
  const convQ=useQuery({queryKey:['admin-conversations'], queryFn: async()=>{const {data,error}=await supabase.from('conversations').select('*, customer:profiles!conversations_customer_id_fkey(full_name,email)').order('last_message_at',{ascending:false}); if(error) throw error; return data}})
  const msgsQ=useQuery({queryKey:['admin-messages',active], enabled:!!active, queryFn: async()=>{const {data,error}=await supabase.from('messages').select('*').eq('conversation_id',active).order('created_at',{ascending:true}); if(error) throw error; return data}})
  useEffect(()=>{ if(active){ const ch=supabase.channel('admin-msgs-'+active).on('postgres_changes',{event:'INSERT',schema:'public',table:'messages',filter:'conversation_id=eq.'+active},()=>msgsQ.refetch()).subscribe(); return ()=>{supabase.removeChannel(ch)} } },[active])
  const send=async()=>{ if(!user||!active||!text.trim()) return; await supabase.from('messages').insert({conversation_id:active,sender_id:user.id,sender_role:'admin',body:text.trim()}); await supabase.from('conversations').update({admin_id:user.id,last_message_at:new Date().toISOString()}).eq('id',active); setText(''); msgsQ.refetch(); convQ.refetch() }
  return <div className="grid md:grid-cols-3 gap-4"><Card><h2 className="font-semibold mb-2">Bandeja</h2>{(convQ.data||[]).map((c:any)=><button key={c.id} onClick={()=>setActive(c.id)} className={'w-full text-left p-2 border rounded mb-2 '+(active===c.id?'bg-sky-50 dark:bg-sky-950':'')}><div className="text-sm font-medium">{c.customer?.full_name||c.customer?.email}</div><div className="text-xs text-slate-500">{c.subject}</div></button>)}</Card>
  <Card className="md:col-span-2 flex flex-col min-h-[400px]"><div className="flex-1 overflow-auto space-y-2 border rounded p-3 bg-slate-50 dark:bg-slate-950">{(msgsQ.data||[]).map((m:any)=><div key={m.id} className={'max-w-[80%] p-2 rounded text-sm '+(m.sender_role==='admin'?'ml-auto bg-sky-600 text-white':'bg-white dark:bg-slate-800 border')}>{m.body}</div>)}</div><div className="mt-2 flex gap-2"><Input value={text} onChange={e=>setText(e.target.value)} onKeyDown={e=>{if(e.key==='Enter') send()}}/><Button onClick={send}>Responder</Button></div></Card></div>
}
