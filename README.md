# AeroPerú

Sistema completo de venta de boletos de avión (React + Vite + TypeScript + Supabase).

## Stack
- Frontend: React 19, Vite, TypeScript, Tailwind v4, React Router, TanStack Query, i18next
- Backend: Supabase (Postgres, Auth, RLS, RPC, Realtime)
- Worker: Node/TS con polling de `job_queue`
- Tests: Vitest (unit/db) + Playwright (e2e)

## Requisitos
- Node.js 20+
- npm
- Proyecto Supabase

## Setup rápido
1. Instalar dependencias:
   ```bash
   npm install
   ```
2. Crear `.env` desde `.env.example` y completar credenciales.
3. En Supabase SQL Editor, ejecutar en orden:
   - `supabase/schema.sql`
   - `supabase/seed.sql`
4. Crear usuarios en Supabase Auth:
   - `admin@aeroperu.com` / `Admin123!` (trigger lo promueve a admin)
   - opcional: `demo@aeroperu.com`
5. Verificar configuración:
   ```bash
   npm run setup:check
   ```

## Ejecutar
```bash
npm run dev      # frontend
npm run worker   # worker de cola (requiere SERVICE_ROLE_KEY)
```

## Tests
```bash
npm run test      # unitarios
npm run test:db   # integración DB (requiere Supabase + TEST_USER_EMAIL/PASSWORD)
npm run test:e2e  # smoke e2e
npm run lint
npm run build
```

## Estructura clave
- `src/` frontend (pages, components, lib/api, context)
- `supabase/schema.sql` esquema, RPC, RLS, realtime
- `supabase/seed.sql` datos de ejemplo
- `worker/src/` worker y proveedores de correo
- `tests/unit`, `tests/db`, `tests/e2e`

## Notas
- Pagos son simulados (`process_payment_simulated`).
- Worker usa `SUPABASE_SERVICE_ROLE_KEY`; nunca exponerla en frontend.
- `job_queue` maneja confirmación, recordatorios, expiración y reembolsos.
