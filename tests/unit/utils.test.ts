import { describe, expect, it } from 'vitest'
import { cn, formatCurrency } from '@/lib/utils'

describe('utils', () => {
  it('cn merges classes', () => {
    expect(cn('px-2', 'px-4', false && 'hidden')).toBe('px-4')
  })

  it('formatCurrency formats USD', () => {
    const out = formatCurrency(1234.5, 'USD')
    expect(out).toContain('1')
    expect(out).toMatch(/USD|\$/)
  })
})
