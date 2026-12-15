-- 070: faturamento empresarial e 5 proteções (4 tabelas)
-- Fechamento/geração/bloqueio/pagamento só por função de servidor.
begin;

create table public.periodo_faturamento (
  id uuid primary key default gen_random_uuid(),
  contrato_id uuid not null references public.contrato_empresarial(id) on delete restrict,
  inicio date not null,
  fim date not null,
  situacao text not null default 'aberto'
    check (situacao in ('aberto','em_conferencia','fechado')),
  fechado_em timestamptz,
  fechado_por uuid, -- FK para admin_usuario adicionada em 080
  criado_em timestamptz not null default now(),
  check (fim >= inicio)
);
create unique index periodo_um_aberto_por_contrato_idx
  on public.periodo_faturamento (contrato_id) where situacao = 'aberto';
-- Sobreposição de períodos do mesmo contrato: conferida na função de
-- fechamento/abertura em transação (trava de exclusão exige btree_gist;
-- avaliar na revisão se entra como extensão adicional).

create table public.item_faturavel (
  id uuid primary key default gen_random_uuid(),
  solicitacao_id uuid not null unique references public.solicitacao(id) on delete restrict,
  periodo_id uuid not null references public.periodo_faturamento(id) on delete restrict,
  contrato_id uuid not null references public.contrato_empresarial(id) on delete restrict,
  valor_centavos bigint not null check (valor_centavos >= 0),
  entrou_em timestamptz not null default now()
);
create index item_faturavel_periodo_idx on public.item_faturavel (periodo_id);
create index item_faturavel_contrato_idx on public.item_faturavel (contrato_id, entrou_em desc);

create table public.fatura (
  id uuid primary key default gen_random_uuid(),
  contrato_id uuid not null references public.contrato_empresarial(id) on delete restrict,
  periodo_id uuid not null unique references public.periodo_faturamento(id) on delete restrict,
  numero text not null unique,
  valor_centavos bigint not null check (valor_centavos >= 0),
  vencimento date not null,
  situacao text not null default 'aberta' check (situacao in
    ('aberta','gerada','bloqueada','parcialmente_paga','paga','atrasada')),
  demonstrativo_conferido_por uuid, -- FK para admin_usuario adicionada em 080
  demonstrativo_conferido_em timestamptz,
  gerada_em timestamptz,
  bloqueada_em timestamptz,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index fatura_contrato_idx on public.fatura (contrato_id, vencimento);
create index fatura_situacao_idx on public.fatura (situacao, vencimento);

create table public.pagamento_fatura (
  id uuid primary key default gen_random_uuid(),
  fatura_id uuid not null references public.fatura(id) on delete restrict,
  data_pagamento date not null,
  valor_centavos bigint not null check (valor_centavos > 0),
  forma text not null check (forma in ('pix','transferencia','boleto','dinheiro','outro')),
  comprovante_caminho text,
  registrado_por uuid not null, -- FK para admin_usuario adicionada em 080
  chave_idempotencia text not null unique,
  criado_em timestamptz not null default now()
);
create index pagamento_fatura_idx on public.pagamento_fatura (fatura_id, data_pagamento);

commit;
