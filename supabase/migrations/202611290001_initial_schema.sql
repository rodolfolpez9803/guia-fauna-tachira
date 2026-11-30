-- ============================================================================
-- GUÍA DIGITAL DE FAUNA DEL TÁCHIRA
-- Migración inicial para Supabase / PostgreSQL
-- Proyecto: «Los vecinos que también tienen derecho a vivir»
-- Fecha: 2026-11-29
--
-- IMPORTANTE:
-- 1. Ejecutar en el SQL Editor de un proyecto Supabase nuevo.
-- 2. No contiene claves, contraseñas ni credenciales.
-- 3. El catálogo es de lectura pública; las observaciones requieren cuenta.
-- 4. Las observaciones se comparten entre miembros activos del equipo.
-- ============================================================================

begin;

-- Crear perfiles primero: las funciones RLS posteriores consultan esta tabla.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'Integrante',
  role text not null default 'member'
    check (role in ('admin', 'member')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint profiles_display_name_length check (char_length(display_name) between 2 and 80)
);

-- ---------------------------------------------------------------------------
-- 1. FUNCIONES AUXILIARES DE SEGURIDAD Y ACTUALIZACIÓN
-- ---------------------------------------------------------------------------

create or replace function public.is_team_member()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and p.is_active = true
  );
$$;

create or replace function public.is_team_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = auth.uid()
      and p.is_active = true
      and p.role = 'admin'
  );
$$;

