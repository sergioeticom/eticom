-- Ajuste de cilindros magnéticos según la lista física (PDF del 15 dic 2026).
-- 1) Se separa FA10 de FA6: FA6 es el grupo 'fa' y FA10 es el grupo nuevo 'fa10'.
-- 2) FA6: todos regulares; solo el 144 y el 148 tienen además un Quick Change.
-- 3) FA10: todos Quick Change (98 al 174); no hay piezas regulares.
-- 4) México 10": el 80 tiene 2 piezas, no 3.
alter table public.et_cilindros drop constraint et_cilindros_grupo_check;
alter table public.et_cilindros add constraint et_cilindros_grupo_check
  check (grupo = any (array['mx10','mx11','fa','fa10','mo','mty']));

with cambios as (
  update public.et_cilindros set piezas_qc = 0, version = version + 1, actualizado_en = now()
   where grupo = 'fa' and piezas_qc <> 0 and dientes not in (144, 148) and not eliminado
  returning id, 'FA6: sin Quick Change (todos regulares)' as nota
), cambio80 as (
  update public.et_cilindros set piezas = 2, version = version + 1, actualizado_en = now()
   where grupo = 'mx10' and dientes = 80 and piezas = 3 and not eliminado
  returning id, 'México 10": el 80 tiene 2 piezas, no 3' as nota
)
insert into public.et_historial(cilindro_id, usuario_id, firma, accion, nota)
select id, 3, 'Ajuste por lista física', 'Cambio: ' || nota, 'Lista física del 15 dic 2026' from cambios
union all
select id, 3, 'Ajuste por lista física', 'Cambio: ' || nota, 'Lista física del 15 dic 2026' from cambio80;

with nuevos as (
  insert into public.et_cilindros(grupo, dientes, piezas, piezas_qc)
  select 'fa10', d, 0, 1 from unnest(array[98,113,115,120,122,124,126,130,138,141,144,146,148,156,174]) d
  returning id
)
insert into public.et_historial(cilindro_id, usuario_id, firma, accion, nota)
select id, 3, 'Ajuste por lista física', 'Alta: 0 piezas, 1 quick change', 'Lista física del 15 dic 2026' from nuevos;
