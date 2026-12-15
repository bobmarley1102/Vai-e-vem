-- 040: solicitações, paradas, despacho, eventos e prova (5 tabelas)
-- Preço final calculado SOMENTE no servidor; cliente nunca envia valor.
-- Criação e transições só por função de servidor (ver README).
begin;

create table public.solicitacao (
  id uuid primary key default gen_random_uuid(),
  tipo text not null check (tipo in ('corrida','entrega_pf','entrega_empresarial')),
  veiculo text not null check (veiculo in ('moto','carro')),
  modalidade_empresarial text check (modalidade_empresarial in ('economica','normal','urgente')),
  solicitante_passageiro_id uuid references public.perfil_passageiro(id) on delete restrict,
  empresa_id uuid references public.empresa(id) on delete restrict,
  solicitado_por uuid not null references public.pessoa(id) on delete restrict,
  origem_texto text not null,
  destino_texto text not null,
  origem_posicao geography(Point, 4326) not null,
  destino_posicao geography(Point, 4326) not null,
  distancia_rota_m integer not null check (distancia_rota_m >= 0),
  duracao_estimada_s integer check (duracao_estimada_s is null or duracao_estimada_s >= 0),
  preco_final_centavos bigint not null check (preco_final_centavos >= 0),
  regra_tarifaria_versao integer not null check (regra_tarifaria_versao > 0),
  fidelidade_desconto_centavos bigint not null default 0 check (fidelidade_desconto_centavos >= 0),
  dinamica_percentual numeric(6,3) not null default 0 check (dinamica_percentual between 0 and 25),
  deslocamento_m integer not null default 0 check (deslocamento_m >= 0),
  deslocamento_centavos bigint not null default 0 check (deslocamento_centavos >= 0),
  deslocamento_motivo_zero text,
  urgente_valor_negociado_centavos bigint check (urgente_valor_negociado_centavos is null or urgente_valor_negociado_centavos >= 0),
  urgente_negociado_por uuid, -- FK para admin_usuario adicionada em 080
  forma_pagamento text not null check (forma_pagamento in ('individual','contrato')),
  contrato_id uuid references public.contrato_empresarial(id) on delete restrict,
  objeto_descricao text,
  objeto_peso_g integer check (objeto_peso_g is null or objeto_peso_g between 1 and 20000),
  objeto_dimensoes_cm jsonb,
  objeto_valor_declarado_centavos bigint check (objeto_valor_declarado_centavos is null or objeto_valor_declarado_centavos >= 0),
  passageiros_qtd integer check (passageiros_qtd is null or passageiros_qtd >= 1),
  situacao text not null default 'criada' check (situacao in
    ('criada','ofertada','aceita','a_caminho_retirada','chegou_retirada',
     'em_andamento','concluida','cancelada_solicitante',
     'cancelada_profissional','expirada_sem_aceite')),
  profissional_id uuid references public.perfil_profissional(id) on delete restrict,
  veiculo_id uuid references public.veiculo(id) on delete restrict,
  oferta_expira_em timestamptz,
  criada_em timestamptz not null default now(),
  aceita_em timestamptz,
  chegou_em timestamptz,
  coletou_embarcou_em timestamptz,
  concluida_em timestamptz,
  cancelada_em timestamptz,
  cancelamento_motivo text,
  cancelado_por uuid references public.pessoa(id) on delete restrict,
  atualizado_em timestamptz not null default now(),
  -- Exatamente um solicitante: passageiro OU empresa.
  check ((solicitante_passageiro_id is not null) <> (empresa_id is not null)),
  -- Modalidade só na empresarial; PF sem modalidades empresariais.
  check ((tipo = 'entrega_empresarial') = (modalidade_empresarial is not null)),
  -- Moto: 1 passageiro.
  check (not (tipo = 'corrida' and veiculo = 'moto' and coalesce(passageiros_qtd,1) <> 1)),
  -- Faturamento pelo contrato exige contrato; individual não referencia contrato.
  check ((forma_pagamento = 'contrato') = (contrato_id is not null)),
  -- Urgente negociado sem dinâmica.
  check (urgente_valor_negociado_centavos is null or dinamica_percentual = 0),
  -- Dimensões 40x40x35 cm conferidas também no servidor (formato do jsonb).
  check (objeto_dimensoes_cm is null or (
    coalesce((objeto_dimensoes_cm->>'comprimento')::numeric,0) between 0 and 40 and
    coalesce((objeto_dimensoes_cm->>'largura')::numeric,0) between 0 and 40 and
    coalesce((objeto_dimensoes_cm->>'altura')::numeric,0) between 0 and 35))
);
create index solicitacao_situacao_idx on public.solicitacao (situacao, criada_em desc);
create index solicitacao_passageiro_idx on public.solicitacao (solicitante_passageiro_id, criada_em desc);
create index solicitacao_empresa_idx on public.solicitacao (empresa_id, criada_em desc);
create index solicitacao_profissional_idx on public.solicitacao (profissional_id, situacao);
create index solicitacao_origem_gist_idx on public.solicitacao using gist (origem_posicao);

create table public.parada (
  id uuid primary key default gen_random_uuid(),
  solicitacao_id uuid not null references public.solicitacao(id) on delete restrict,
  ordem integer not null check (ordem >= 1),
  endereco_texto text not null,
  posicao geography(Point, 4326) not null,
  situacao text not null default 'pendente' check (situacao in ('pendente','concluida')),
  concluida_em timestamptz,
  unique (solicitacao_id, ordem)
);

create table public.oferta_despacho (
  id uuid primary key default gen_random_uuid(),
  solicitacao_id uuid not null references public.solicitacao(id) on delete restrict,
  profissional_id uuid not null references public.perfil_profissional(id) on delete restrict,
  distancia_retirada_m integer not null check (distancia_retirada_m >= 0),
  ofertada_em timestamptz not null default now(),
  expira_em timestamptz not null,
  resposta text not null default 'pendente'
    check (resposta in ('pendente','aceita','recusada','expirada','substituida')),
  respondida_em timestamptz,
  check (expira_em > ofertada_em)
);
-- Uma oferta ativa por (solicitação, profissional).
create unique index oferta_ativa_unica_idx
  on public.oferta_despacho (solicitacao_id, profissional_id) where resposta = 'pendente';
-- Um único vencedor por solicitação (aceite atômico reforçado no servidor).
create unique index oferta_aceita_unica_idx
  on public.oferta_despacho (solicitacao_id) where resposta = 'aceita';
create index oferta_profissional_idx
  on public.oferta_despacho (profissional_id, resposta, expira_em);

create table public.evento_solicitacao (
  id uuid primary key default gen_random_uuid(),
  solicitacao_id uuid not null references public.solicitacao(id) on delete restrict,
  tipo_evento text not null,
  ator_tipo text not null check (ator_tipo in ('pessoa','admin','sistema')),
  ator_id uuid,
  posicao geography(Point, 4326),
  precisao_m integer check (precisao_m is null or precisao_m >= 0),
  detalhe jsonb not null default '{}'::jsonb,
  criado_em timestamptz not null default now()
);
create index evento_solicitacao_idx on public.evento_solicitacao (solicitacao_id, criado_em);

create table public.prova_entrega (
  id uuid primary key default gen_random_uuid(),
  solicitacao_id uuid not null unique references public.solicitacao(id) on delete restrict,
  foto_caminho text,
  codigo_confirmacao_hash text,
  recebido_por text,
  registrado_em timestamptz not null default now()
);

commit;
