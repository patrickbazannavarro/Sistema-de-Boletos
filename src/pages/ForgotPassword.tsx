import { useState } from 'react'
import { supabase } from '@/lib/supabase'
import { Button, Card, Input, Label } from '@/components/ui'

export default function ForgotPassword(){
  const [email,setEmail]=useState(''); const [msg,setMsg]=useState(''); const [error,setError]=useState('')
  const onSubmit=async(e:React.FormEvent)=>{e.preventDefault(); setError(''); setMsg('')
    const {error}=await supabase.auth.resetPasswordForEmail(email,{redirectTo: window.location.origin + '/login'})
    if(error) setError(error.message); else setMsg('Si el correo existe, recibirás instrucciones para restablecer tu contraseña.')
  }
  return <div className="max-w-md mx-auto"><Card><h1 className="text-2xl font-bold mb-4">Recuperar contraseña</h1>
    <form onSubmit={onSubmit} className="space-y-3">
      <div><Label>Correo</Label><Input type="email" value={email} onChange={e=>setEmail(e.target.value)} required/></div>
      {error && <p className="text-red-600 text-sm">{error}</p>}
      {msg && <p className="text-green-600 text-sm">{msg}</p>}
      <Button className="w-full">Enviar enlace</Button>
    </form></Card></div>
}
