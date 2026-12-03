import { beforeEach, describe, expect, it, vi } from 'vitest'

const { rpc, from } = vi.hoisted(() => ({
  rpc: vi.fn(),
  from: vi.fn(),
}))
vi.mock('@/lib/supabase', () => ({ supabase: { rpc, from } }))

import { cancelBooking, checkinBooking, createBooking, processPayment, searchFlights } from '@/lib/api'

describe('api', () => {
  beforeEach(() => { rpc.mockReset(); from.mockReset() })

  it('searchFlights calls search_flights rpc with mapped params', async () => {
    rpc.mockResolvedValue({ data: [{ flight_id: '1' }], error: null })
    const res = await searchFlights({ origin: 'LIM', destination: 'CUZ', date: '2026-12-10', passengers: '2', seatClass: 'economy', sort: 'price_asc' })
    expect(rpc).toHaveBeenCalledWith('search_flights', expect.objectContaining({ p_origin: 'LIM', p_destination: 'CUZ', p_passengers: 2, p_seat_class: 'economy' }))
    expect(res).toHaveLength(1)
  })

  it('processPayment throws on rpc error', async () => {
    rpc.mockResolvedValue({ data: null, error: new Error('fail') })
    await expect(processPayment({ p_booking_id: 'b1' })).rejects.toThrow('fail')
  })

  it('searchFlights throws on rpc error', async () => {
    rpc.mockResolvedValue({ data: null, error: new Error('search failed') })
    await expect(searchFlights({ origin: 'LIM', destination: 'CUZ', date: '2026-12-10' })).rejects.toThrow('search failed')
  })

  it('createBooking throws on rpc error', async () => {
    rpc.mockResolvedValue({ data: null, error: new Error('booking failed') })
    await expect(createBooking({ p_flight_id: 'f1' })).rejects.toThrow('booking failed')
  })

  it('cancelBooking throws on rpc error', async () => {
    rpc.mockResolvedValue({ data: null, error: new Error('cancel failed') })
    await expect(cancelBooking('b1', 'u1')).rejects.toThrow('cancel failed')
  })

  it('checkinBooking throws on rpc error', async () => {
    rpc.mockResolvedValue({ data: null, error: new Error('checkin failed') })
    await expect(checkinBooking('b1', 'u1')).rejects.toThrow('checkin failed')
  })
})
