export type CurrencyCode = 'USD' | 'PEN'

export const DEFAULT_USD_TO_PEN = 3.75

export function getUsdToPen() {
  const raw = Number(import.meta.env?.VITE_USD_TO_PEN)
  return Number.isFinite(raw) && raw > 0 ? raw : DEFAULT_USD_TO_PEN
}

export function convertAmount(amount: number, from = 'USD', to: CurrencyCode = 'USD', usdToPen = DEFAULT_USD_TO_PEN) {
  const value = Number(amount) || 0
  const fromCode: CurrencyCode = from === 'PEN' ? 'PEN' : 'USD'
  if (fromCode === to) return value
  const rate = Number(usdToPen) > 0 ? Number(usdToPen) : DEFAULT_USD_TO_PEN
  const converted = to === 'PEN' ? value * rate : value / rate
  return Math.round(converted * 100) / 100
}