revoke all on function public.is_team_member() from public;
revoke all on function public.is_team_admin() from public;
grant execute on function public.is_team_member() to authenticated;
grant execute on function public.is_team_admin() to authenticated;

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = pg_catalog
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 2. PERFILES VINCULADOS A SUPABASE AUTH
-- ---------------------------------------------------------------------------

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(
      nullif(trim(new.raw_user_meta_data ->> 'display_name'), ''),
      nullif(trim(new.raw_user_meta_data ->> 'full_name'), ''),
      nullif(trim(new.raw_user_meta_data ->> 'name'), ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'Integrante'
    )
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

revoke all on function public.handle_new_user() from public, anon, authenticated;
drop trigger if exists on_auth_user_created_profile on auth.users;
create trigger on_auth_user_created_profile
after insert on auth.users
for each row execute procedure public.handle_new_user();

drop trigger if exists profiles_set_updated_at on public.profiles;
create trigger profiles_set_updated_at
before update on public.profiles
for each row execute procedure public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 3. CATÁLOGO DE GRUPOS DE FAUNA
-- ---------------------------------------------------------------------------

create table if not exists public.fauna_groups (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  icon text not null default '🐾',
  description text,
  display_order smallint not null default 0,
  created_at timestamptz not null default now(),
  constraint fauna_groups_slug_format check (slug ~ '^[a-z0-9_]+$')
);

insert into public.fauna_groups (slug, name, icon, description, display_order) values
  ('lagartijas', 'Tuqueques y otras lagartijas', '🦎', 'Pequeños reptiles que pueden aparecer en paredes, techos, patios y jardines.', 1),
  ('aranas', 'Arañas', '🕷️', 'Arácnidos depredadores que capturan insectos y otros invertebrados.', 2),
  ('anfibios', 'Sapos, ranas y salamandras', '🐸', 'Anfibios asociados a distintos ambientes, especialmente lugares húmedos.', 3),
  ('alacranes', 'Alacranes o escorpiones', '🦂', 'Arácnidos depredadores que requieren precaución y no deben manipularse.', 4),
  ('zarigueyas', 'Rabipelados o zarigüeyas', '🐾', 'Mamíferos marsupiales que pueden aparecer en patios, árboles y alrededores.', 5),
  ('murcielagos', 'Murciélagos', '🦇', 'Mamíferos voladores con dietas y funciones ecológicas distintas según la especie.', 6),
  ('serpientes', 'Serpientes y culebras', '🐍', 'Reptiles con funciones ecológicas importantes; nunca deben manipularse.', 7),
  ('polinizadores', 'Abejas, avispas y mariposas', '🦋', 'Insectos que participan en la polinización y, en algunos casos, el control de otros insectos.', 8),
  ('aves', 'Aves pequeñas y aves de jardín', '🐦', 'Aves que pueden contribuir a la dispersión de semillas, polinización y control de insectos.', 9),
  ('no_identificado', 'Animal no identificado', '❔', 'Categoría para registrar una observación cuando no se reconoce el grupo.', 10)
on conflict (slug) do update set
  name = excluded.name,
  icon = excluded.icon,
  description = excluded.description,
  display_order = excluded.display_order;

-- ---------------------------------------------------------------------------
-- 4. FUENTES BIBLIOGRÁFICAS
-- ---------------------------------------------------------------------------

create table if not exists public.sources (
  id uuid primary key default gen_random_uuid(),
  source_key text not null unique,
  title text not null,
  authors text,
  publication_year smallint,
  publisher text,
  source_type text not null default 'other'
    check (source_type in ('scientific_article', 'official_checklist', 'taxonomic_catalog', 'reference_work', 'community_database', 'other')),
  source_url text not null,
  citation_note text,
  created_at timestamptz not null default now(),
  constraint sources_url_format check (source_url ~ '^https?://')
);

insert into public.sources
  (source_key, title, authors, publication_year, publisher, source_type, source_url, citation_note)
values
  ('bolitoglossa_first_report_2015',
   'First report of the salamanders Bolitoglossa leandrae and B. tamaense (Urodela, Plethodontidae) for Venezuela',
   'Barrio-Amorós, C. L.; Chacón-Ortiz, A.; Rojas-Runjaic, F. J. M.',
   2015, 'Amphibian & Reptile Conservation, 9(2), 95–99 (e101)',
   'scientific_article',
   'https://amphibian-reptile-conservation.org/pdfs/Volume/Vol_9_no_2/ARC_9_2_Africa_Issue_Complete_Issue.pdf',
   'Artículo que documenta por primera vez la presencia de ambas salamandras en territorio venezolano.'),
  ('bats_cueva_escaleras_2016',
   'Inventory of bats and culturable proteobacteria from Cueva Las Escaleras (Táchira, Venezuela): Evidence of potential human health risks',
   'Mérida, M.; Fermin, J.; Ramoni-Perazzi, P.; Muñoz-Romo, M.',
   2016, 'Journal of Cave and Karst Studies',
   'scientific_article',
   'https://caves.org/wp-content/uploads/2022/05/JCKS-78-03-full.pdf',
   'Inventario de murciélagos de Cueva Las Escaleras, Táchira. El registro de cueva no implica presencia dentro de viviendas.'),
  ('scorpions_venezuela_2007',
   'Catálogo de los escorpiones de Venezuela (Arachnida: Scorpiones)',
   'Rojas-Runjaic, F. J. M.; De Sousa, L.',
   2007, 'Boletín de la Sociedad Entomológica Aragonesa, 40, 281–307',
   'taxonomic_catalog',
   'https://www.researchgate.net/publication/235991886_Catalogo_de_los_escorpiones_de_Venezuela_Arachnida_Scorpiones',
   'Catálogo taxonómico con información de distribución geográfica.'),
  ('uvo_tachira_birds_2024',
   'Lista oficial de las aves del estado Táchira (junio de 2024)',
   'Unión Venezolana de Ornitólogos (UVO)',
   2024, 'Unión Venezolana de Ornitólogos',
   'official_checklist',
   'https://uvovenezuela.org/wp-content/uploads/2024/07/LISTA-OFICIAL-DE-LAS-AVES-DEL-ESTADO-TACHIRA-Junio-2024.pdf',
   'Lista estatal. Sus categorías y alcance deben interpretarse conforme a las notas del propio documento.'),
  ('geovenezuela_tachira',
   'GeoVenezuela: Estado Táchira',
   'Fundación Empresas Polar',
   null, 'GeoVenezuela',
   'reference_work',
   'https://bibliofep.fundacionempresaspolar.org/media/1378335/gv_t7_c55_p128_241_tachira_lres_single_preview.pdf',
   'Compilación regional de referencia; algunas nomenclaturas pueden ser históricas y deben contrastarse.'),
  ('inaturalist_tachira',
   'Observaciones de biodiversidad en Táchira',
   'iNaturalist',
   null, 'iNaturalist',
   'community_database',
   'https://www.inaturalist.org/places/tachira-ve',
   'Plataforma de observaciones comunitarias. Los registros individuales requieren revisión de calidad e identificación.')
on conflict (source_key) do update set
  title = excluded.title,
  authors = excluded.authors,
  publication_year = excluded.publication_year,
  publisher = excluded.publisher,
  source_type = excluded.source_type,
  source_url = excluded.source_url,
  citation_note = excluded.citation_note;

-- ---------------------------------------------------------------------------
-- 5. CATÁLOGO DE ESPECIES DOCUMENTADAS
-- Los textos completos de las fichas permanecen inicialmente en el sitio web.
-- Esta tabla permite relacionar observaciones y referencias con especies.
-- ---------------------------------------------------------------------------

create table if not exists public.species (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  common_name text not null,
  scientific_name text unique,
  group_id uuid not null references public.fauna_groups(id) on delete restrict,
  regional_status text not null default 'documented_in_tachira'
    check (regional_status in ('documented_in_tachira', 'group_level_reference', 'requires_verification')),
  ecological_role text,
  risk_note text,
  recommended_action text,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint species_slug_format check (slug ~ '^[a-z0-9-]+$')
);

insert into public.species (slug, common_name, scientific_name, group_id, regional_status)
select v.slug, v.common_name, v.scientific_name, g.id, v.regional_status
from (values
  ('anoura-luismanueli', 'Murciélago nectarívoro de Luis Manuel', 'Anoura luismanueli', 'murcielagos', 'documented_in_tachira'),
  ('artibeus-amplus', 'Murciélago frutero grande', 'Artibeus amplus', 'murcielagos', 'documented_in_tachira'),
  ('carollia-perspicillata', 'Murciélago frutero de cola corta', 'Carollia perspicillata', 'murcielagos', 'documented_in_tachira'),
  ('desmodus-rotundus', 'Murciélago vampiro común', 'Desmodus rotundus', 'murcielagos', 'documented_in_tachira'),
  ('diphylla-ecaudata', 'Murciélago vampiro de patas peludas', 'Diphylla ecaudata', 'murcielagos', 'documented_in_tachira'),
  ('bolitoglossa-leandrae', 'Salamandra de Leandra', 'Bolitoglossa leandrae', 'anfibios', 'documented_in_tachira'),
  ('bolitoglossa-tamaense', 'Salamandra de Tamá', 'Bolitoglossa tamaense', 'anfibios', 'documented_in_tachira'),
  ('tityus-funestus', 'Escorpión Tityus funestus', 'Tityus funestus', 'alacranes', 'documented_in_tachira'),
  ('azulejo-golondrina', 'Azulejo golondrina', 'Tersina viridis', 'aves', 'documented_in_tachira'),
  ('colibri-orejivioleta', 'Colibrí orejivioleta grande', 'Colibri coruscans', 'aves', 'documented_in_tachira'),
  ('cristofue', 'Cristofué', 'Pitangus sulphuratus', 'aves', 'documented_in_tachira'),
  ('cucarachero-comun', 'Cucarachero común', 'Troglodytes aedon', 'aves', 'documented_in_tachira'),
  ('querrequerre', 'Querrequerre', 'Cyanocorax yncas', 'aves', 'documented_in_tachira')
) as v(slug, common_name, scientific_name, group_slug, regional_status)
join public.fauna_groups g on g.slug = v.group_slug
on conflict (slug) do update set
  common_name = excluded.common_name,
  scientific_name = excluded.scientific_name,
  group_id = excluded.group_id,
  regional_status = excluded.regional_status;

drop trigger if exists species_set_updated_at on public.species;
create trigger species_set_updated_at
before update on public.species
for each row execute procedure public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 6. RELACIÓN ENTRE ESPECIES Y FUENTES (MUCHOS A MUCHOS)
-- ---------------------------------------------------------------------------

create table if not exists public.species_sources (
  id uuid primary key default gen_random_uuid(),
  species_id uuid not null references public.species(id) on delete cascade,
  source_id uuid not null references public.sources(id) on delete restrict,
  evidence_type text not null,
  locality_note text not null default '',
  evidence_note text,
  created_at timestamptz not null default now(),
  constraint species_sources_unique unique (species_id, source_id, locality_note)
);

insert into public.species_sources (species_id, source_id, evidence_type, locality_note, evidence_note)
select sp.id, so.id, v.evidence_type, v.locality_note, v.evidence_note
from (values
  ('bolitoglossa-leandrae', 'bolitoglossa_first_report_2015', 'scientific_locality', 'Quebrada La Espuma, Río Frío, Táchira', 'Registro publicado con ejemplares y localidad específica; no representa fauna habitual de interiores.'),
  ('bolitoglossa-tamaense', 'bolitoglossa_first_report_2015', 'scientific_locality', 'Matamula, entre Bramón y Delicias; Río Chiquito, municipio Junín', 'Registro publicado con ejemplares y localidades específicas.'),
  ('anoura-luismanueli', 'bats_cueva_escaleras_2016', 'cave_inventory', 'Cueva Las Escaleras, estado Táchira', 'Incluida en el inventario de murciélagos de la cueva.'),
  ('artibeus-amplus', 'bats_cueva_escaleras_2016', 'cave_inventory', 'Cueva Las Escaleras, estado Táchira', 'Incluida en el inventario de murciélagos de la cueva.'),
  ('carollia-perspicillata', 'bats_cueva_escaleras_2016', 'cave_inventory', 'Cueva Las Escaleras, estado Táchira', 'Incluida en el inventario de murciélagos de la cueva.'),
  ('desmodus-rotundus', 'bats_cueva_escaleras_2016', 'cave_inventory', 'Cueva Las Escaleras, estado Táchira', 'Incluida en el inventario de murciélagos de la cueva.'),
  ('diphylla-ecaudata', 'bats_cueva_escaleras_2016', 'cave_inventory', 'Cueva Las Escaleras, estado Táchira', 'Incluida en el inventario de murciélagos de la cueva.'),
  ('tityus-funestus', 'scorpions_venezuela_2007', 'published_distribution', 'Capacho; Lobatera (El Saladito, La Montaña y Borotá); Jáuregui (La Grita y Las Porqueras)', 'Localidades transcritas del catálogo de 2007; no permiten identificar ejemplares encontrados en una vivienda.'),
  ('azulejo-golondrina', 'uvo_tachira_birds_2024', 'state_checklist', 'Estado Táchira, escala estatal', 'Incluida en la lista oficial de aves del estado, junio de 2024.'),
  ('colibri-orejivioleta', 'uvo_tachira_birds_2024', 'state_checklist', 'Estado Táchira, escala estatal', 'Incluido en la lista oficial de aves del estado, junio de 2024.'),
  ('cristofue', 'uvo_tachira_birds_2024', 'state_checklist', 'Estado Táchira, escala estatal', 'Incluido en la lista oficial de aves del estado, junio de 2024.'),
  ('cucarachero-comun', 'uvo_tachira_birds_2024', 'state_checklist', 'Estado Táchira, escala estatal', 'Incluido en la lista oficial de aves del estado, junio de 2024.'),
  ('querrequerre', 'uvo_tachira_birds_2024', 'state_checklist', 'Estado Táchira, escala estatal', 'Incluido en la lista oficial de aves del estado, junio de 2024.')
) as v(species_slug, source_key, evidence_type, locality_note, evidence_note)
join public.species sp on sp.slug = v.species_slug
join public.sources so on so.source_key = v.source_key
on conflict (species_id, source_id, locality_note) do nothing;

-- ---------------------------------------------------------------------------
-- 7. LOCALIDADES GENERALES DEL TRABAJO DE CAMPO
-- No se almacenan coordenadas ni direcciones de viviendas.
-- ---------------------------------------------------------------------------

create table if not exists public.localities (
  id uuid primary key default gen_random_uuid(),
  state text not null default 'Táchira' check (state = 'Táchira'),
  municipality text not null,
  parish text,
  locality_name text not null,
  locality_type text not null default 'community'
    check (locality_type in ('municipality', 'parish', 'community', 'sector', 'natural_area', 'other')),
  notes text,
  created_by uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  constraint localities_name_length check (char_length(locality_name) between 2 and 120)
);

create index if not exists idx_localities_municipality on public.localities (municipality);

-- ---------------------------------------------------------------------------
-- 8. OBSERVACIONES DE CAMPO COMPARTIDAS POR EL EQUIPO
-- ---------------------------------------------------------------------------

create table if not exists public.observations (
  id uuid primary key default gen_random_uuid(),
  observed_on date not null,
  group_id uuid not null references public.fauna_groups(id) on delete restrict,
  species_id uuid references public.species(id) on delete set null,
  tentative_name text,
  locality_id uuid references public.localities(id) on delete set null,
  locality_label text not null,
  municipality text,
  parish text,
  habitat text not null
    check (habitat in ('vivienda_interior', 'patio_jardin', 'calle_urbana', 'zona_verde_quebrada', 'area_rural_agricola', 'otro')),
  count_estimate integer not null default 1
    check (count_estimate between 1 and 999),
  behavior text not null default 'no_determinado'
    check (behavior in ('presente', 'alimentandose', 'reposo_refugio', 'desplazandose', 'nido_colonia', 'no_determinado', 'otro')),
  evidence_type text not null default 'observacion_directa'
    check (evidence_type in ('observacion_directa', 'fotografia', 'audio_canto', 'rastro_indirecto', 'tercero_por_verificar')),
  identification_level text not null default 'grupo'
    check (identification_level in ('grupo', 'nombre_comun_tentativo', 'especie_contrastada')),
  notes text check (notes is null or char_length(notes) <= 1500),
  review_status text not null default 'pendiente'
    check (review_status in ('pendiente', 'aprobada', 'requiere_correccion', 'rechazada')),
  review_notes text check (review_notes is null or char_length(review_notes) <= 1000),
  submitted_by uuid references public.profiles(id) on delete set null default auth.uid(),
  reviewed_by uuid references public.profiles(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint observations_species_identification_check check (
    species_id is null or identification_level = 'especie_contrastada'
  )
);

create index if not exists idx_observations_date on public.observations (observed_on desc);
create index if not exists idx_observations_group on public.observations (group_id);
create index if not exists idx_observations_species on public.observations (species_id);
create index if not exists idx_observations_locality on public.observations (locality_id);
create index if not exists idx_observations_submitted_by on public.observations (submitted_by);
create index if not exists idx_observations_status on public.observations (review_status);

drop trigger if exists observations_set_updated_at on public.observations;
create trigger observations_set_updated_at
before update on public.observations
for each row execute procedure public.set_updated_at();

-- ---------------------------------------------------------------------------
-- 9. METADATOS DE FOTOGRAFÍAS DE OBSERVACIONES
-- El archivo se guarda en un bucket privado de Supabase Storage.
-- La ruta recomendada es: <user_uuid>/<observation_uuid>/<filename>
-- ---------------------------------------------------------------------------

create table if not exists public.observation_photos (
  id uuid primary key default gen_random_uuid(),
  observation_id uuid not null references public.observations(id) on delete cascade,
  file_path text not null unique,
  mime_type text not null check (mime_type in ('image/jpeg', 'image/png', 'image/webp')),
  file_size_bytes integer not null check (file_size_bytes between 1 and 5242880),
  caption text check (caption is null or char_length(caption) <= 300),
  uploaded_by uuid references public.profiles(id) on delete set null default auth.uid(),
  created_at timestamptz not null default now(),
  constraint observation_photos_path_safety check (file_path !~ '(^/|\.\.|\\)')
);

create index if not exists idx_observation_photos_observation on public.observation_photos (observation_id);

-- ---------------------------------------------------------------------------
-- 10. FUNCIÓN DE MODERACIÓN (SOLO ADMINISTRADORES)
-- Los integrantes no pueden cambiar review_status directamente.
-- ---------------------------------------------------------------------------

create or replace function public.review_observation(
  p_observation_id uuid,
  p_status text,
  p_review_notes text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_team_admin() then
    raise exception 'Solo un administrador del equipo puede revisar observaciones.';
  end if;

  if p_status is null or p_status not in ('pendiente', 'aprobada', 'requiere_correccion', 'rechazada') then
    raise exception 'Estado de revisión no válido.';
  end if;

  update public.observations
  set review_status = p_status,
      review_notes = left(p_review_notes, 1000),
      reviewed_by = auth.uid(),
      reviewed_at = now()
  where id = p_observation_id;

  if not found then
    raise exception 'No existe la observación indicada.';
  end if;
end;
$$;

revoke all on function public.review_observation(uuid, text, text) from public, anon;
grant execute on function public.review_observation(uuid, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 11. ROW LEVEL SECURITY (RLS)
-- ---------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.fauna_groups enable row level security;
alter table public.sources enable row level security;
alter table public.species enable row level security;
alter table public.species_sources enable row level security;
alter table public.localities enable row level security;
alter table public.observations enable row level security;
alter table public.observation_photos enable row level security;

-- Perfiles: solo el equipo activo los consulta; cada usuario cambia su nombre.
drop policy if exists profiles_select_team on public.profiles;
create policy profiles_select_team on public.profiles
for select to authenticated using (public.is_team_member());

drop policy if exists profiles_update_own_name on public.profiles;
create policy profiles_update_own_name on public.profiles
for update to authenticated
using (id = auth.uid() and is_active = true)
with check (id = auth.uid() and is_active = true);

-- Catálogo educativo: lectura pública; escritura solo de administradores.
drop policy if exists fauna_groups_public_read on public.fauna_groups;
create policy fauna_groups_public_read on public.fauna_groups
for select to anon, authenticated using (true);
drop policy if exists fauna_groups_admin_insert on public.fauna_groups;
create policy fauna_groups_admin_insert on public.fauna_groups
for insert to authenticated with check (public.is_team_admin());
drop policy if exists fauna_groups_admin_update on public.fauna_groups;
create policy fauna_groups_admin_update on public.fauna_groups
for update to authenticated using (public.is_team_admin()) with check (public.is_team_admin());
drop policy if exists fauna_groups_admin_delete on public.fauna_groups;
create policy fauna_groups_admin_delete on public.fauna_groups
for delete to authenticated using (public.is_team_admin());

drop policy if exists sources_public_read on public.sources;
create policy sources_public_read on public.sources
for select to anon, authenticated using (true);
drop policy if exists sources_admin_insert on public.sources;
create policy sources_admin_insert on public.sources
for insert to authenticated with check (public.is_team_admin());
drop policy if exists sources_admin_update on public.sources;
create policy sources_admin_update on public.sources
for update to authenticated using (public.is_team_admin()) with check (public.is_team_admin());
drop policy if exists sources_admin_delete on public.sources;
create policy sources_admin_delete on public.sources
for delete to authenticated using (public.is_team_admin());

drop policy if exists species_public_read_published on public.species;
create policy species_public_read_published on public.species
for select to anon, authenticated using (is_published = true);
drop policy if exists species_admin_read_all on public.species;
create policy species_admin_read_all on public.species
for select to authenticated using (public.is_team_admin());
drop policy if exists species_admin_insert on public.species;
create policy species_admin_insert on public.species
for insert to authenticated with check (public.is_team_admin());
drop policy if exists species_admin_update on public.species;
create policy species_admin_update on public.species
for update to authenticated using (public.is_team_admin()) with check (public.is_team_admin());
drop policy if exists species_admin_delete on public.species;
create policy species_admin_delete on public.species
for delete to authenticated using (public.is_team_admin());

drop policy if exists species_sources_public_read on public.species_sources;
create policy species_sources_public_read on public.species_sources
for select to anon, authenticated
using (exists (
  select 1 from public.species sp
  where sp.id = species_id and sp.is_published = true
));
drop policy if exists species_sources_admin_read_all on public.species_sources;
create policy species_sources_admin_read_all on public.species_sources
for select to authenticated using (public.is_team_admin());
drop policy if exists species_sources_admin_insert on public.species_sources;
create policy species_sources_admin_insert on public.species_sources
for insert to authenticated with check (public.is_team_admin());
drop policy if exists species_sources_admin_update on public.species_sources;
create policy species_sources_admin_update on public.species_sources
for update to authenticated using (public.is_team_admin()) with check (public.is_team_admin());
drop policy if exists species_sources_admin_delete on public.species_sources;
create policy species_sources_admin_delete on public.species_sources
for delete to authenticated using (public.is_team_admin());

-- Localidades de trabajo de campo: visibles solo para el equipo.
drop policy if exists localities_team_read on public.localities;
create policy localities_team_read on public.localities
for select to authenticated using (public.is_team_member());
drop policy if exists localities_member_insert on public.localities;
create policy localities_member_insert on public.localities
for insert to authenticated with check (public.is_team_member() and created_by = auth.uid());
drop policy if exists localities_admin_update on public.localities;
create policy localities_admin_update on public.localities
for update to authenticated using (public.is_team_admin()) with check (public.is_team_admin());
drop policy if exists localities_admin_delete on public.localities;
create policy localities_admin_delete on public.localities
for delete to authenticated using (public.is_team_admin());

-- Observaciones: lectura compartida por equipo; altas propias; edición limitada.
drop policy if exists observations_team_read on public.observations;
create policy observations_team_read on public.observations
for select to authenticated using (public.is_team_member());
drop policy if exists observations_member_insert on public.observations;
create policy observations_member_insert on public.observations
for insert to authenticated
with check (
  public.is_team_member()
  and submitted_by = auth.uid()
  and review_status = 'pendiente'
  and reviewed_by is null
  and reviewed_at is null
);
drop policy if exists observations_owner_or_admin_update on public.observations;
create policy observations_owner_or_admin_update on public.observations
for update to authenticated
using (
  public.is_team_admin()
  or (submitted_by = auth.uid() and review_status in ('pendiente', 'requiere_correccion') and public.is_team_member())
)
with check (
  public.is_team_admin()
  or (submitted_by = auth.uid() and review_status in ('pendiente', 'requiere_correccion') and public.is_team_member())
);
drop policy if exists observations_owner_or_admin_delete on public.observations;
create policy observations_owner_or_admin_delete on public.observations
for delete to authenticated
using (
  public.is_team_admin()
  or (submitted_by = auth.uid() and review_status = 'pendiente' and public.is_team_member())
);

-- Fotografías: solo integrantes; cada autor adjunta archivos a sus observaciones pendientes.
drop policy if exists observation_photos_team_read on public.observation_photos;
create policy observation_photos_team_read on public.observation_photos
for select to authenticated using (public.is_team_member());
drop policy if exists observation_photos_owner_insert on public.observation_photos;
create policy observation_photos_owner_insert on public.observation_photos
for insert to authenticated
with check (
  public.is_team_member()
  and uploaded_by = auth.uid()
  and exists (
    select 1 from public.observations o
    where o.id = observation_id
      and o.submitted_by = auth.uid()
      and o.review_status in ('pendiente', 'requiere_correccion')
  )
);
drop policy if exists observation_photos_owner_or_admin_delete on public.observation_photos;
create policy observation_photos_owner_or_admin_delete on public.observation_photos
for delete to authenticated
using (uploaded_by = auth.uid() or public.is_team_admin());

-- ---------------------------------------------------------------------------
-- 12. PRIVILEGIOS: MÍNIMO NECESARIO PARA LOS CLIENTES
-- ---------------------------------------------------------------------------

revoke all on table public.profiles from anon, authenticated;
revoke all on table public.fauna_groups from anon, authenticated;
revoke all on table public.sources from anon, authenticated;
revoke all on table public.species from anon, authenticated;
revoke all on table public.species_sources from anon, authenticated;
revoke all on table public.localities from anon, authenticated;
revoke all on table public.observations from anon, authenticated;
revoke all on table public.observation_photos from anon, authenticated;

grant select on table public.fauna_groups, public.sources, public.species, public.species_sources to anon, authenticated;
grant insert, update, delete on table public.fauna_groups, public.sources, public.species, public.species_sources to authenticated;
grant select, update (display_name) on table public.profiles to authenticated;
grant select, insert, update, delete on table public.localities to authenticated;
grant select, insert, delete on table public.observations to authenticated;
grant update (
  observed_on, group_id, species_id, tentative_name, locality_id, locality_label,
  municipality, parish, habitat, count_estimate, behavior, evidence_type,
  identification_level, notes
) on table public.observations to authenticated;
grant select, insert, delete on table public.observation_photos to authenticated;

-- ---------------------------------------------------------------------------
-- 13. SUPABASE STORAGE: BUCKET PRIVADO PARA EVIDENCIAS FOTOGRÁFICAS
-- Los archivos se organizan como: usuario_uuid/observacion_uuid/archivo.ext
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'fauna-evidencias',
  'fauna-evidencias',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update set
  public = false,
  file_size_limit = 5242880,
  allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp'];

drop policy if exists fauna_evidence_team_read on storage.objects;
create policy fauna_evidence_team_read on storage.objects
for select to authenticated
using (bucket_id = 'fauna-evidencias' and public.is_team_member());

drop policy if exists fauna_evidence_owner_upload on storage.objects;
create policy fauna_evidence_owner_upload on storage.objects
for insert to authenticated
with check (
  bucket_id = 'fauna-evidencias'
  and public.is_team_member()
  and split_part(name, '/', 1) = auth.uid()::text
  and exists (
    select 1 from public.observations o
    where o.id::text = split_part(name, '/', 2)
      and o.submitted_by = auth.uid()
      and o.review_status in ('pendiente', 'requiere_correccion')
  )
);

drop policy if exists fauna_evidence_owner_update on storage.objects;
create policy fauna_evidence_owner_update on storage.objects
for update to authenticated
using (
  bucket_id = 'fauna-evidencias'
  and split_part(name, '/', 1) = auth.uid()::text
  and public.is_team_member()
)
with check (
  bucket_id = 'fauna-evidencias'
  and split_part(name, '/', 1) = auth.uid()::text
  and public.is_team_member()
);

drop policy if exists fauna_evidence_owner_or_admin_delete on storage.objects;
create policy fauna_evidence_owner_or_admin_delete on storage.objects
for delete to authenticated
using (
  bucket_id = 'fauna-evidencias'
  and public.is_team_member()
  and (split_part(name, '/', 1) = auth.uid()::text or public.is_team_admin())
);

commit;

-- FIN DE LA MIGRACIÓN INICIAL.
