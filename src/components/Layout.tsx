import { Outlet } from 'react-router-dom'
import { Navbar } from './Navbar'

export function Layout() {
  return (
    <div className="min-h-screen bg-slate-50 text-slate-900 dark:bg-slate-950 dark:text-slate-100">
      <Navbar />
      <main className="mx-auto max-w-7xl px-4 py-6"><Outlet /></main>
      <footer className="border-t py-6 text-center text-sm text-slate-500">© {new Date().getFullYear()} AeroPerú. Sistema de venta de boletos.</footer>
    </div>
  )
}
