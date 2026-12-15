-- 030: empresas e contratos (5 tabelas)
-- SOU EMPRESA sem contrato paga por entrega, como hoje.
-- Contrato ativo fatura; vencido/suspenso/não aprovado paga individual.
begin;

create table public.empresa (
  id uuid primary key default gen_random_uuid(),
  razao_social text not null,
  nome_fantasia text,
  documento_empresa text unique,
  responsavel_perfil_id uuid not null references public.perfil_passageiro(id) on delete restrict,
  situacao text not null default 'ativa' check (situacao in ('ativa','bloqueada')),
  pedidos_concluidos_mes integer not null default 0 check (pedidos_concluidos_mes >= 0),
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
-- Limitação explícita do MVP de teste: uma empresa por responsável.
-- Não é regra comercial definitiva. Para várias empresas por pessoa,
-- migração futura cria empresa_membro (pessoa/empresa/papel), remove
-- este índice e troca empresa_atual_id() por conferência de associação.
create unique index empresa_responsavel_unico_idx
  on public.empresa (responsavel_perfil_id);

create table public.solicitacao_contrato (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null references public.empresa(id) on delete restrict,
  necessidades text,
  volume_estimado text,
  situacao text not null default 'solicitado'
    check (situacao in ('solicitado','em_analise','aprovado','recusado')),
  analise_admin text,
  solicitado_por uuid not null references public.pessoa(id) on delete restrict,
  criado_em timestamptz not null default now(),
  decidido_em timestamptz
);

create table public.contrato_empresarial (
  id uuid primary key default gen_random_uuid(),
  empresa_id uuid not null references public.empresa(id) on delete restrict,
  situacao text not null check (situacao in ('ativo','vencido','suspenso','nao_aprovado')),
  modalidades_autorizadas text[] not null default '{}',
  condicoes_negociadas jsonb not null default '{}'::jsonb,
  limite_credito_centavos bigint not null check (limite_credito_centavos >= 0),
  dia_fechamento text not null,
  prazo_pagamento_dias integer not null check (prazo_pagamento_dias >= 0),
  vencimento_regra text not null,
  vigencia_inicio date not null,
  vigencia_fim date,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  check (vigencia_fim is null or vigencia_fim >= vigencia_inicio),
  check (modalidades_autorizadas <@ array['economica','normal','urgente']::text[])
);
-- Um contrato ativo por empresa.
create unique index contrato_um_ativo_por_empresa_idx
  on public.contrato_empresarial (empresa_id) where situacao = 'ativo';

create table public.contrato_evento (
  id uuid primary key default gen_random_uuid(),
  contrato_id uuid not null references public.contrato_empresarial(id) on delete restrict,
  tipo text not null check (tipo in
    ('criacao','alteracao_condicoes','novo_limite','suspensao','reativacao','negociacao')),
  detalhe jsonb not null default '{}'::jsonb,
  autorizado_por uuid not null, -- FK para admin_usuario adicionada em 080
  criado_em timestamptz not null default now()
);
create index contrato_evento_idx on public.contrato_evento (contrato_id, criado_em desc);

create table public.alerta_admin (
  id uuid primary key default gen_random_uuid(),
  tipo text not null check (tipo in
    ('limite_atingido','contrato_vencendo','ocorrencia_grave',
     'cota_infraestrutura','documento_vencendo','fatura_atrasada')),
  referencia jsonb not null default '{}'::jsonb,
  lido_em timestamptz,
  criado_em timestamptz not null default now()
);
create index alerta_admin_nao_lido_idx on public.alerta_admin (criado_em desc) where lido_em is null;

commit;
