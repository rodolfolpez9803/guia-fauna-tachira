-- Ejecutar después de aplicar la migración inicial.
-- Estas consultas devuelven el estado del esquema; no insertan datos.

-- A. Tablas esperadas y estado de RLS.
select
  n.nspname as schema_name,
  c.relname as table_name,
  c.relrowsecurity as rls_enabled
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname in (
    'profiles', 'fauna_groups', 'species', 'sources', 'species_sources',
    'localities', 'observations', 'observation_photos'
  )
order by c.relname;

-- B. Conteo del catálogo cargado inicialmente.
select 'fauna_groups' as table_name, count(*) as row_count from public.fauna_groups
union all
select 'species', count(*) from public.species
union all
select 'sources', count(*) from public.sources
union all
select 'species_sources', count(*) from public.species_sources;

-- C. Bucket de evidencias y visibilidad.
select id, name, public, file_size_limit
from storage.buckets
where id = 'fauna-evidencias';

-- D. Políticas activas por tabla.
select schemaname, tablename, policyname, cmd, roles
from pg_policies
where schemaname in ('public', 'storage')
  and tablename in (
    'profiles', 'fauna_groups', 'species', 'sources', 'species_sources',
    'localities', 'observations', 'observation_photos', 'objects'
  )
order by schemaname, tablename, policyname;
