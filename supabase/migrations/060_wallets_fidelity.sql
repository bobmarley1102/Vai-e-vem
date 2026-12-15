-- 060: carteiras separadas, livro-razão e fidelidade (3 tabelas)
-- historico_antigo_importado e dados_pix_profissional são FUTURAS.
-- Nenhuma escrita financeira pelo app: somente função de servidor.
begin;

create table public.carteira (
  id uuid primary key default gen_random_uuid(),
  perfil_passageiro_id uuid unique references public.perfil_passageiro(id) on delete restrict,
  perfil_profissional_id uuid unique references public.perfil_profissional(id) on delete restrict,
  tipo text not null check (tipo in ('passageiro','profissional')),
  saldo_centavos bigint not null default 0,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  check ((perfil_passageiro_id is not null) <> (perfil_profissional_id is not null)),
  check ((tipo = 'passageiro') = (perfil_passageiro_id is not null))
);

create table public.movimentacao_financeira (
  id uuid primary key default gen_random_uuid(),
  carteira_id uuid not null references public.carteira(id) on delete restrict,
  tipo text not null check (tipo in ('credito','debito','estorno')),
  valor_centavos bigint not null check (valor_centavos > 0),
  origem_tipo text not null check (origem_tipo in
    ('solicitacao','pagamento','ajuste_admin','estorno','pix_futuro')),
  origem_id uuid,
  estorna_movimentacao_id uuid references public.movimentacao_financeira(id) on delete restrict,
  chave_idempotencia text not null unique,
  saldo_apos_centavos bigint not null,
  descricao text,
  criado_por text not null,
  criado_em timestamptz not null default now(),
  check (tipo <> 'estorno' or estorna_movimentacao_id is not null)
);
create index movimentacao_carteira_idx
  on public.movimentacao_financeira (carteira_id, criado_em desc);

create table public.fidelidade_contagem (
  id uuid primary key default gen_random_uuid(),
  perfil_passageiro_id uuid references public.perfil_passageiro(id) on delete restrict,
  empresa_id uuid references public.empresa(id) on delete restrict,
  periodo text not null,
  concluidos_qtd integer not null default 0 check (concluidos_qtd >= 0),
  atualizado_em timestamptz not null default now(),
  check ((perfil_passageiro_id is not null) <> (empresa_id is not null))
);
create unique index fidelidade_passageiro_periodo_idx
  on public.fidelidade_contagem (perfil_passageiro_id, periodo)
  where perfil_passageiro_id is not null;
create unique index fidelidade_empresa_periodo_idx
  on public.fidelidade_contagem (empresa_id, periodo)
  where empresa_id is not null;

commit;
