import { describe, expect, it } from 'vitest'
import { convertAmount, DEFAULT_USD_TO_PEN } from '@/lib/currency'

describe('currency', () => {
  it('keeps the same currency untouched', () => {
    expect(convertAmount(120, 'USD', 'USD')).toBe(120)
    expect(convertAmount(350, 'PEN', 'PEN')).toBe(350)
  })

  it('converts USD to PEN', () => {
    expect(convertAmount(100, 'USD', 'PEN', 3.75)).toBe(375)
  })

  it('converts PEN to USD with rounding', () => {
    expect(convertAmount(100, 'PEN', 'USD', 3.75)).toBe(26.67)
  })

  it('falls back to the default rate when the rate is invalid', () => {
    expect(convertAmount(10, 'USD', 'PEN', 0)).toBe(10 * DEFAULT_USD_TO_PEN)
  })
})
