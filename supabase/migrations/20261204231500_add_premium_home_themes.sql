-- Premium NEXORA home-screen themes. Purchases stay disabled until a verified
-- payment provider and server-side order settlement are configured.
insert into public.store_products
  (product_key,name,description,category,entitlement_key,billing_type,purchase_enabled,metadata)
values
  ('theme-diamond','Diamond Theme','Ice-glass surfaces, pale silver detailing and cool blue highlights across the NEXORA home screen.','theme','theme:diamond','one_time',false,'{"home_screen":true,"preview":"diamond","tier":"premium"}'::jsonb),
  ('theme-gold','Gold Theme','Black stone surfaces with champagne-gold detailing across the NEXORA home screen.','theme','theme:gold','one_time',false,'{"home_screen":true,"preview":"gold","tier":"premium"}'::jsonb),
  ('theme-obsidian','Obsidian Theme','Deep black, graphite panels and polished silver detailing across the NEXORA home screen.','theme','theme:obsidian','one_time',false,'{"home_screen":true,"preview":"obsidian","tier":"premium"}'::jsonb),
  ('theme-aurora','Aurora Theme','Midnight teal with restrained mint and violet accents across the NEXORA home screen.','theme','theme:aurora','one_time',false,'{"home_screen":true,"preview":"aurora","tier":"premium"}'::jsonb)
on conflict (product_key) do update set
  name=excluded.name,
  description=excluded.description,
  category=excluded.category,
  entitlement_key=excluded.entitlement_key,
  billing_type=excluded.billing_type,
  purchase_enabled=false,
  metadata=excluded.metadata;
