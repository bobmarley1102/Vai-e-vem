-- 020: profissional — veículo, documentos e aprovação (3 tabelas)
-- CNH/CRLV só para verificação: cliente nunca lê (ver 090_rls_policies.sql).
begin;

create table public.veiculo (
  id uuid primary key default gen_random_uuid(),
  profissional_id uuid not null references public.perfil_profissional(id) on delete restrict,
  tipo text not null check (tipo in ('moto','carro')),
  placa text not null check (length(trim(placa)) >= 5),
  modelo text,
  cor text,
  ativo boolean not null default false, -- ativação só após análise no servidor
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index veiculo_profissional_ativo_idx on public.veiculo (profissional_id, ativo);

create table public.documento_profissional (
  id uuid primary key default gen_random_uuid(),
  profissional_id uuid not null references public.perfil_profissional(id) on delete restrict,
  tipo text not null,
  arquivo_caminho text not null,
  situacao_analise text not null default 'pendente'
    check (situacao_analise in ('pendente','aprovado','recusado','vencido')),
  analisado_por uuid, -- FK para admin_usuario adicionada em 080
  analisado_em timestamptz,
  validade date,
  criado_em timestamptz not null default now()
);
create index documento_profissional_idx
  on public.documento_profissional (profissional_id, situacao_analise);

create table public.analise_profissional (
  id uuid primary key default gen_random_uuid(),
  profissional_id uuid not null references public.perfil_profissional(id) on delete restrict,
  decisao text not null check (decisao in ('aprovado','recusado','bloqueado','desbloqueado')),
  justificativa text,
  decidido_por uuid not null, -- FK para admin_usuario adicionada em 080
  decidido_em timestamptz not null default now(),
  check (decisao not in ('recusado','bloqueado')
         or length(trim(coalesce(justificativa,''))) > 0)
);
create index analise_profissional_idx
  on public.analise_profissional (profissional_id, decidido_em desc);

commit;
