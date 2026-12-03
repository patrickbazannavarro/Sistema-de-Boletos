import { useState } from 'react'
import { Link, useLocation, useNavigate } from 'react-router-dom'
import { supabase } from '@/lib/supabase'
import { Button, Card, Input, Label } from '@/components/ui'

export default function Login(){
  const [email,setEmail]=useState(''); const [password,setPassword]=useState(''); const [error,setError]=useState(''); const [loading,setLoading]=useState(false)
  const nav=useNavigate(); const loc=useLocation() as any
  const onSubmit=async(e:React.FormEvent)=>{e.preventDefault(); setLoading(true); setError('');
    const {error}=await supabase.auth.signInWithPassword({email,password}); setLoading(false)
    if(error) setError(error.message); else nav(loc.state?.from?.pathname || '/')
  }
  return <div className="max-w-md mx-auto"><Card><h1 className="text-2xl font-bold mb-4">Iniciar sesión</h1>
    <form onSubmit={onSubmit} className="space-y-3">
      <div><Label>Correo</Label><Input type="email" value={email} onChange={e=>setEmail(e.target.value)} required/></div>
      <div><Label>contraseña</Label><Input type="password" value={password} onChange={e=>setPassword(e.target.value)} required/></div>
      {error && <p className="text-red-600 text-sm">{error}</p>}
      <Button disabled={loading} className="w-full">{loading?'Ingresando...':'Ingresar'}</Button>
    </form>
    <div className="mt-4 text-sm flex justify-between"><Link to="/forgot-password" className="text-sky-600">?Olvidaste tu contraseña?</Link><Link to="/register" className="text-sky-600">Crear cuenta</Link></div>
  </Card></div>
}
