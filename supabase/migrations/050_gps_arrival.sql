-- 050: GPS, presença, CHEGUEI e espera medida (3 tabelas essenciais)
-- localizacao_historico é FUTURA (ver FUTURE_TABLES.md), não criada aqui.
-- Espera somente MEDIDA, sem cobrança e sem regra definitiva até decisão
-- de Carlos. Nenhum minuto grátis está fixado nesta migração.
begin;

create table public.presenca_profissional (
  profissional_id uuid primary key references public.perfil_profissional(id) on delete restrict,
  posicao geography(Point, 4326),
  precisao_m integer check (precisao_m is null or precisao_m >= 0),
  velocidade numeric check (velocidade is null or velocidade >= 0),
  rumo numeric check (rumo is null or rumo between 0 and 360),
  online boolean not null default false,
  em_servico boolean not null default false,
  solicitacao_atual_id uuid references public.solicitacao(id) on delete restrict,
  atualizado_em timestamptz not null default now(),
  check (em_servico = false or solicitacao_atual_id is not null)
);
create index presenca_posicao_gist_idx
  on public.presenca_profissional using gist (posicao);
create index presenca_online_idx
  on public.presenca_profissional (online, atualizado_em desc) where online;

create table public.registro_chegada (
  id uuid primary key default gen_random_uuid(),
  solicitacao_id uuid not null unique references public.solicitacao(id) on delete restrict,
  profissional_id uuid not null references public.perfil_profissional(id) on delete restrict,
  registrado_em timestamptz not null default now(),
  posicao geography(Point, 4326),
  precisao_m integer check (precisao_m is null or precisao_m >= 0),
  distancia_ponto_m integer check (distancia_ponto_m is null or distancia_ponto_m >= 0),
  dentro_tolerancia boolean
);

create table public.medicao_espera (
  id uuid primary key default gen_random_uuid(),
  solicitacao_id uuid not null unique references public.solicitacao(id) on delete restrict,
  inicio_em timestamptz not null,
  fim_em timestamptz,
  segundos_medidos integer check (segundos_medidos is null or segundos_medidos >= 0),
  -- NULO até Carlos decidir a regra. Não presumir 2 minutos nem outro valor.
  minutos_gratis integer check (minutos_gratis is null or minutos_gratis >= 0),
  -- Trava desta etapa: medição bruta preservada, cobrança proibida.
  -- Liberar cobrança exige migração/configuração futura aprovada.
  valor_cobrado_centavos bigint check (valor_cobrado_centavos is null),
  regra_versao integer check (regra_versao is null),
  check (fim_em is null or fim_em >= inicio_em)
);

commit;
