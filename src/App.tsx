import { Suspense, lazy } from 'react'
import { Route, Routes } from 'react-router-dom'
import { AuthProvider } from '@/context/AuthContext'
import { CurrencyProvider } from '@/context/CurrencyContext'
import { Layout } from '@/components/Layout'
import { ProtectedRoute, AdminRoute } from '@/components/ProtectedRoute'

const Home = lazy(()=>import('@/pages/Home'))
const Login = lazy(()=>import('@/pages/Login'))
const Register = lazy(()=>import('@/pages/Register'))
const ForgotPassword = lazy(()=>import('@/pages/ForgotPassword'))
const FlightDetail = lazy(()=>import('@/pages/FlightDetail'))
const Bookings = lazy(()=>import('@/pages/Bookings'))
const BookingDetail = lazy(()=>import('@/pages/BookingDetail'))
const Notifications = lazy(()=>import('@/pages/Notifications'))
const Support = lazy(()=>import('@/pages/Support'))
const Admin = lazy(()=>import('@/pages/admin/Admin'))

export default function App(){
  return <CurrencyProvider>
    <AuthProvider>
      <Suspense fallback={<div className="p-8 text-center">Cargando...</div>}>
        <Routes>
          <Route element={<Layout/>}>
            <Route path="/" element={<Home/>} />
            <Route path="/flights" element={<Home/>} />
            <Route path="/flights/:id" element={<FlightDetail/>} />
            <Route path="/login" element={<Login/>} />
            <Route path="/register" element={<Register/>} />
            <Route path="/forgot-password" element={<ForgotPassword/>} />
            <Route element={<ProtectedRoute/>}>
              <Route path="/bookings" element={<Bookings/>} />
              <Route path="/bookings/:id" element={<BookingDetail/>} />
              <Route path="/notifications" element={<Notifications/>} />
              <Route path="/support" element={<Support/>} />
            </Route>
            <Route element={<AdminRoute/>}>
              <Route path="/admin/*" element={<Admin/>} />
            </Route>
          </Route>
        </Routes>
      </Suspense>
    </AuthProvider>
  </CurrencyProvider>
}
