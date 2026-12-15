-- =====================================================================
-- Greenfield Trials — tablas para datos compartidos entre usuarios
-- Ejecutar UNA vez en Supabase → SQL Editor (producción). Es idempotente:
-- si se corre dos veces no rompe nada ni borra datos.
-- No toca las tablas existentes (protocolos, catalogo, eval_state,
-- parc_data, bloques_proto, role_perms, role_modules).
-- =====================================================================

-- 1) Tablas nuevas (todas: id, data jsonb, proto_id, updated_at)
--    pluviometros, lluvia_registros, bitacora, aplicaciones, cultivos,
--    campanas, centers, medidas, tipos_ensayo, config_app
do $$
declare t text;
begin
  foreach t in array array[
    'pluviometros','lluvia_registros','bitacora','aplicaciones','cultivos',
    'campanas','centers','medidas','tipos_ensayo','config_app'
  ] loop
    execute format(
      'create table if not exists public.%I (
         id         text primary key,
         data       jsonb not null,
         proto_id   text,
         updated_at timestamptz not null default now()
       )', t);

    execute format('alter table public.%I enable row level security', t);

    -- Solo usuarios con sesión iniciada (authenticated). Anónimos: sin acceso.
    execute format('drop policy if exists %I on public.%I', t || '_auth_all', t);
    execute format(
      'create policy %I on public.%I for all to authenticated using (true) with check (true)',
      t || '_auth_all', t);

    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

create index if not exists aplicaciones_proto_idx on public.aplicaciones (proto_id);
create index if not exists bitacora_proto_idx     on public.bitacora ((data->>'protoId'));

-- 2) Que cualquier usuario autenticado pueda LEER la lista de perfiles
--    (necesario para "Técnico responsable" en todos los navegadores).
--    Solo lectura; no permite modificar perfiles de otros.
alter table public.profiles enable row level security;
drop policy if exists profiles_leer_autenticados on public.profiles;
create policy profiles_leer_autenticados on public.profiles
  for select to authenticated using (true);

-- 3) Verificación (opcional): debe listar las 10 tablas con rls = true
select c.relname as tabla, c.relrowsecurity as rls
from pg_class c join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname in ('pluviometros','lluvia_registros','bitacora','aplicaciones',
                    'cultivos','campanas','centers','medidas','tipos_ensayo','config_app')
order by 1;
