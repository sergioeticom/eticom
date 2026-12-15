-- 33: Placas: el consecutivo del plano (ej. "171126 11") pasa a su propio campo, separado del producto.
-- Las placas que no traen consecutivo lo dejan vacío. El texto original queda en el historial.

alter table public.et_placas add column if not exists consecutivo text;

-- Historial con el texto anterior (antes de cambiar).
insert into public.et_historial(placa_id, usuario_id, firma, accion, nota)
select p.id, 3, 'Separación de consecutivo', 'Cambio: producto y consecutivo separados', 'Antes: ' || p.producto
from public.et_placas p
where not p.eliminado
  and (p.producto ~ '^\d{6} \d{2}( |$)'
       or (p.lista_id = 'emboss-hs-dig' and p.numero in ('316','564','605','624','657','678','918','922','952')));

-- Casos con otro formato: se separan uno por uno.
update public.et_placas set consecutivo='200921 05',   producto='JUEGO DOS ALMAS'                          where lista_id='emboss-hs-dig' and numero='316' and not eliminado;
update public.et_placas set consecutivo='080622 14-15', producto='ROSADO Y MOSCATEL 2021'                   where lista_id='emboss-hs-dig' and numero='564' and not eliminado;
update public.et_placas set consecutivo='221004 01',   producto='JUEGO LAS MAÑANITAS'                      where lista_id='emboss-hs-dig' and numero='605' and not eliminado;
update public.et_placas set consecutivo='230207',      producto='MALBEC'                                   where lista_id='emboss-hs-dig' and numero='624' and not eliminado;
update public.et_placas set consecutivo='230602 03',   producto='ETQ SYRAH 2021'                           where lista_id='emboss-hs-dig' and numero='657' and not eliminado;
update public.et_placas set consecutivo='040823 207',  producto='SUN KISS'                                 where lista_id='emboss-hs-dig' and numero='678' and not eliminado;
update public.et_placas set consecutivo='260121 01-02',producto='ETQ MACA Y OLIVIA TEMPRANILLO'           where lista_id='emboss-hs-dig' and numero='918' and not eliminado;
update public.et_placas set consecutivo='271125 76-77',producto='ENSO PURE MALT FRENTE Y DORSO'           where lista_id='emboss-hs-dig' and numero='922' and not eliminado;
update public.et_placas set consecutivo='070426 124',  producto=regexp_replace(producto,'^\d{6} \d{3} ','') where lista_id='emboss-hs-dig' and numero='952' and not eliminado;

-- Caso normal: "AAMMDD NN PRODUCTO".
update public.et_placas
set consecutivo = substring(producto from '^(\d{6} \d{2})( |$)'),
    producto = btrim(regexp_replace(producto, '^\d{6} \d{2}\s*', ''))
where not eliminado and consecutivo is null and producto ~ '^\d{6} \d{2}( |$)';

update public.et_placas set version = version + 1, actualizado_en = now() where not eliminado and consecutivo is not null;

-- Columna nueva en las listas de placas, después de PRODUCTO.
update public.et_lista_columnas set posicion = posicion + 100 where lista_id in ('hs-mo','emboss-hs-dig') and posicion >= 4;
update public.et_lista_columnas set posicion = posicion - 99 where lista_id in ('hs-mo','emboss-hs-dig') and posicion >= 104;
insert into public.et_lista_columnas(lista_id, posicion, nombre, campo) values
  ('hs-mo', 4, 'CONSECUTIVO', 'consecutivo'),
  ('emboss-hs-dig', 4, 'CONSECUTIVO', 'consecutivo');
-- Alta de placas desde la página: también guarda el consecutivo.
create or replace function public.et_insertar_herramental(p_lista text, p_valores jsonb, p_status text, p_posicion integer, p_usuario bigint default null::bigint, p_id bigint default null::bigint, p_version integer default 1, p_eliminado boolean default false)
 returns bigint
 language plpgsql
 security definer
 set search_path to ''
as $function$
declare l public.et_listas; d jsonb; m record; v_id bigint := coalesce(p_id, nextval('public.et_herramental_id'));
begin
  select * into l from public.et_listas where id = p_lista and tipo = 'suaje';
  if not found then raise exception 'La lista no existe.'; end if;
  select jsonb_object_agg(c.campo, p_valores->>(c.posicion - 1)) into d from public.et_lista_columnas c where c.lista_id = p_lista;
  if l.seccion = 'suajes' then
    select * into m from public.et_partir_medida(d->>'medida');
    insert into public.et_suajes(id, lista_id, planta, posicion, numero, numero_produccion, medida_eje_texto, medida_desarrollo_texto, medida_nota,
      cavidades_eje_texto, cavidades_desarrollo_texto, dientes_texto, flecha_texto, forma, esquinas, sep_eje_texto, sep_desarrollo_texto,
      cliente, vendedor, tipo_cilindro, observaciones, es_nota, status, eliminado, version, actualizado_por)
    values (v_id, l.id, l.planta, p_posicion, d->>'numero', d->>'numero_produccion', m.eje, m.des, m.nota,
      d->>'cavidades_eje_texto', d->>'cavidades_desarrollo_texto', d->>'dientes_texto', d->>'flecha_texto', d->>'forma', d->>'esquinas',
      d->>'sep_eje_texto', d->>'sep_desarrollo_texto', d->>'cliente', d->>'vendedor', d->>'tipo_cilindro', d->>'observaciones',
      false, p_status, p_eliminado, p_version, p_usuario);
  else
    insert into public.et_placas(id, lista_id, planta, posicion, numero, cliente, producto, consecutivo, hot_stamping, emboss, deboss, hibrida, marca, observaciones, status, eliminado, version, actualizado_por)
    values (v_id, l.id, l.planta, p_posicion, d->>'numero', d->>'cliente', d->>'producto', nullif(btrim(d->>'consecutivo'), ''), d->>'hot_stamping', d->>'emboss', d->>'deboss', d->>'hibrida', d->>'marca', d->>'observaciones', p_status, p_eliminado, p_version, p_usuario);
  end if;
  return v_id;
end $function$;