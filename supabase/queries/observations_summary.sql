-- CONSULTAS DE ANÁLISIS DE OBSERVACIONES
-- Requieren que existan registros reales y que el usuario tenga permisos.

-- 1. Observaciones por grupo de fauna.
select fg.name as grupo, count(*) as total_observaciones
from public.observations o
join public.fauna_groups fg on fg.id = o.group_id
where o.review_status = 'aprobada'
group by fg.name, fg.display_order
order by fg.display_order;

-- 2. Observaciones por municipio y localidad general.
select
  coalesce(o.municipality, 'Municipio no indicado') as municipio,
  o.locality_label as localidad,
  count(*) as total_observaciones
from public.observations o
where o.review_status = 'aprobada'
group by o.municipality, o.locality_label
order by municipio, total_observaciones desc;

-- 3. Observaciones por tipo de ambiente.
select habitat, count(*) as total_observaciones
from public.observations
where review_status = 'aprobada'
group by habitat
order by total_observaciones desc;

-- 4. Evolución mensual de las observaciones aprobadas.
select date_trunc('month', observed_on)::date as mes, count(*) as total
from public.observations
where review_status = 'aprobada'
group by mes
order by mes;

-- 5. Nivel de identificación alcanzado.
select identification_level, count(*) as total
from public.observations
where review_status = 'aprobada'
group by identification_level
order by total desc;

-- 6. Pendientes de revisión (solo admin/equipo autorizado).
select id, observed_on, locality_label, review_status, created_at
from public.observations
where review_status in ('pendiente', 'requiere_correccion')
order by created_at;
