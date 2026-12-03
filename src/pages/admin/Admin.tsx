import { NavLink, Route, Routes } from 'react-router-dom'
import { lazy } from 'react'

const Dashboard = lazy(()=>import('./Dashboard'))
const Flights = lazy(()=>import('./FlightsAdmin'))
const Bookings = lazy(()=>import('./BookingsAdmin'))
const Chats = lazy(()=>import('./ChatsAdmin'))
const Jobs = lazy(()=>import('./JobsAdmin'))

export default function Admin(){
  const link = ({isActive}:{isActive:boolean}) => 'px-3 py-2 rounded ' + (isActive?'bg-sky-600 text-white':'bg-slate-200 dark:bg-slate-800')
  return <div className="space-y-4">
    <h1 className="text-2xl font-bold">Panel de administración</h1>
    <nav className="flex gap-2 flex-wrap text-sm">
      <NavLink to="/admin" end className={link}>Dashboard</NavLink>
      <NavLink to="/admin/flights" className={link}>Vuelos</NavLink>
      <NavLink to="/admin/bookings" className={link}>Reservas</NavLink>
      <NavLink to="/admin/chats" className={link}>Chats</NavLink>
      <NavLink to="/admin/jobs" className={link}>Cola</NavLink>
    </nav>
    <Routes>
      <Route index element={<Dashboard/>} />
      <Route path="flights" element={<Flights/>} />
      <Route path="bookings" element={<Bookings/>} />
      <Route path="chats" element={<Chats/>} />
      <Route path="jobs" element={<Jobs/>} />
    </Routes>
  </div>
}
