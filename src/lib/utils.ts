import { clsx, type ClassValue } from 'clsx'
import { twMerge } from 'tailwind-merge'

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs))
}

export function formatCurrency(amount: number, currency = 'USD') {
  return new Intl.NumberFormat('es-PE', { style: 'currency', currency }).format(amount)
}

export function formatDate(value: string | Date, opts?: Intl.DateTimeFormatOptions) {
  const d = typeof value === 'string' ? new Date(value) : value
  return new Intl.DateTimeFormat('es-PE', { dateStyle: 'medium', timeStyle: 'short', ...opts }).format(d)
}
