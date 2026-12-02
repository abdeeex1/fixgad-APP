-- FIXGAD Phase 2 - initial Agadir pilot seed
-- Static reference data only. Review and apply only with an approved test project.

insert into public.categories(slug, name_en, name_fr, name_ar, sort_order)
values
  ('home-repair', 'Home repair', 'Reparation domiciliaire', 'تصليحات الدار', 10),
  ('electrical', 'Electrical', 'Electricite', 'الكهرباء', 20),
  ('plumbing', 'Plumbing', 'Plomberie', 'السباكة', 30),
  ('construction', 'Construction', 'Construction', 'البناء', 40),
  ('cleaning', 'Cleaning', 'Nettoyage', 'النظافة', 50),
  ('appliances', 'Appliances', 'Electromenager', 'تصليح الأجهزة', 60),
  ('painting', 'Painting', 'Peinture', 'الصباغة', 70)
on conflict(slug) do update set
  name_en = excluded.name_en,
  name_fr = excluded.name_fr,
  name_ar = excluded.name_ar,
  sort_order = excluded.sort_order;

insert into public.trades(slug, name_en, name_fr, name_ar, sort_order)
values
  ('general-handyman', 'General handyman', 'Brico homme', 'حرفي ديال التصليحات', 10),
  ('electrician', 'Electrician', 'Electricien', 'كهربائي', 20),
  ('plumber', 'Plumber', 'Plombier', 'بلومبي', 30),
  ('mason', 'Mason', 'Macon', 'بنّاي', 40),
  ('painter', 'Painter', 'Peintre', 'صبّاغ', 50),
  ('cleaner', 'Cleaner', 'Agent de nettoyage', 'عامل ديال النظافة', 60),
  ('appliance-technician', 'Appliance technician', 'Technicien electromenager', 'تقني ديال الأجهزة', 70),
  ('carpenter', 'Carpenter', 'Menuisier', 'نجّار', 80)
on conflict(slug) do update set
  name_en = excluded.name_en,
  name_fr = excluded.name_fr,
  name_ar = excluded.name_ar,
  sort_order = excluded.sort_order;

insert into public.category_trades(category_id, trade_id)
select c.id, t.id
from public.categories c
join public.trades t on (
  (c.slug = 'home-repair' and t.slug in ('general-handyman', 'carpenter'))
  or (c.slug = 'electrical' and t.slug = 'electrician')
  or (c.slug = 'plumbing' and t.slug = 'plumber')
  or (c.slug = 'construction' and t.slug in ('mason', 'carpenter'))
  or (c.slug = 'cleaning' and t.slug = 'cleaner')
  or (c.slug = 'appliances' and t.slug = 'appliance-technician')
  or (c.slug = 'painting' and t.slug = 'painter')
)
on conflict do nothing;

insert into public.geographic_radius_presets(
  radius_meters, label_en, label_fr, label_ar, is_default
)
values
  (2000, 'Within 2 km', 'Dans un rayon de 2 km', 'في نطاق 2 كم', false),
  (5000, 'Within 5 km', 'Dans un rayon de 5 km', 'في نطاق 5 كم', true),
  (10000, 'Within 10 km', 'Dans un rayon de 10 km', 'في نطاق 10 كم', false)
on conflict(radius_meters) do update set
  label_en = excluded.label_en,
  label_fr = excluded.label_fr,
  label_ar = excluded.label_ar,
  is_default = excluded.is_default;
