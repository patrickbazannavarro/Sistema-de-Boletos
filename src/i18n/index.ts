import i18n from 'i18next'
import { initReactI18next } from 'react-i18next'
import LanguageDetector from 'i18next-browser-languagedetector'

const resources = {
  es: { translation: {
    appName: 'AeroPerú', search: 'Buscar vuelos', login: 'Iniciar sesión', register: 'Registrarse', logout: 'Salir',
    myBookings: 'Mis reservas', support: 'Soporte', admin: 'Admin', notifications: 'Notificaciones',
    origin: 'Origen', destination: 'Destino', date: 'Fecha', returnDate: 'Retorno', passengers: 'Pasajeros', class: 'Clase',
    economy: 'Económica', business: 'Ejecutiva', first: 'Primera', findFlights: 'Buscar', noResults: 'No se encontraron vuelos',
    book: 'Reservar', pay: 'Pagar', cancel: 'Cancelar', checkin: 'Check-in', download: 'Descargar PDF',
    darkMode: 'Modo oscuro', language: 'Idioma', favorites: 'Favoritos',
  }},
  en: { translation: {
    appName: 'AeroPeru', search: 'Search flights', login: 'Login', register: 'Register', logout: 'Logout',
    myBookings: 'My bookings', support: 'Support', admin: 'Admin', notifications: 'Notifications',
    origin: 'Origin', destination: 'Destination', date: 'Date', returnDate: 'Return', passengers: 'Passengers', class: 'Class',
    economy: 'Economy', business: 'Business', first: 'First', findFlights: 'Search', noResults: 'No flights found',
    book: 'Book', pay: 'Pay', cancel: 'Cancel', checkin: 'Check-in', download: 'Download PDF',
    darkMode: 'Dark mode', language: 'Language', favorites: 'Favorites',
  }},
}

i18n.use(LanguageDetector).use(initReactI18next).init({
  resources, fallbackLng: 'es', interpolation: { escapeValue: false },
})

export default i18n
