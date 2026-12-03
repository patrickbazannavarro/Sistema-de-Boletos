import { useEffect, useState } from 'react'
import { Link, NavLink, useNavigate } from 'react-router-dom'
import { Bell, Moon, Plane, Sun, User } from 'lucide-react'
import { useTranslation } from 'react-i18next'
import { useAuth } from '@/context/AuthContext'
import { useCurrency } from '@/context/CurrencyContext'
import { supabase } from '@/lib/supabase'

export function Navbar() {
  const { user, profile, isAdmin, signOut } = useAuth()
  const { currency, setCurrency } = useCurrency()
  const { t, i18n } = useTranslation()
  const navigate = useNavigate()
  const [dark, setDark] = useState(() => localStorage.getItem('theme') === 'dark')
  const [unread, setUnread] = useState(0)

  useEffect(() => {
    document.documentElement.classList.toggle('dark', dark)
    localStorage.setItem('theme', dark ? 'dark' : 'light')
  }, [dark])

  useEffect(() => {
    if (!user) return
    supabase.from('notifications').select('id', { count: 'exact', head: true }).eq('user_id', user.id).is('read_at', null)
      .then(({ count }) => setUnread(count ?? 0))
    const ch = supabase.channel('nav-notifs')
      .on('postgres_changes', { event: 'INSERT', schema: 'public', table: 'notifications', filter: `user_id=eq.${user.id}` }, () => setUnread((n) => n + 1))
      .subscribe()
    return () => { supabase.removeChannel(ch) }
  }, [user])

  return (
    <header className="border-b bg-white/90 backdrop-blur dark:bg-slate-900/90 sticky top-0 z-40">
      <div className="mx-auto max-w-7xl px-4 py-3 flex items-center gap-4">
        <Link to="/" className="flex items-center gap-2 font-bold text-sky-700 dark:text-sky-400"><Plane size={20} />{t('appName')}</Link>
        <nav className="flex items-center gap-3 text-sm ml-4">
          <NavLink to="/flights" className={({isActive})=>isActive?'text-sky-600 font-medium':'hover:text-sky-600'}>{t('search')}</NavLink>
          {user && <NavLink to="/bookings" className={({isActive})=>isActive?'text-sky-600 font-medium':'hover:text-sky-600'}>{t('myBookings')}</NavLink>}
          {user && <NavLink to="/support" className={({isActive})=>isActive?'text-sky-600 font-medium':'hover:text-sky-600'}>{t('support')}</NavLink>}
          {isAdmin && <NavLink to="/admin" className={({isActive})=>isActive?'text-sky-600 font-medium':'hover:text-sky-600'}>{t('admin')}</NavLink>}
        </nav>
        <div className="ml-auto flex items-center gap-2">
          <button className="px-2 py-1 rounded hover:bg-slate-100 dark:hover:bg-slate-800 text-xs font-semibold" onClick={() => setCurrency(currency === 'USD' ? 'PEN' : 'USD')} title="Moneda (USD/PEN)">{currency}</button>
          <button className="p-2 rounded hover:bg-slate-100 dark:hover:bg-slate-800" onClick={() => i18n.changeLanguage(i18n.language === 'es' ? 'en' : 'es')} title={t('language')}>{i18n.language.toUpperCase()}</button>
          <button className="p-2 rounded hover:bg-slate-100 dark:hover:bg-slate-800" onClick={() => setDark(d => !d)} title={t('darkMode')}>{dark ? <Sun size={18}/> : <Moon size={18}/>}</button>
          {user && <Link to="/notifications" className="relative p-2 rounded hover:bg-slate-100 dark:hover:bg-slate-800"><Bell size={18}/>{unread>0 && <span className="absolute -top-1 -right-1 bg-red-500 text-white text-[10px] rounded-full px-1">{unread}</span>}</Link>}
          {user ? (
            <div className="flex items-center gap-2 text-sm">
              <span className="hidden sm:inline text-slate-600 dark:text-slate-300"><User size={14} className="inline"/> {profile?.full_name || user.email}</span>
              <button className="px-3 py-1.5 rounded bg-slate-200 dark:bg-slate-700 hover:bg-slate-300" onClick={async()=>{await signOut(); navigate('/')}}>{t('logout')}</button>
            </div>
          ) : (
            <div className="flex gap-2 text-sm">
              <Link to="/login" className="px-3 py-1.5 rounded hover:bg-slate-100 dark:hover:bg-slate-800">{t('login')}</Link>
              <Link to="/register" className="px-3 py-1.5 rounded bg-sky-600 text-white hover:bg-sky-700">{t('register')}</Link>
            </div>
          )}
        </div>
      </div>
    </header>
  )
}
