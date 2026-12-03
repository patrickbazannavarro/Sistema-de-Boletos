import 'dotenv/config'
import { createClient } from '@supabase/supabase-js'
import fs from 'node:fs'
import path from 'node:path'

const required = ['VITE_SUPABASE_URL', 'VITE_SUPABASE_ANON_KEY']
const optional = ['SUPABASE_SERVICE_ROLE_KEY', 'MAIL_PROVIDER', 'WORKER_POLL_INTERVAL_MS']
let ok = true

// Compat: aceptar NEXT_PUBLIC_* si VITE_* no están definidos
if (!process.env.VITE_SUPABASE_URL && process.env.NEXT_PUBLIC_SUPABASE_URL) process.env.VITE_SUPABASE_URL = process.env.NEXT_PUBLIC_SUPABASE_URL
if (!process.env.VITE_SUPABASE_ANON_KEY && process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY) process.env.VITE_SUPABASE_ANON_KEY = process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY

for (const k of required) {
  if (!process.env[k] || process.env[k]?.includes('TU-PROYECTO') || process.env[k]?.includes('tu-anon-key')) {
    console.error(`[FAIL] ${k} faltante o placeholder`)
    ok = false
  } else {
    console.log(`[OK] ${k}`)
  }
}
for (const k of optional) console.log(`[INFO] ${k}=${process.env[k] ? 'definido' : 'no definido'}`)

const envPath = path.resolve('.env')
console.log(`[INFO] .env ${fs.existsSync(envPath) ? 'encontrado' : 'no encontrado'}`)

const url = process.env.VITE_SUPABASE_URL
const key = process.env.VITE_SUPABASE_ANON_KEY
if (url && key && !url.includes('TU-PROYECTO')) {
  const supabase = createClient(url, key, { auth: { persistSession: false } })
  const { error } = await supabase.from('airports').select('code').limit(1)
  if (error) { console.error('[FAIL] Conexión/consulta Supabase:', error.message); ok = false }
  else console.log('[OK] Consulta Supabase airports')
} else {
  console.warn('[WARN] Supabase no configurado; se omitió prueba de conexión')
}

if (!ok) process.exit(1)
console.log('Setup check OK')
