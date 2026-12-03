import { useEffect, useState } from 'react'
import { useQuery } from '@tanstack/react-query'
import { supabase } from '@/lib/supabase'
import { useAuth } from '@/context/AuthContext'
import { Card, Button, Input } from '@/components/ui'

export default function Support() {
  const { user, profile } = useAuth()
  const [active, setActive] = useState('')
  const [text, setText] = useState('')

  const convQ = useQuery({
    queryKey: ['conversations', user?.id],
    enabled: !!user,
    queryFn: async () => {
      const { data, error } = await supabase.from('conversations').select('*').order('last_message_at', { ascending: false })
      if (error) throw error
      return data
    },
  })

  const msgsQ = useQuery({
    queryKey: ['messages', active],
    enabled: !!active,
    queryFn: async () => {
      const { data, error } = await supabase.from('messages').select('*').eq('conversation_id', active).order('created_at', { ascending: true })
      if (error) throw error
      return data
    },
  })

  useEffect(() => { if (!active && convQ.data?.[0]) setActive(convQ.data[0].id) }, [convQ.data, active])

  useEffect(() => {
    if (!active) return
    const ch = supabase.channel('msgs-' + active)
      .on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'messages', filter: 'conversation_id=eq.' + active }, () => { msgsQ.refetch(); convQ.refetch() })
      .subscribe()
    return () => { supabase.removeChannel(ch) }
  }, [active])

  const createConv = async () => {
    if (!user) return
    const { data, error } = await supabase.from('conversations').insert({ customer_id: user.id, subject: 'Soporte de reserva' }).select().single()
    if (!error && data) { setActive(data.id); convQ.refetch() }
  }

  const send = async () => {
    if (!user || !active || !text.trim()) return
    const { error } = await supabase.from('messages').insert({ conversation_id: active, sender_id: user.id, sender_role: profile?.role === 'admin' ? 'admin' : 'customer', body: text.trim() })
    if (!error) { await supabase.from('conversations').update({ last_message_at: new Date().toISOString() }).eq('id', active); setText(''); msgsQ.refetch(); convQ.refetch() }
  }

  return (
    <div className="grid md:grid-cols-3 gap-4">
      <Card className="md:col-span-1">
        <div className="flex justify-between items-center mb-3"><h2 className="font-semibold">Conversaciones</h2><Button onClick={createConv}>Nueva</Button></div>
        <div className="space-y-2">{(convQ.data || []).map((c: any) => (
          <button key={c.id} onClick={() => setActive(c.id)} className={'w-full text-left p-2 rounded border ' + (active === c.id ? 'bg-sky-50 dark:bg-sky-950 border-sky-300' : 'dark:border-slate-700')}>
            <div className="font-medium text-sm">{c.subject}</div>
            <div className="text-xs text-slate-500">{new Date(c.last_message_at).toLocaleString()} · {c.status}</div>
          </button>
        ))}</div>
      </Card>
      <Card className="md:col-span-2 flex flex-col min-h-[400px]">
        <h2 className="font-semibold mb-3">Chat de soporte</h2>
        <div className="flex-1 space-y-2 overflow-auto border rounded p-3 bg-slate-50 dark:bg-slate-950">
          {(msgsQ.data || []).map((m: any) => (
            <div key={m.id} className={'max-w-[80%] p-2 rounded text-sm ' + (m.sender_id === user?.id ? 'ml-auto bg-sky-600 text-white' : 'bg-white dark:bg-slate-800 border dark:border-slate-700')}>
              <div>{m.body}</div>
              <div className="text-[10px] opacity-70 mt-1">{new Date(m.created_at).toLocaleString()}</div>
            </div>
          ))}
          {active && (msgsQ.data || []).length === 0 && <div className="text-sm text-slate-500">Escribe tu mensaje para iniciar.</div>}
        </div>
        <div className="mt-3 flex gap-2">
          <Input value={text} onChange={e => setText(e.target.value)} placeholder="Escribe un mensaje..." onKeyDown={e => { if (e.key === 'Enter') send() }} />
          <Button onClick={send}>Enviar</Button>
        </div>
      </Card>
    </div>
  )
}
