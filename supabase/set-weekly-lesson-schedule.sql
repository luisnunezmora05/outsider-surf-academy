-- Lesson catalog + weekly schedule for the three lesson products (December 2026).
-- Run this in the Supabase SQL editor. Safe to re-run.
--
-- Product        Price/person  People per booking  Per time slot                 Duration
-- private-surf   $80           1                   1 booking  (exclusive)       90 min
-- semi-private   $65           2–3                 1 booking  (exclusive, ≤3)   90 min
-- group          $50           1–4                 4 people   (shared)          90 min
--
-- Schedule (all three): Monday–Sunday at 8:00 AM, 10:00 AM, 1:00 PM, 3:00 PM.
-- day_of_week is ISO: 1 = Monday … 7 = Sunday.

begin;

update class_types set
  name = 'Private Surf Lesson',
  price_per_person = 80, price_tiers = null,
  min_participants_per_booking = 1, max_participants_per_booking = 1, max_capacity = 1,
  duration_minutes = 90,
  description = 'One-on-one lesson with your own instructor: the fastest way to progress, ideal if you are nervous or want focused coaching.',
  included = ARRAY['Soft-top surfboard', 'Rash guard', 'Leash & wax', 'Certified bilingual instructor', 'Session photos']::text[],
  active = true, sort_order = 10
where id = 'private-surf';

update class_types set
  name = 'Semi-Private Surf Lesson',
  price_per_person = 65, price_tiers = null,
  min_participants_per_booking = 2, max_participants_per_booking = 3, max_capacity = 3,
  duration_minutes = 90,
  description = 'Just your group of 2–3 friends or family with one instructor. No strangers, more waves for everyone.',
  included = ARRAY['Soft-top surfboard', 'Rash guard', 'Leash & wax', 'Certified bilingual instructor', 'Session photos']::text[],
  active = true, sort_order = 20
where id = 'semi-private';

update class_types set
  name = 'Group Surf Lesson',
  price_per_person = 50, price_tiers = null,
  min_participants_per_booking = 1, max_participants_per_booking = 4, max_capacity = 4,
  duration_minutes = 90,
  description = 'Small group of up to 4 travelers per instructor: the social, budget-friendly way to learn. Solo travelers welcome.',
  included = ARRAY['Soft-top surfboard', 'Rash guard', 'Leash & wax', 'Certified bilingual instructor', 'Session photos']::text[],
  active = true, sort_order = 30
where id = 'group';

delete from weekly_slots
where class_type_id in ('private-surf', 'semi-private', 'group');

insert into weekly_slots (class_type_id, day_of_week, start_time, capacity, booking_mode)
select p.class_type_id, d.day_of_week, t.start_time::time, p.capacity, p.booking_mode
from (values ('private-surf', 1, 'exclusive'),
             ('semi-private', 3, 'exclusive'),
             ('group',        4, 'shared')) as p(class_type_id, capacity, booking_mode)
cross join (values (1),(2),(3),(4),(5),(6),(7)) as d(day_of_week)
cross join (values ('08:00:00'),('10:00:00'),('13:00:00'),('15:00:00')) as t(start_time);

commit;

-- Check (should be 84 rows = 3 products × 7 days × 4 times):
-- select class_type_id, count(*) from weekly_slots
-- where class_type_id in ('private-surf', 'semi-private', 'group') group by 1;
