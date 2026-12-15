-- 010: identidade, perfis e vinculação (5 tabelas essenciais)
-- NÃO EXECUTAR sem autorização expressa após revisão. Somente teste.
begin;

create table public.pessoa (
  id uuid primary key default gen_random_uuid(),
  auth_user_id uuid unique,
  nome text not null check (length(trim(nome)) > 0),
  situacao text not null default 'ativa' check (situacao in ('ativa','bloqueada')),
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

create table public.perfil_passageiro (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null unique references public.pessoa(id) on delete restrict,
  email_login text not null unique check (position('@' in email_login) > 1),
  telefone text,
  foto_caminho text,
  situacao text not null default 'ativo' check (situacao in ('ativo','bloqueado')),
  pedidos_concluidos integer not null default 0 check (pedidos_concluidos >= 0),
  avaliacao_media numeric(3,2) check (avaliacao_media is null or avaliacao_media between 1 and 5),
  avaliacao_qtd integer not null default 0 check (avaliacao_qtd >= 0),
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);

create table public.perfil_profissional (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null unique references public.pessoa(id) on delete restrict,
  whatsapp_login text not null unique,
  categoria text not null check (categoria in ('motoboy','motorista')),
  situacao_aprovacao text not null default 'em_analise'
    check (situacao_aprovacao in ('em_analise','aprovado','recusado','bloqueado')),
  justificativa_situacao text,
  online boolean not null default false,
  meta_diaria_centavos bigint check (meta_diaria_centavos is null or meta_diaria_centavos >= 0),
  avaliacao_media numeric(3,2) check (avaliacao_media is null or avaliacao_media between 1 and 5),
  avaliacao_qtd integer not null default 0 check (avaliacao_qtd >= 0),
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  check (situacao_aprovacao not in ('recusado','bloqueado')
         or length(trim(coalesce(justificativa_situacao,''))) > 0)
);

create table public.vinculo_perfis (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null references public.pessoa(id) on delete restrict,
  perfil_passageiro_id uuid not null unique references public.perfil_passageiro(id) on delete restrict,
  perfil_profissional_id uuid not null unique references public.perfil_profissional(id) on delete restrict,
  metodo_confirmacao text not null,
  confirmado_em timestamptz not null default now()
);

create table public.codigo_verificacao (
  id uuid primary key default gen_random_uuid(),
  destino text not null,
  canal text not null check (canal in ('email','whatsapp')),
  finalidade text not null check (finalidade in ('cadastro','vinculacao','recuperacao')),
  codigo_hash text not null,
  expira_em timestamptz not null,
  tentativas integer not null default 0 check (tentativas >= 0),
  usado_em timestamptz,
  criado_em timestamptz not null default now(),
  check (expira_em > criado_em)
);
create index codigo_verificacao_busca_idx
  on public.codigo_verificacao (destino, finalidade, criado_em desc);

commit;
