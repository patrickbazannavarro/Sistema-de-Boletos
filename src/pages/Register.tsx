import { useState } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { supabase } from '@/lib/supabase'
import { Button, Card, Input, Label } from '@/components/ui'

export default function Register(){
  const [form,setForm]=useState({fullName:'',email:'',password:''}); const [msg,setMsg]=useState(''); const [error,setError]=useState(''); const [loading,setLoading]=useState(false)
  const nav=useNavigate()
  const onSubmit=async(e:React.FormEvent)=>{e.preventDefault(); setLoading(true); setError(''); setMsg('')
    const {data,error}=await supabase.auth.signUp({email:form.email,password:form.password,options:{data:{full_name:form.fullName}}})
    setLoading(false)
    if(error) return setError(error.message)
    if(data.session){ nav('/') } else { setMsg('Registro exitoso. Revisa tu correo si la confirmaci?n est? activada, o inicia sesión.') }
  }
  return <div className="max-w-md mx-auto"><Card><h1 className="text-2xl font-bold mb-4">Crear cuenta</h1>
    <form onSubmit={onSubmit} className="space-y-3">
      <div><Label>Nombre completo</Label><Input value={form.fullName} onChange={e=>setForm({...form,fullName:e.target.value})} required/></div>
      <div><Label>Correo</Label><Input type="email" value={form.email} onChange={e=>setForm({...form,email:e.target.value})} required/></div>
      <div><Label>contraseña</Label><Input type="password" minLength={6} value={form.password} onChange={e=>setForm({...form,password:e.target.value})} required/></div>
      {error && <p className="text-red-600 text-sm">{error}</p>}
      {msg && <p className="text-green-600 text-sm">{msg}</p>}
      <Button disabled={loading} className="w-full">{loading?'Creando...':'Registrarme'}</Button>
    </form>
    <p className="mt-4 text-sm">?Ya tienes cuenta? <Link to="/login" className="text-sky-600">Inicia sesión</Link></p>
  </Card></div>
}
