-- 121: veiculo do profissional (placa/modelo/cor/ano, um padrao ativo)
-- + dispositivo_push (registro de token FCM, push ainda NAO ativo).
-- Somente teste. Nenhum segredo. Acompanhamento ja devolve nome+placa
-- do veiculo ativo (119); aqui o profissional cadastra o proprio veiculo.
begin;

alter table public.veiculo add column if not exists ano integer
  check (ano is null or ano between 1950 and 2100);

create unique index if not exists veiculo_profissional_placa_uidx
  on public.veiculo (profissional_id, placa);
create unique index if not exists veiculo_um_padrao_ativo_uidx
  on public.veiculo (profissional_id) where ativo;

-- ---------- cadastrar/atualizar o proprio veiculo ----------
-- Placa BR antiga ABC-1234 ou Mercosul ABC1D23. Normaliza e valida.
-- p_tornar_padrao=true (padrao): vira o veiculo ativo mostrado ao cliente
-- (nome + placa); os demais do profissional sao desativados.
create or replace function public.cadastrar_veiculo(
  p_tipo text, p_placa text, p_modelo text default null,
  p_cor text default null, p_ano integer default null,
  p_tornar_padrao boolean default true)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_prof uuid := public.perfil_profissional_atual_id();
  v_placa text := upper(regexp_replace(coalesce(p_placa,''), '[^A-Za-z0-9]', '', 'g'));
  v_formatada text; v_id uuid;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  if p_tipo not in ('moto','carro') then raise exception 'tipo_veiculo_invalido'; end if;
  if v_placa ~ '^[A-Z]{3}[0-9]{4}$' then
    v_formatada := substr(v_placa,1,3) || '-' || substr(v_placa,4,4);
  elsif v_placa ~ '^[A-Z]{3}[0-9][A-Z][0-9]{2}$' then
    v_formatada := v_placa;
  else
    raise exception 'placa_invalida';
  end if;
  if p_ano is not null and (p_ano < 1950 or p_ano > extract(year from now())::integer + 1) then
    raise exception 'ano_invalido';
  end if;
  if coalesce(p_tornar_padrao, true) then
    update public.veiculo set ativo = false
      where profissional_id = v_prof and ativo and placa <> v_formatada;
  end if;
  insert into public.veiculo (profissional_id, tipo, placa, modelo, cor, ano, ativo)
  values (v_prof, p_tipo, v_formatada,
          nullif(trim(coalesce(p_modelo,'')),''), nullif(trim(coalesce(p_cor,'')),''),
          p_ano, coalesce(p_tornar_padrao, true))
  on conflict (profissional_id, placa) do update set
    tipo = excluded.tipo, modelo = excluded.modelo, cor = excluded.cor,
    ano = excluded.ano,
    ativo = case when coalesce(p_tornar_padrao, true) then true else public.veiculo.ativo end
  returning id into v_id;
  return jsonb_build_object('veiculo_id', v_id, 'tipo', p_tipo, 'placa', v_formatada,
    'modelo', nullif(trim(coalesce(p_modelo,'')),''), 'cor', nullif(trim(coalesce(p_cor,'')),''),
    'ano', p_ano, 'ativo', (select ativo from public.veiculo where id = v_id));
end $$;

create or replace function public.listar_meus_veiculos()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id(); v jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'veiculo_id', id, 'tipo', tipo, 'placa', placa, 'modelo', modelo,
      'cor', cor, 'ano', ano, 'ativo', ativo) order by ativo desc, criado_em), '[]'::jsonb)
    into v from public.veiculo where profissional_id = v_prof;
  return jsonb_build_object('veiculos', v);
end $$;

-- ---------- dispositivo_push: token FCM do proprio usuario ----------
-- Push NAO esta ativo (falta Firebase de Carlos). Esta tabela/funcao so
-- registram o token quando o app tiver Firebase de verdade; nenhum
-- token falso e criado pelo app sem configuracao.
create table if not exists public.dispositivo_push (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null references public.pessoa(id) on delete restrict,
  plataforma text not null check (plataforma in ('android','ios','web')),
  token_fcm text not null check (length(trim(token_fcm)) >= 20),
  ativo boolean not null default true,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  unique (token_fcm)
);
create index if not exists dispositivo_push_pessoa_idx
  on public.dispositivo_push (pessoa_id, ativo);
alter table public.dispositivo_push enable row level security;
alter table public.dispositivo_push force row level security;
-- Sem politica para o app: token nunca exposto; escrita so pela funcao.
revoke all on public.dispositivo_push from public, anon, authenticated;

create or replace function public.registrar_dispositivo_push(
  p_plataforma text, p_token_fcm text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id(); v_id uuid;
begin
  if auth.uid() is null or v_pessoa is null then raise exception 'nao_autenticado'; end if;
  if p_plataforma not in ('android','ios','web') then raise exception 'plataforma_invalida'; end if;
  if p_token_fcm is null or length(trim(p_token_fcm)) < 20 then raise exception 'token_invalido'; end if;
  insert into public.dispositivo_push (pessoa_id, plataforma, token_fcm, ativo)
  values (v_pessoa, p_plataforma, trim(p_token_fcm), true)
  on conflict (token_fcm) do update set
    pessoa_id = excluded.pessoa_id, plataforma = excluded.plataforma,
    ativo = true, atualizado_em = now()
  returning id into v_id;
  return jsonb_build_object('dispositivo_id', v_id, 'registrado', true,
    'push_ativo', false);
end $$;

revoke all on function public.cadastrar_veiculo(text,text,text,text,integer,boolean) from public, anon;
revoke all on function public.listar_meus_veiculos() from public, anon;
revoke all on function public.registrar_dispositivo_push(text,text) from public, anon;
grant execute on function public.cadastrar_veiculo(text,text,text,text,integer,boolean) to authenticated;
grant execute on function public.listar_meus_veiculos() to authenticated;
grant execute on function public.registrar_dispositivo_push(text,text) to authenticated;

commit;
