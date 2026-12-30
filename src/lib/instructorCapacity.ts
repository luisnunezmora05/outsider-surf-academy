// Server-only. Lessons (class_types.category = 'lesson') share one pool of instructors per time slot.
//
// How a booking uses instructors:
// - exclusive slot (private, semi-private): every booking takes its own instructor
// - shared slot (group): one instructor for the whole group session, however many people joined
//
// With 2 instructors, one time slot can hold e.g. 2 privates, or 1 private + 1 semi-private,
// or 1 private + the group session, but never 3 sessions.
import { supabase } from './supabase'
import type { DbClassType } from './classTypeHelpers'

export const INSTRUCTORS_PER_SLOT = 2

export type SlotMode = 'exclusive' | 'shared'

export interface LessonBookingRow {
  classTypeId: string
  time: string // HH:MM
  participants: number
}

export interface LessonContext {
  lessonIds: Set<string>
  bookings: LessonBookingRow[]
  modeOf: (classTypeId: string, time: string) => SlotMode
}

export function isLesson(classType: Pick<DbClassType, 'category'> | null | undefined): boolean {
  return classType?.category === 'lesson'
}

/** Loads every pending/confirmed lesson booking on a date plus each lesson's slot mode, in 3 queries. */
export async function loadLessonContext(
  date: string,
  isoDow: number,
  classTypes: Pick<DbClassType, 'id' | 'category'>[],
): Promise<LessonContext | null> {
  const lessonIds = new Set(classTypes.filter(isLesson).map(ct => ct.id))
  if (lessonIds.size === 0) return { lessonIds, bookings: [], modeOf: () => 'exclusive' }
  const ids = [...lessonIds]

  const [bookingsRes, weeklyRes, dateRes] = await Promise.all([
    supabase.from('bookings').select('class_type_id, start_time, participants')
      .in('class_type_id', ids).eq('booking_date', date).in('status', ['pending', 'confirmed']),
    supabase.from('weekly_slots').select('class_type_id, start_time, booking_mode')
      .in('class_type_id', ids).eq('day_of_week', isoDow),
    supabase.from('tour_slots').select('class_type_id, start_time, booking_mode')
      .in('class_type_id', ids).eq('slot_date', date),
  ])
  if (bookingsRes.error || weeklyRes.error || dateRes.error) return null

  // Date-specific slots override the weekly template for that class type (same rule as availability).
  const typesWithDateSlots = new Set((dateRes.data ?? []).map(r => r.class_type_id))
  const modes = new Map<string, SlotMode>()
  for (const r of [...(weeklyRes.data ?? []).filter(r => !typesWithDateSlots.has(r.class_type_id)), ...(dateRes.data ?? [])]) {
    modes.set(`${r.class_type_id}|${String(r.start_time).slice(0, 5)}`, r.booking_mode === 'shared' ? 'shared' : 'exclusive')
  }

  return {
    lessonIds,
    bookings: (bookingsRes.data ?? []).map(b => ({
      classTypeId: b.class_type_id,
      time: String(b.start_time).slice(0, 5),
      participants: Number(b.participants ?? 0),
    })),
    modeOf: (classTypeId, time) => modes.get(`${classTypeId}|${time}`) ?? 'exclusive',
  }
}

/** Instructors already committed at a time slot by the given lesson bookings. */
export function instructorsUsed(rows: LessonBookingRow[], time: string, modeOf: LessonContext['modeOf']): number {
  let used = 0
  const sharedSessions = new Set<string>()
  for (const r of rows) {
    if (r.time !== time || r.participants <= 0) continue
    if (modeOf(r.classTypeId, time) === 'shared') sharedSessions.add(r.classTypeId)
    else used++
  }
  return used + sharedSessions.size
}
