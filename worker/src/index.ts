import 'dotenv/config'
import { createClient } from '@supabase/supabase-js'
import { processJob } from './processors'

const url = process.env.VITE_SUPABASE_URL || process.env.SUPABASE_URL
const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY
if (!url || !serviceKey) {
  console.error('Faltan VITE_SUPABASE_URL/SUPABASE_URL o SUPABASE_SERVICE_ROLE_KEY en .env')
  process.exit(1)
}

const supabase = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } })
const WORKER_ID = process.env.WORKER_ID || `worker-${process.pid}`
const POLL_MS = Number(process.env.WORKER_POLL_INTERVAL_MS || 5000)
const BATCH = Number(process.env.WORKER_BATCH_SIZE || 10)

async function loop() {
  const { data: jobs, error } = await supabase.rpc('claim_jobs', { p_worker_id: WORKER_ID, p_limit: BATCH })
  if (error) { console.error('[worker] claim_jobs error', error.message); return }
  if (!jobs?.length) return
  for (const job of jobs) {
    try {
      console.log(`[worker] procesando ${job.type} ${job.id}`)
      await processJob(supabase, job)
      await supabase.rpc('complete_job', { p_job_id: job.id })
      console.log(`[worker] completado ${job.id}`)
    } catch (e: any) {
      console.error(`[worker] fallo ${job.id}`, e?.message || e)
      await supabase.rpc('fail_job', { p_job_id: job.id, p_error: String(e?.message || e) })
    }
  }
}

console.log(`[worker] iniciado ${WORKER_ID} poll=${POLL_MS}ms batch=${BATCH}`)
setInterval(() => { loop().catch(e => console.error('[worker] loop error', e)) }, POLL_MS)
loop().catch(e => console.error(e))
