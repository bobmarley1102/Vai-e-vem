-- 080: administração, auditoria e configuração versionada (3 tabelas)
-- Somente a conta de Carlos é administradora. Sem autopromoção:
-- nenhuma política do app grava em admin_usuario (ver 090).
begin;

create table public.admin_usuario (
  id uuid primary key default gen_random_uuid(),
  auth_user_id uuid not null unique,
  nome text not null,
  papel text not null default 'administrador'
    check (papel in ('administrador','suporte')),
  ativo boolean not null default true,
  criado_em timestamptz not null default now()
);

create table public.auditoria (
  id uuid primary key default gen_random_uuid(),
  ator_tipo text not null check (ator_tipo in ('admin','suporte','sistema')),
  ator_id uuid,
  acao text not null,
  entidade text not null,
  entidade_id uuid,
  resumo_antes jsonb,
  resumo_depois jsonb,
  origem text,
  criado_em timestamptz not null default now()
);
create index auditoria_entidade_idx on public.auditoria (entidade, entidade_id, criado_em desc);
create index auditoria_criado_idx on public.auditoria (criado_em desc);

create table public.configuracao_sistema (
  id uuid primary key default gen_random_uuid(),
  chave text not null,
  versao integer not null check (versao > 0),
  valor jsonb not null,
  vigente_desde timestamptz not null default now(),
  -- Nulo somente no seed inicial (110), antes do bootstrap do administrador;
  -- versões seguintes exigem administrador (conferido na função de servidor).
  criado_por uuid references public.admin_usuario(id) on delete restrict,
  motivo text not null,
  criado_em timestamptz not null default now(),
  unique (chave, versao)
);

-- FKs para admin_usuario das tabelas criadas antes (020/030/040/070).
alter table public.documento_profissional
  add constraint documento_analisado_por_fk
  foreign key (analisado_por) references public.admin_usuario(id) on delete restrict;
alter table public.analise_profissional
  add constraint analise_decidido_por_fk
  foreign key (decidido_por) references public.admin_usuario(id) on delete restrict;
alter table public.contrato_evento
  add constraint contrato_evento_autorizado_por_fk
  foreign key (autorizado_por) references public.admin_usuario(id) on delete restrict;
alter table public.solicitacao
  add constraint solicitacao_urgente_negociado_por_fk
  foreign key (urgente_negociado_por) references public.admin_usuario(id) on delete restrict;
alter table public.periodo_faturamento
  add constraint periodo_fechado_por_fk
  foreign key (fechado_por) references public.admin_usuario(id) on delete restrict;
alter table public.fatura
  add constraint fatura_conferido_por_fk
  foreign key (demonstrativo_conferido_por) references public.admin_usuario(id) on delete restrict;
alter table public.pagamento_fatura
  add constraint pagamento_registrado_por_fk
  foreign key (registrado_por) references public.admin_usuario(id) on delete restrict;

commit;
