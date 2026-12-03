import { createContext, useContext, useEffect, useMemo, useState } from 'react'
import type { PropsWithChildren } from 'react'
import { formatCurrency } from '@/lib/utils'
import { convertAmount, getUsdToPen, type CurrencyCode } from '@/lib/currency'

type CurrencyContextValue = {
  currency: CurrencyCode
  setCurrency: (currency: CurrencyCode) => void
  format: (amount: number, from?: string) => string
}

const CurrencyContext = createContext<CurrencyContextValue | null>(null)

export function CurrencyProvider({ children }: PropsWithChildren) {
  const [currency, setCurrencyState] = useState<CurrencyCode>(() => (localStorage.getItem('currency') === 'PEN' ? 'PEN' : 'USD'))
  const rate = getUsdToPen()

  useEffect(() => { localStorage.setItem('currency', currency) }, [currency])

  const value = useMemo<CurrencyContextValue>(() => ({
    currency,
    setCurrency: (next) => setCurrencyState(next),
    format: (amount, from = 'USD') => formatCurrency(convertAmount(amount, from, currency, rate), currency),
  }), [currency, rate])

  return <CurrencyContext.Provider value={value}>{children}</CurrencyContext.Provider>
}

export function useCurrency() {
  const ctx = useContext(CurrencyContext)
  if (!ctx) throw new Error('useCurrency debe usarse dentro de CurrencyProvider')
  return ctx
}
