export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[]

export type Database = {
  public: {
    Tables: {
      profiles: { Row: { id: string; email: string; full_name: string; phone: string|null; document_type: string|null; document_number: string|null; role: 'customer'|'admin'; locale: string; dark_mode: boolean; miles: number; created_at: string; updated_at: string }; Insert: Partial<Database['public']['Tables']['profiles']['Row']> & {id:string; email:string}; Update: Partial<Database['public']['Tables']['profiles']['Row']>; Relationships: [] }
      airports: { Row: { id: string; code: string; name: string; city: string; country: string; timezone: string; created_at: string }; Insert: Partial<Database['public']['Tables']['airports']['Row']> & {code:string;name:string;city:string;country:string}; Update: Partial<Database['public']['Tables']['airports']['Row']>; Relationships: [] }
      airlines: { Row: { id: string; code: string; name: string; logo_url: string|null; created_at: string }; Insert: Partial<Database['public']['Tables']['airlines']['Row']> & {code:string;name:string}; Update: Partial<Database['public']['Tables']['airlines']['Row']>; Relationships: [] }
      flights: { Row: { id: string; airline_id: string; flight_number: string; origin_airport_id: string; destination_airport_id: string; departure_at: string; arrival_at: string; status: 'scheduled'|'delayed'|'cancelled'|'boarding'|'departed'|'arrived'; base_price_economy: number; base_price_business: number; base_price_first: number; currency: string; aircraft_model: string; total_seats: number; available_seats: number; created_at: string; updated_at: string }; Insert: any; Update: any; Relationships: [] }
      seats: { Row: { id: string; flight_id: string; seat_number: string; seat_class: 'economy'|'business'|'first'; price: number; is_available: boolean; created_at: string }; Insert: any; Update: any; Relationships: [] }
      bookings: { Row: { id: string; booking_code: string; user_id: string; flight_id: string; return_flight_id: string|null; status: 'pending'|'paid'|'cancelled'|'refunded'|'expired'|'checked_in'; total_amount: number; currency: string; contact_email: string; contact_phone: string|null; coupon_id: string|null; discount_amount: number; expires_at: string|null; paid_at: string|null; cancelled_at: string|null; created_at: string; updated_at: string }; Insert: any; Update: any; Relationships: [] }
      booking_passengers: { Row: { id: string; booking_id: string; first_name: string; last_name: string; document_type: string; document_number: string; birth_date: string; nationality: string|null; seat_id: string|null; return_seat_id: string|null; created_at: string }; Insert: any; Update: any; Relationships: [] }
      payments: { Row: { id: string; booking_id: string; user_id: string; amount: number; currency: string; status: 'pending'|'paid'|'failed'|'refunded'; provider: string; idempotency_key: string; card_last4: string|null; card_brand: string|null; failure_reason: string|null; paid_at: string|null; refunded_at: string|null; created_at: string; updated_at: string }; Insert: any; Update: any; Relationships: [] }
      tickets: { Row: { id: string; booking_id: string; ticket_number: string; qr_code: string; pdf_url: string|null; issued_at: string; created_at: string }; Insert: any; Update: any; Relationships: [] }
      notifications: { Row: { id: string; user_id: string; type: string; title: string; body: string; data: Json; read_at: string|null; created_at: string }; Insert: any; Update: any; Relationships: [] }
      conversations: { Row: { id: string; customer_id: string; admin_id: string|null; subject: string; status: 'open'|'closed'; last_message_at: string; created_at: string; updated_at: string }; Insert: any; Update: any; Relationships: [] }
      messages: { Row: { id: string; conversation_id: string; sender_id: string; sender_role: 'customer'|'admin'; body: string; created_at: string }; Insert: any; Update: any; Relationships: [] }
      job_queue: { Row: { id: string; type: string; payload: Json; status: 'pending'|'processing'|'completed'|'failed'; attempts: number; max_attempts: number; run_at: string; last_error: string|null; locked_at: string|null; locked_by: string|null; completed_at: string|null; created_at: string; updated_at: string }; Insert: any; Update: any; Relationships: [] }
      coupons: { Row: { id: string; code: string; description: string|null; discount_type: 'percent'|'fixed'; discount_value: number; min_amount: number; max_uses: number|null; used_count: number; starts_at: string; expires_at: string|null; active: boolean; created_at: string }; Insert: any; Update: any; Relationships: [] }
      favorites: { Row: { id: string; user_id: string; flight_id: string; created_at: string }; Insert: any; Update: any; Relationships: [] }
      baggage_options: { Row: { id: string; code: string; name: string; weight_kg: number; price: number; active: boolean }; Insert: any; Update: any; Relationships: [] }
      booking_baggage: { Row: { id: string; booking_id: string; passenger_id: string; baggage_option_id: string; quantity: number; unit_price: number; created_at: string }; Insert: any; Update: any; Relationships: [] }
      checkins: { Row: { id: string; booking_id: string; checked_in_at: string; boarding_pass_code: string }; Insert: any; Update: any; Relationships: [] }
    }
    Functions: {
      search_flights: { Args: Record<string, unknown>; Returns: any[] }
      create_booking_atomic: { Args: Record<string, unknown>; Returns: Json }
      process_payment_simulated: { Args: Record<string, unknown>; Returns: Json }
      cancel_booking: { Args: Record<string, unknown>; Returns: Json }
      expire_pending_bookings: { Args: Record<string, never>; Returns: number }
      claim_jobs: { Args: { p_worker_id: string; p_limit?: number }; Returns: Database['public']['Tables']['job_queue']['Row'][] }
      complete_job: { Args: { p_job_id: string }; Returns: void }
      fail_job: { Args: { p_job_id: string; p_error: string }; Returns: void }
      retry_job: { Args: { p_job_id: string }; Returns: void }
      checkin_booking: { Args: { p_booking_id: string; p_user_id: string }; Returns: Json }
      admin_dashboard: { Args: { p_days?: number }; Returns: Json }
    }
    Enums: {
      user_role: 'customer'|'admin'
      booking_status: 'pending'|'paid'|'cancelled'|'refunded'|'expired'|'checked_in'
      payment_status: 'pending'|'paid'|'failed'|'refunded'
    }
  }
}
