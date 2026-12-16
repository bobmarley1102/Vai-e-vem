-- 126: VAI E VEM v11 (SERVIDOR, somente Supabase de TESTE)
-- Autorizado por Carlos (lista v11). Sem producao, sem custo, sem dado
-- real novo, sem credencial, sem dinheiro real.
-- 1) Despacho automatico: online + aprovado + livre + preferencia de
--    servico (entregas/passageiros/ambos) + veiculo ativo compativel +
--    posicao fresca dentro do raio; validade da oferta; aceite atomico;
--    some para os demais. Defaults de TESTE configuraveis pelo admin
--    (raio 5000 m, validade 60 s, presenca fresca 180 s) -- raio/validade
--    nao tinham numero definido por Carlos: ASSUMPTION sinalizada.
-- 2) Negociacao opcional Economica (corrida): cliente oferece, profissional
--    aceita / recusa sem punicao / contrapropoe (valores rapidos
--    oferta+1, oferta+2, referencia+1), cliente aceita/recusa contraproposta;
--    expiracao + idempotencia; preco acordado vira o final dos dois lados.
-- 3) Dinamica por falta (demanda/online na regiao, como v10):
--    09:00-11:30 ate 10%, 11:30-13:30 ate 15%, 13:30-15:30 ate 10%,
--    20:00-22:00 ate 15% (proporcional a falta, como a madrugada);
--    pico/madrugada/chuva anteriores preservados; teto 25%; admin controla.
-- 4) Indicacao: R$ 3,00 de credito na carteira de quem indicou + R$ 3,00
--    de desconto (proximo pedido) para quem foi indicado, SOMENTE apos a
--    primeira solicitacao paga e concluida do indicado; idempotente e
--    antifraude (autoindicacao, indicacao apos a 1a conclusao, indicador
--    executando o proprio pedido indicado nao liberam beneficio).
-- 5) Repasse semanal na SEGUNDA-FEIRA + resgate antecipado existente.
-- 6) Espera: passageiro 2 min gratis, entrega 2, presencial banco/cartorio
--    5; depois R$ 0,50/min proporcional ao segundo, do CHEGUEI ate retomar
--    (retomar_apos_espera) ou concluir.
-- 7) Cancelamento: antes do aceite e antes do deslocamento, gratis;
--    cliente apos deslocamento iniciado paga R$ 5,00 (compensacao ao
--    profissional -- ASSUMPTION); profissional cancela sem taxa ao cliente.
-- 8) Fidelidade empresarial 0/5/8% com teto 8%, limiares configuraveis
--    pelo admin; defaults 10-19 concluidos = 5%, 20+ = 8%
--    (ASSUMPTION sinalizada, mapeada das faixas anteriores).
-- 9) Pix SOMENTE homologacao/simulacao: estrutura + cobranca simulada,
--    nenhuma credencial, nenhum dinheiro real, ambiente travado.
-- 10) FCM: registro de dispositivo existente (121) + fila de notificacao
--     (pendente_fcm/sem_dispositivo); envio real depende do Firebase.
-- Compatibilidade: assinaturas usadas pelo app v10 preservadas; RPCs novas
-- tem sufixo _v11 ou nome proprio (sem overload ambiguo no PostgREST).
begin;

-- ================= colunas novas =================
alter table public.perfil_profissional add column if not exists
  preferencia_servico text not null default 'ambos'
  check (preferencia_servico in ('entregas','passageiros','ambos'));

alter table public.solicitacao add column if not exists preco_referencia_centavos bigint;
alter table public.solicitacao add column if not exists valor_profissional_centavos bigint;
alter table public.solicitacao add column if not exists negociacao_ativa boolean not null default false;
alter table public.solicitacao add column if not exists negociacao_situacao text
  check (negociacao_situacao is null or negociacao_situacao in
    ('aguardando_profissional','contraproposta_pendente','acordada',
     'encerrada_sem_acordo','expirada'));
alter table public.solicitacao add column if not exists oferta_cliente_centavos bigint
  check (oferta_cliente_centavos is null or oferta_cliente_centavos > 0);
alter table public.solicitacao add column if not exists preco_acordado_centavos bigint
  check (preco_acordado_centavos is null or preco_acordado_centavos > 0);
alter table public.solicitacao add column if not exists negociacao_expira_em timestamptz;
alter table public.solicitacao add column if not exists espera_tipo text
  check (espera_tipo is null or espera_tipo in
    ('passageiro','entrega','presencial_banco_cartorio'));
alter table public.solicitacao add column if not exists espera_valor_centavos bigint not null default 0;
alter table public.solicitacao add column if not exists taxa_cancelamento_centavos bigint not null default 0;
alter table public.solicitacao add column if not exists deslocamento_iniciado_em timestamptz;
alter table public.solicitacao add column if not exists desconto_indicacao_centavos bigint not null default 0;
alter table public.solicitacao add column if not exists pagamento_confirmado_em timestamptz;

update public.solicitacao set
  preco_referencia_centavos = coalesce(preco_referencia_centavos, preco_final_centavos),
  valor_profissional_centavos = coalesce(valor_profissional_centavos, preco_final_centavos),
  espera_tipo = coalesce(espera_tipo,
    case when tipo = 'corrida' then 'passageiro' else 'entrega' end);

alter table public.indicacao add column if not exists desconto_disponivel_centavos bigint not null default 0;
alter table public.indicacao add column if not exists desconto_usado_em timestamptz;
alter table public.indicacao add column if not exists desconto_solicitacao_id uuid
  references public.solicitacao(id) on delete restrict;
alter table public.indicacao add column if not exists beneficio_liberado_em timestamptz;
alter table public.indicacao add column if not exists primeira_solicitacao_id uuid
  references public.solicitacao(id) on delete restrict;
alter table public.indicacao add column if not exists antifraude_motivo text;

alter table public.solicitacao_resgate add column if not exists tipo_resgate text
  not null default 'antecipado' check (tipo_resgate in ('antecipado','semanal_segunda'));

alter table public.medicao_espera add column if not exists espera_tipo text;
alter table public.medicao_espera add column if not exists segundos_excedentes integer;

-- libera cobranca de espera (050 travava valor/regra nulos ate decisao;
-- a decisao chegou na lista v11) e amplia situacoes/origens novas.
do $$
declare r record;
begin
  for r in select conname from pg_constraint
    where conrelid = 'public.medicao_espera'::regclass and contype = 'c'
      and (pg_get_constraintdef(oid) like '%valor_cobrado_centavos IS NULL%'
        or pg_get_constraintdef(oid) like '%regra_versao IS NULL%') loop
    execute format('alter table public.medicao_espera drop constraint %I', r.conname);
  end loop;
  for r in select conname from pg_constraint
    where conrelid = 'public.indicacao'::regclass and contype = 'c'
      and pg_get_constraintdef(oid) like '%registrada_beneficio_a_definir%' loop
    execute format('alter table public.indicacao drop constraint %I', r.conname);
  end loop;
  for r in select conname from pg_constraint
    where conrelid = 'public.movimentacao_financeira'::regclass and contype = 'c'
      and pg_get_constraintdef(oid) like '%origem_tipo%' loop
    execute format('alter table public.movimentacao_financeira drop constraint %I', r.conname);
  end loop;
end $$;
alter table public.indicacao add constraint indicacao_situacao_v11_check
  check (situacao in ('registrada_beneficio_a_definir','registrada',
    'beneficio_liberado','desconto_utilizado','inelegivel','cancelada'));
alter table public.movimentacao_financeira add constraint movimentacao_origem_v11_check
  check (origem_tipo in ('solicitacao','pagamento','ajuste_admin','estorno',
    'pix_futuro','indicacao','cancelamento','espera','repasse_semanal','pix_simulado'));

-- ================= tabelas novas =================
create table if not exists public.negociacao_oferta (
  id uuid primary key default gen_random_uuid(),
  solicitacao_id uuid not null references public.solicitacao(id) on delete restrict,
  profissional_id uuid references public.perfil_profissional(id) on delete restrict,
  autor_tipo text not null check (autor_tipo in ('cliente','profissional')),
  valor_centavos bigint not null check (valor_centavos > 0),
  situacao text not null default 'pendente' check (situacao in
    ('pendente','aceita','recusada','expirada','substituida')),
  chave_idempotencia text,
  expira_em timestamptz not null,
  respondida_em timestamptz,
  criado_em timestamptz not null default now()
);
create unique index if not exists negociacao_idempotencia_idx
  on public.negociacao_oferta (autor_tipo, profissional_id, chave_idempotencia)
  where chave_idempotencia is not null;
create unique index if not exists negociacao_aceita_unica_idx
  on public.negociacao_oferta (solicitacao_id) where situacao = 'aceita';
create index if not exists negociacao_solicitacao_idx
  on public.negociacao_oferta (solicitacao_id, situacao, criado_em);

create table if not exists public.pix_transacao (
  id uuid primary key default gen_random_uuid(),
  tipo text not null check (tipo in ('cobranca_cliente','resgate_profissional')),
  solicitacao_id uuid references public.solicitacao(id) on delete restrict,
  resgate_id uuid references public.solicitacao_resgate(id) on delete restrict,
  valor_centavos bigint not null check (valor_centavos > 0),
  ambiente text not null default 'homologacao' check (ambiente = 'homologacao'),
  provedor text,
  txid text not null unique,
  copia_cola_simulado text not null,
  situacao text not null default 'criada_simulada' check (situacao in
    ('criada_simulada','paga_simulada','recusada_simulada','expirada','cancelada')),
  chave_idempotencia text not null,
  expira_em timestamptz not null default (now() + interval '30 minutes'),
  confirmada_em timestamptz,
  criado_em timestamptz not null default now(),
  unique (tipo, chave_idempotencia)
);
create index if not exists pix_solicitacao_idx on public.pix_transacao (solicitacao_id, criado_em desc);

create table if not exists public.fila_notificacao_push (
  id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null references public.pessoa(id) on delete restrict,
  dispositivo_id uuid references public.dispositivo_push(id) on delete restrict,
  tipo text not null,
  payload jsonb not null default '{}'::jsonb,
  situacao text not null default 'pendente_fcm' check (situacao in
    ('pendente_fcm','sem_dispositivo','enviada','falhou','cancelada')),
  criado_em timestamptz not null default now(),
  enviado_em timestamptz
);
create index if not exists fila_push_situacao_idx
  on public.fila_notificacao_push (situacao, criado_em);

do $$
declare t text;
begin
  foreach t in array array['negociacao_oferta','pix_transacao','fila_notificacao_push'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('alter table public.%I force row level security', t);
    execute format('revoke all on public.%I from public, anon, authenticated', t);
    if not exists (select 1 from pg_trigger where tgname = t || '_escrita_servidor') then
      execute format('create trigger %I before insert or update or delete on public.%I '
        || 'for each row execute function public.bloquear_escrita_critica_app()',
        t || '_escrita_servidor', t);
    end if;
  end loop;
end $$;

-- ================= configuracoes v11 (versionadas, admin) =================
do $$
declare v_admin uuid; v_atual public.configuracao_sistema%rowtype;
  v_valor jsonb; v_dem jsonb; v_nova integer;
begin
  select id into v_admin from public.admin_usuario
    where papel = 'administrador' and ativo order by criado_em limit 1;

  -- dinamica: faixas novas por falta (maximos definidos por Carlos)
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:dinamica'));
  select * into v_atual from public.configuracao_sistema
    where chave = 'dinamica' and vigente_desde <= now() order by versao desc limit 1;
  if v_atual.id is not null
     and not (coalesce(v_atual.valor->'vigente'->'demanda','{}'::jsonb)
              ? 'demanda_09_1130_max_percentual') then
    v_dem := coalesce(v_atual.valor->'vigente'->'demanda','{}'::jsonb) || jsonb_build_object(
      'demanda_09_1130_max_percentual', 10,
      'demanda_1130_1330_max_percentual', 15,
      'demanda_1330_1530_max_percentual', 10,
      'demanda_20_22_max_percentual', 15,
      'demanda_20_22_percentual', 15,
      'observacao_v11', 'Faixas por falta proporcionais ao maximo da faixa '
        || '(09-11:30 ate 10, 11:30-13:30 ate 15, 13:30-15:30 ate 10, '
        || '20-22 ate 15). Pico/madrugada/chuva/teto 25 preservados.');
    v_valor := jsonb_set(v_atual.valor, '{vigente,demanda}', v_dem);
    select coalesce(max(versao),0)+1 into v_nova
      from public.configuracao_sistema where chave = 'dinamica';
    insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
    values ('dinamica', v_nova, v_valor, now(), v_admin,
      '126 v11: faixas de demanda por falta definidas por Carlos');
  end if;

  -- fidelidade empresarial 0/5/8 teto 8 (defaults ASSUMPTION sinalizada)
  select * into v_atual from public.configuracao_sistema
    where chave = 'fidelidade' and vigente_desde <= now() order by versao desc limit 1;
  if v_atual.id is not null
     and coalesce((v_atual.valor->'empresarial'->>'teto_percentual')::numeric, -1) <> 8 then
    v_valor := jsonb_set(v_atual.valor, '{empresarial}', jsonb_build_object(
      'faixas_pedidos', jsonb_build_array(0,10,20),
      'percentuais', jsonb_build_array(0,5,8),
      'teto_percentual', 8,
      'desconto_ativo', true,
      'observacao', 'ASSUMPTION v11: 10-19 concluidos = 5%, 20+ = 8% '
        || '(mapeado das faixas anteriores); limiares configuraveis pelo admin.'));
    select coalesce(max(versao),0)+1 into v_nova
      from public.configuracao_sistema where chave = 'fidelidade';
    insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
    values ('fidelidade', v_nova, v_valor, now(), v_admin,
      '126 v11: fidelidade empresarial 0/5/8 teto 8');
  end if;

  -- espera + cancelamento definidos
  select * into v_atual from public.configuracao_sistema
    where chave = 'espera' and vigente_desde <= now() order by versao desc limit 1;
  if v_atual.id is not null
     and not coalesce((v_atual.valor->>'regra_definida')::boolean, false) then
    select coalesce(max(versao),0)+1 into v_nova
      from public.configuracao_sistema where chave = 'espera';
    insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
    values ('espera', v_nova, jsonb_build_object(
      'regra_definida', true, 'cobranca_ativa', true, 'medicao_ativa', true,
      'centavos_por_minuto', 50, 'proporcional_ao_segundo', true,
      'minutos_gratis', jsonb_build_object('passageiro',2,'entrega',2,
        'presencial_banco_cartorio',5),
      'taxa_cancelamento_apos_deslocamento_centavos', 500,
      'observacao', 'Espera do CHEGUEI ate retomar/concluir; cancelamento '
        || 'gratis antes do aceite e antes do deslocamento.'),
      now(), v_admin, '126 v11: espera e cancelamento definidos por Carlos');
  end if;

  -- despacho automatico (defaults de teste, admin ajusta)
  select * into v_atual from public.configuracao_sistema
    where chave = 'despacho' and vigente_desde <= now() order by versao desc limit 1;
  if v_atual.id is not null and (v_atual.valor->>'raio_m') is null then
    select coalesce(max(versao),0)+1 into v_nova
      from public.configuracao_sistema where chave = 'despacho';
    insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
    values ('despacho', v_nova, jsonb_build_object(
      'raio_m', 5000, 'validade_oferta_s', 60, 'presenca_fresca_s', 180,
      'negociacao_validade_s', 120,
      'negociacao_contraproposta_max_percentual_referencia', 110,
      'observacao', 'ASSUMPTION v11 (teste): raio/validade nao tinham numero '
        || 'definido; defaults configuraveis pelo admin.'),
      now(), v_admin, '126 v11: despacho automatico');
  end if;

  -- indicacao R$3 + R$3 apos primeira paga concluida
  select * into v_atual from public.configuracao_sistema
    where chave = 'indicacao' and vigente_desde <= now() order by versao desc limit 1;
  if v_atual.id is not null
     and not coalesce((v_atual.valor->>'beneficio_definido')::boolean, false) then
    v_valor := coalesce(v_atual.valor,'{}'::jsonb) || jsonb_build_object(
      'beneficio_definido', true,
      'credito_indicador_centavos', 300,
      'desconto_indicado_centavos', 300,
      'liberacao', 'apos_primeira_solicitacao_paga_e_concluida_do_indicado',
      'observacao', 'Credito na carteira de quem indicou; desconto do '
        || 'indicado aplicado no proximo pedido (plataforma subsidia, '
        || 'profissional recebe o valor sem o desconto de indicacao).');
    select coalesce(max(versao),0)+1 into v_nova
      from public.configuracao_sistema where chave = 'indicacao';
    insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
    values ('indicacao', v_nova, v_valor, now(), v_admin,
      '126 v11: indicacao R$3 + R$3 definida por Carlos');
  end if;
end $$;

insert into public.configuracao_sistema (chave, versao, valor, motivo) values
('repasse', 1, '{"dia_semana":"segunda-feira","dia_iso":1,
  "antecipado_disponivel":true,
  "observacao":"Repasse semanal na segunda-feira; resgate antecipado pela carteira continua disponivel."}'::jsonb,
 '126 v11: repasse semanal segunda-feira'),
('pix', 1, '{"ambiente":"homologacao","simulacao_ativa":true,"provedor":null,
  "credenciais_configuradas":false,"dinheiro_real":false,
  "observacao":"Somente estrutura/simulacao de homologacao. Sem credencial e sem dinheiro real ate decisao e contratacao por Carlos."}'::jsonb,
 '126 v11: Pix homologacao/simulacao')
on conflict (chave, versao) do nothing;

-- ================= helpers internos (sem grant ao app) =================
create or replace function public.config_atual_v11(p_chave text)
returns jsonb language sql stable security definer
set search_path = public, pg_temp as $$
  select valor from public.configuracao_sistema
   where chave = p_chave and vigente_desde <= now()
   order by versao desc limit 1
$$;

create or replace function public.admin_atual_id_v11()
returns uuid language sql stable security definer
set search_path = public, pg_temp as $$
  select id from public.admin_usuario
   where auth_user_id = auth.uid() and papel = 'administrador' and ativo
$$;

create or replace function public.enfileirar_push_v11(
  p_pessoa_id uuid, p_tipo text, p_payload jsonb default '{}'::jsonb)
returns uuid language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_disp uuid; v_id uuid;
begin
  if p_pessoa_id is null then return null; end if;
  select id into v_disp from public.dispositivo_push
   where pessoa_id = p_pessoa_id and ativo order by atualizado_em desc limit 1;
  insert into public.fila_notificacao_push (pessoa_id, dispositivo_id, tipo, payload, situacao)
  values (p_pessoa_id, v_disp, p_tipo, coalesce(p_payload,'{}'::jsonb),
    case when v_disp is null then 'sem_dispositivo' else 'pendente_fcm' end)
  returning id into v_id;
  return v_id;
end $$;

-- movimentacao idempotente interna (credito/debito; valor 0 = nada)
create or replace function public.movimentar_interno_v11(
  p_carteira_id uuid, p_tipo text, p_valor_centavos bigint,
  p_origem_tipo text, p_origem_id uuid, p_chave text, p_descricao text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_cart public.carteira%rowtype; v_exist public.movimentacao_financeira%rowtype;
  v_saldo bigint; v_id uuid;
begin
  if p_carteira_id is null or coalesce(p_valor_centavos,0) = 0 then
    return jsonb_build_object('movimentacao_id', null, 'valor_centavos', 0);
  end if;
  if p_valor_centavos < 0 or p_tipo not in ('credito','debito') then
    raise exception 'movimentacao_invalida'; end if;
  select * into v_exist from public.movimentacao_financeira
   where chave_idempotencia = p_chave;
  if found then
    return jsonb_build_object('movimentacao_id', v_exist.id,
      'saldo_apos_centavos', v_exist.saldo_apos_centavos, 'repetida', true);
  end if;
  select * into v_cart from public.carteira where id = p_carteira_id for update;
  if not found then raise exception 'carteira_nao_encontrada'; end if;
  v_saldo := v_cart.saldo_centavos
    + case when p_tipo = 'debito' then -p_valor_centavos else p_valor_centavos end;
  insert into public.movimentacao_financeira (carteira_id, tipo, valor_centavos,
    origem_tipo, origem_id, chave_idempotencia, saldo_apos_centavos, descricao, criado_por)
  values (p_carteira_id, p_tipo, p_valor_centavos, p_origem_tipo, p_origem_id,
    p_chave, v_saldo, p_descricao, 'servidor:v11')
  on conflict (chave_idempotencia) do nothing returning id into v_id;
  if v_id is null then
    select * into v_exist from public.movimentacao_financeira
     where chave_idempotencia = p_chave;
    return jsonb_build_object('movimentacao_id', v_exist.id,
      'saldo_apos_centavos', v_exist.saldo_apos_centavos, 'repetida', true);
  end if;
  update public.carteira set saldo_centavos = v_saldo, atualizado_em = now()
   where id = p_carteira_id;
  return jsonb_build_object('movimentacao_id', v_id,
    'saldo_apos_centavos', v_saldo, 'repetida', false);
end $$;

-- carteira da pessoa (passageiro primeiro; cria se o perfil existe)
create or replace function public.carteira_da_pessoa_v11(p_pessoa_id uuid)
returns uuid language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_id uuid; v_perfil uuid;
begin
  select c.id into v_id from public.carteira c
    join public.perfil_passageiro pp on pp.id = c.perfil_passageiro_id
   where pp.pessoa_id = p_pessoa_id;
  if v_id is not null then return v_id; end if;
  select c.id into v_id from public.carteira c
    join public.perfil_profissional pr on pr.id = c.perfil_profissional_id
   where pr.pessoa_id = p_pessoa_id;
  if v_id is not null then return v_id; end if;
  select id into v_perfil from public.perfil_passageiro where pessoa_id = p_pessoa_id;
  if v_perfil is not null then
    insert into public.carteira (perfil_passageiro_id, tipo)
    values (v_perfil, 'passageiro')
    on conflict (perfil_passageiro_id) do nothing returning id into v_id;
    if v_id is null then
      select id into v_id from public.carteira where perfil_passageiro_id = v_perfil;
    end if;
    return v_id;
  end if;
  select id into v_perfil from public.perfil_profissional where pessoa_id = p_pessoa_id;
  if v_perfil is not null then
    insert into public.carteira (perfil_profissional_id, tipo)
    values (v_perfil, 'profissional')
    on conflict (perfil_profissional_id) do nothing returning id into v_id;
    if v_id is null then
      select id into v_id from public.carteira where perfil_profissional_id = v_perfil;
    end if;
  end if;
  return v_id;
end $$;

-- ================= preco v11 (faixas novas + fidelidade empresarial) =================
-- Mesma assinatura interna da v10: chamadores antigos passam a usar as
-- regras v11. Empresarial: p_pedidos_concluidos = concluidos da empresa.
create or replace function public.calcular_preco_v10_em(
  p_tipo text, p_veiculo text, p_modalidade text,
  p_distancia_m integer, p_pedidos_concluidos integer,
  p_quando timestamptz, p_ida_volta boolean default false,
  p_chuva_override boolean default null,
  p_urgente_negociado boolean default false,
  p_retirada_lat double precision default null,
  p_retirada_lng double precision default null,
  p_online_override integer default null,
  p_pendentes_override integer default null)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare t jsonb; d jsonb; f jsonb; iv jsonb; dem jsonb; v_fid jsonb;
  v_km numeric; v_cent_km bigint; v_minimo bigint; v_base bigint;
  v_din numeric := 0; v_hora time; v_desc_pct numeric := 0; v_desc bigint;
  v_final bigint; v_versao integer; v_din_versao integer;
  v_pico numeric; v_chuva_pct numeric; v_teto numeric; v_chuva_ativa boolean;
  v_iv_cent_km bigint; v_raio integer; v_fresca integer; v_janela integer;
  v_limiar numeric; v_razao_max numeric; v_online integer; v_pendentes integer;
  v_demanda integer; v_razao numeric; v_falta numeric; v_faixa text := 'normal';
  v_pct_faixa numeric := 0; v_ponto geography; i integer;
  v_faixas jsonb; v_pcts jsonb;
begin
  if p_quando is null then raise exception 'instante_obrigatorio'; end if;
  if p_veiculo not in ('moto','carro') then raise exception 'veiculo_invalido'; end if;
  if coalesce(p_ida_volta,false) and p_tipo not in ('entrega_pf','entrega_empresarial') then
    raise exception 'ida_volta_somente_entrega'; end if;
  if (p_retirada_lat is null) <> (p_retirada_lng is null)
     or p_retirada_lat not between -90 and 90
     or p_retirada_lng not between -180 and 180 then
    raise exception 'coordenada_retirada_invalida'; end if;
  select valor, versao into t, v_versao from public.configuracao_sistema
    where chave='tarifas' and vigente_desde <= p_quando order by versao desc limit 1;
  select valor, versao into d, v_din_versao from public.configuracao_sistema
    where chave='dinamica' and vigente_desde <= p_quando order by versao desc limit 1;
  select valor into f from public.configuracao_sistema
    where chave='fidelidade' and vigente_desde <= p_quando order by versao desc limit 1;
  select valor into iv from public.configuracao_sistema
    where chave='ida_volta' and vigente_desde <= p_quando order by versao desc limit 1;
  if t is null or d is null or p_distancia_m is null or p_distancia_m < 0 then
    raise exception 'config_ou_distancia_invalida'; end if;
  v_km := p_distancia_m / 1000.0;
  if p_tipo = 'corrida' then
    v_cent_km := (t->>('corrida_'||p_veiculo||'_centavos_km'))::bigint;
    v_minimo := coalesce((t->>('corrida_'||p_veiculo||'_minimo_centavos'))::bigint, 0);
  elsif p_tipo = 'entrega_pf' then
    v_cent_km := (t->>('entrega_pf_'||p_veiculo||'_centavos_km'))::bigint;
    v_minimo := (t->>('entrega_pf_'||p_veiculo||'_minimo_centavos'))::bigint;
  elsif p_tipo = 'entrega_empresarial' then
    if p_modalidade not in ('economica','normal','urgente') then
      raise exception 'modalidade_invalida'; end if;
    v_cent_km := (t->'empresarial'->p_modalidade->>(p_veiculo||'_centavos_km'))::bigint;
    v_minimo := (t->'empresarial'->>'minimo_centavos')::bigint;
  else raise exception 'tipo_invalido'; end if;
  if v_cent_km is null then raise exception 'tarifa_nao_encontrada'; end if;
  if coalesce(p_ida_volta,false) then
    v_iv_cent_km := coalesce((iv->>'centavos_km')::bigint, 180);
    if p_tipo = 'entrega_empresarial' then
      v_base := greatest(round(v_km * v_cent_km + v_km * v_iv_cent_km)::bigint, v_minimo);
    else
      v_base := greatest(round(2 * v_km * v_iv_cent_km)::bigint, v_minimo);
    end if;
  else
    v_base := greatest(round(v_km * v_cent_km)::bigint, v_minimo);
  end if;

  dem := coalesce(d->'vigente'->'demanda','{}'::jsonb);
  v_pico := coalesce((d->'vigente'->>'pico_percentual')::numeric, 0);
  v_chuva_pct := coalesce((d->'vigente'->>'chuva_manual_percentual')::numeric, 0);
  v_teto := least(coalesce((d->'vigente'->>'teto_percentual')::numeric, 0), 25);
  v_chuva_ativa := coalesce(p_chuva_override,
    (d->'vigente'->>'chuva_manual_ativa')::boolean, false);
  v_raio := coalesce((dem->>'raio_m')::integer, 5000);
  v_fresca := coalesce((dem->>'presenca_fresca_s')::integer, 180);
  v_janela := coalesce((dem->>'janela_pendentes_min')::integer, 15);
  v_limiar := coalesce((dem->>'limiar_falta_razao')::numeric, 0.5);
  v_razao_max := greatest(coalesce((dem->>'razao_falta_maxima')::numeric, 2.0), v_limiar + 0.1);
  if p_retirada_lat is not null then
    v_ponto := st_setsrid(st_makepoint(p_retirada_lng,p_retirada_lat),4326)::geography;
  end if;
  if p_online_override is not null then v_online := greatest(p_online_override,0);
  else
    select count(*)::integer into v_online
    from public.presenca_profissional pr
    join public.perfil_profissional pp on pp.id = pr.profissional_id
    where pp.situacao_aprovacao='aprovado' and pr.online and not pr.em_servico
      and pr.atualizado_em >= p_quando - make_interval(secs => v_fresca)
      and (v_ponto is null or (pr.posicao is not null
           and st_dwithin(pr.posicao, v_ponto, v_raio)));
  end if;
  if p_pendentes_override is not null then v_pendentes := greatest(p_pendentes_override,0);
  else
    select count(*)::integer into v_pendentes
    from public.solicitacao s
    where s.situacao in ('criada','ofertada')
      and s.criada_em >= p_quando - make_interval(mins => v_janela)
      and (v_ponto is null or st_dwithin(s.origem_posicao, v_ponto, v_raio));
  end if;
  v_demanda := v_pendentes + 1;
  v_razao := case when v_online = 0 then v_razao_max
                  else v_demanda::numeric / v_online end;
  v_falta := least(1, greatest(0, (v_razao - v_limiar) / (v_razao_max - v_limiar)));
  v_hora := (p_quando at time zone 'America/Sao_Paulo')::time;
  if v_hora >= coalesce((dem->>'madrugada_inicio')::time,'22:00'::time)
     or v_hora < coalesce((dem->>'madrugada_fim')::time,'05:00'::time) then
    v_faixa := 'madrugada';
    v_pct_faixa := coalesce((dem->>'madrugada_minimo_percentual')::numeric,15)
      + (coalesce((dem->>'madrugada_maximo_percentual')::numeric,25)
         - coalesce((dem->>'madrugada_minimo_percentual')::numeric,15)) * v_falta;
  elsif (v_hora >= coalesce((dem->>'pico_manha_inicio')::time,'07:00'::time)
         and v_hora < coalesce((dem->>'pico_manha_fim')::time,'09:00'::time))
     or (v_hora >= coalesce((dem->>'pico_tarde_inicio')::time,'17:00'::time)
         and v_hora < coalesce((dem->>'pico_tarde_fim')::time,'20:00'::time)) then
    v_faixa := 'pico';
    v_pct_faixa := case when v_razao >= v_limiar then v_pico else 0 end;
  elsif v_hora >= '05:00' and v_hora < '06:00' then
    v_faixa := 'demanda_05_06';
    v_pct_faixa := coalesce((dem->>'demanda_05_06_percentual')::numeric,0) * v_falta;
  elsif v_hora >= '09:00' and v_hora < '11:30' then
    v_faixa := 'demanda_09_1130';
    v_pct_faixa := coalesce((dem->>'demanda_09_1130_max_percentual')::numeric,10) * v_falta;
  elsif v_hora >= '11:30' and v_hora < '13:30' then
    v_faixa := 'demanda_1130_1330';
    v_pct_faixa := coalesce((dem->>'demanda_1130_1330_max_percentual')::numeric,15) * v_falta;
  elsif v_hora >= '13:30' and v_hora < '15:30' then
    v_faixa := 'demanda_1330_1530';
    v_pct_faixa := coalesce((dem->>'demanda_1330_1530_max_percentual')::numeric,10) * v_falta;
  elsif v_hora >= '20:00' and v_hora < '22:00' then
    v_faixa := 'demanda_20_22';
    v_pct_faixa := coalesce((dem->>'demanda_20_22_max_percentual')::numeric,
      (dem->>'demanda_20_22_percentual')::numeric,15) * v_falta;
  else
    v_faixa := 'programada_sem_acrescimo'; -- 06-07 e 15:30-17
    v_pct_faixa := 0;
  end if;
  v_din := v_pct_faixa;
  if v_chuva_ativa then v_din := v_din + v_chuva_pct; end if;
  v_din := least(v_din, v_teto);
  if coalesce(p_urgente_negociado,false)
     and p_tipo='entrega_empresarial' and p_modalidade='urgente' then
    v_din := 0; end if;

  -- fidelidade generica por config: PF (0/5/7/10) ou empresarial (0/5/8, teto 8)
  v_fid := case when p_tipo = 'entrega_empresarial'
                then f->'empresarial' else f->'pf' end;
  if coalesce((v_fid->>'desconto_ativo')::boolean, false) then
    v_faixas := v_fid->'faixas_pedidos'; v_pcts := v_fid->'percentuais';
    if v_faixas is not null and v_pcts is not null then
      for i in 0 .. least(jsonb_array_length(v_faixas), jsonb_array_length(v_pcts)) - 1 loop
        if coalesce(p_pedidos_concluidos,0) >= (v_faixas->>i)::integer then
          v_desc_pct := (v_pcts->>i)::numeric;
        end if;
      end loop;
    end if;
    if p_tipo = 'entrega_empresarial' then
      v_desc_pct := least(v_desc_pct,
        coalesce((v_fid->>'teto_percentual')::numeric, 8), 8);
    end if;
  end if;
  v_desc := round(v_base * v_desc_pct / 100)::bigint;
  v_final := round((v_base - v_desc) * (1 + v_din/100))::bigint;
  return jsonb_build_object('preco_final_centavos', v_final,
    'preco_base_centavos', v_base,
    'dinamica_percentual', round(v_din,3), 'chuva_manual_ativa', v_chuva_ativa,
    'fidelidade_desconto_centavos', v_desc,
    'fidelidade_percentual', v_desc_pct,
    'regra_tarifaria_versao', v_versao, 'dinamica_versao', v_din_versao,
    'ida_volta', coalesce(p_ida_volta,false),
    'faixa_dinamica', v_faixa, 'profissionais_online_regiao', v_online,
    'pedidos_pendentes_regiao', v_pendentes, 'razao_demanda', round(v_razao,3));
end $$;

-- concluidos da empresa (fidelidade): solicitacoes concluidas da empresa
create or replace function public.empresa_concluidos_v11(p_empresa_id uuid)
returns integer language sql stable security definer
set search_path = public, pg_temp as $$
  select count(*)::integer from public.solicitacao
   where empresa_id = p_empresa_id and situacao = 'concluida'
$$;

create or replace function public.prever_preco_v10(p_tipo text, p_veiculo text,
  p_modalidade text, p_distancia_m integer, p_ida_volta boolean default false,
  p_retirada_lat double precision default null,
  p_retirada_lng double precision default null)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_perfil uuid := public.perfil_passageiro_atual_id();
  v_empresa uuid := public.empresa_atual_id();
  v_concluidos integer := 0; v_preco jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if v_perfil is null and v_empresa is null and not public.eh_admin() then
    raise exception 'perfil_passageiro_necessario'; end if;
  if p_tipo = 'entrega_empresarial' and v_empresa is not null then
    v_concluidos := public.empresa_concluidos_v11(v_empresa);
  elsif v_perfil is not null then
    select pedidos_concluidos into v_concluidos
      from public.perfil_passageiro where id = v_perfil;
  end if;
  v_preco := public.calcular_preco_v10_em(p_tipo,p_veiculo,p_modalidade,
    p_distancia_m,v_concluidos,now(),coalesce(p_ida_volta,false),null,false,
    p_retirada_lat,p_retirada_lng,null,null);
  return jsonb_build_object(
    'preco_final_centavos',(v_preco->>'preco_final_centavos')::bigint,
    'fidelidade_desconto_centavos',(v_preco->>'fidelidade_desconto_centavos')::bigint,
    'regra_tarifaria_versao',(v_preco->>'regra_tarifaria_versao')::integer,
    'dinamica_versao',(v_preco->>'dinamica_versao')::integer,
    'ida_volta',coalesce(p_ida_volta,false));
end $$;

create or replace function public.prever_preco_v11(p_tipo text, p_veiculo text,
  p_modalidade text, p_distancia_m integer, p_ida_volta boolean default false,
  p_retirada_lat double precision default null,
  p_retirada_lng double precision default null)
returns jsonb language sql stable security definer
set search_path = public, pg_temp as $$
  select public.prever_preco_v10(p_tipo,p_veiculo,p_modalidade,p_distancia_m,
    p_ida_volta,p_retirada_lat,p_retirada_lng)
$$;

-- config dinamica admin: validacao generica das faixas v11 (0..25)
create or replace function public.atualizar_config_dinamica(p_config jsonb)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid; v_atual public.configuracao_sistema%rowtype;
  v_valor jsonb; v_dem jsonb; v_nova integer; v_id uuid; k text; v_num numeric;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if p_config is null or jsonb_typeof(p_config) <> 'object' then
    raise exception 'config_invalida'; end if;
  v_admin := public.admin_atual_id_v11();
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:dinamica'));
  select * into v_atual from public.configuracao_sistema
    where chave='dinamica' and vigente_desde <= now() order by versao desc limit 1;
  if v_atual.id is null then raise exception 'config_dinamica_ausente'; end if;
  v_valor := v_atual.valor;
  foreach k in array array['pico_percentual','chuva_manual_percentual','teto_percentual'] loop
    if p_config ? k then
      v_num := (p_config->>k)::numeric;
      if v_num is null or v_num < 0 or v_num > 25 then
        raise exception 'percentual_fora_limite_%', k; end if;
      v_valor := jsonb_set(v_valor, array['vigente',k], to_jsonb(v_num));
    end if;
  end loop;
  if p_config ? 'chuva_manual_ativa' then
    v_valor := jsonb_set(v_valor,'{vigente,chuva_manual_ativa}',
      to_jsonb(coalesce((p_config->>'chuva_manual_ativa')::boolean,false)));
  end if;
  v_dem := coalesce(v_valor->'vigente'->'demanda','{}'::jsonb);
  if p_config ? 'demanda' then
    if jsonb_typeof(p_config->'demanda') <> 'object' then raise exception 'demanda_invalida'; end if;
    v_dem := v_dem || (p_config->'demanda');
    if coalesce((v_dem->>'raio_m')::integer,5000) not between 500 and 50000
       or coalesce((v_dem->>'presenca_fresca_s')::integer,180) not between 30 and 3600
       or coalesce((v_dem->>'janela_pendentes_min')::integer,15) not between 1 and 120
       or coalesce((v_dem->>'limiar_falta_razao')::numeric,0.5) not between 0 and 10
       or coalesce((v_dem->>'razao_falta_maxima')::numeric,2) not between 0.1 and 20
       or coalesce((v_dem->>'madrugada_minimo_percentual')::numeric,15) not between 0 and 25
       or coalesce((v_dem->>'madrugada_maximo_percentual')::numeric,25) not between 0 and 25
       or coalesce((v_dem->>'madrugada_minimo_percentual')::numeric,15)
          > coalesce((v_dem->>'madrugada_maximo_percentual')::numeric,25)
       or coalesce((v_dem->>'demanda_05_06_percentual')::numeric,0) not between 0 and 25
       or coalesce((v_dem->>'demanda_09_1130_max_percentual')::numeric,10) not between 0 and 25
       or coalesce((v_dem->>'demanda_1130_1330_max_percentual')::numeric,15) not between 0 and 25
       or coalesce((v_dem->>'demanda_1330_1530_max_percentual')::numeric,10) not between 0 and 25
       or coalesce((v_dem->>'demanda_20_22_max_percentual')::numeric,15) not between 0 and 25 then
      raise exception 'demanda_fora_limites'; end if;
    foreach k in array array['pico_manha_inicio','pico_manha_fim','pico_tarde_inicio',
      'pico_tarde_fim','madrugada_inicio','madrugada_fim'] loop
      if v_dem ? k and (v_dem->>k) !~ '^[0-9]{2}:[0-9]{2}$' then
        raise exception 'horario_invalido_%', k; end if;
    end loop;
    v_valor := jsonb_set(v_valor,'{vigente,demanda}',v_dem);
  end if;
  if v_valor = v_atual.valor then
    return jsonb_build_object('dinamica_versao',v_atual.versao,'repetida',true);
  end if;
  select coalesce(max(versao),0)+1 into v_nova from public.configuracao_sistema where chave='dinamica';
  insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
  values ('dinamica',v_nova,v_valor,now(),v_admin,'Configuracao da dinamica pelo administrador (126 v11)')
  returning id into v_id;
  insert into public.auditoria (ator_tipo,ator_id,acao,entidade,entidade_id,resumo_antes,resumo_depois,origem)
  values ('admin',v_admin,'atualizar_config_dinamica','configuracao_sistema',v_id,
    jsonb_build_object('dinamica_versao',v_atual.versao,'valor',v_atual.valor->'vigente'),
    jsonb_build_object('dinamica_versao',v_nova,'valor',v_valor->'vigente'),'funcao_servidor');
  return jsonb_build_object('dinamica_versao',v_nova,'repetida',false);
end $$;

-- admin: despacho / fidelidade empresarial / espera-cancelamento
create or replace function public.estado_despacho()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  return coalesce(public.config_atual_v11('despacho'),'{}'::jsonb);
end $$;

create or replace function public.atualizar_config_despacho(p_config jsonb)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid := public.admin_atual_id_v11();
  v_atual public.configuracao_sistema%rowtype; v_valor jsonb; v_nova integer; v_id uuid;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if p_config is null or jsonb_typeof(p_config) <> 'object' then
    raise exception 'config_invalida'; end if;
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:despacho'));
  select * into v_atual from public.configuracao_sistema
    where chave='despacho' and vigente_desde <= now() order by versao desc limit 1;
  v_valor := coalesce(v_atual.valor,'{}'::jsonb) || p_config;
  if coalesce((v_valor->>'raio_m')::integer,5000) not between 500 and 50000
     or coalesce((v_valor->>'validade_oferta_s')::integer,60) not between 10 and 3600
     or coalesce((v_valor->>'presenca_fresca_s')::integer,180) not between 30 and 3600
     or coalesce((v_valor->>'negociacao_validade_s')::integer,120) not between 10 and 3600
     or coalesce((v_valor->>'negociacao_contraproposta_max_percentual_referencia')::numeric,110)
        not between 100 and 200 then
    raise exception 'despacho_fora_limites'; end if;
  if v_valor = v_atual.valor then
    return jsonb_build_object('versao',v_atual.versao,'repetida',true,'config',v_valor);
  end if;
  select coalesce(max(versao),0)+1 into v_nova from public.configuracao_sistema where chave='despacho';
  insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
  values ('despacho',v_nova,v_valor,now(),v_admin,'126 v11: config despacho pelo administrador')
  returning id into v_id;
  insert into public.auditoria (ator_tipo,ator_id,acao,entidade,entidade_id,resumo_antes,resumo_depois,origem)
  values ('admin',v_admin,'atualizar_config_despacho','configuracao_sistema',v_id,
    v_atual.valor, v_valor, 'funcao_servidor');
  return jsonb_build_object('versao',v_nova,'repetida',false,'config',v_valor);
end $$;

create or replace function public.estado_fidelidade_empresarial()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v jsonb := public.config_atual_v11('fidelidade');
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  return jsonb_build_object('empresarial', v->'empresarial',
    'meus_concluidos_empresa',
      case when public.empresa_atual_id() is null then null
           else public.empresa_concluidos_v11(public.empresa_atual_id()) end);
end $$;

create or replace function public.atualizar_config_fidelidade_empresarial(p_config jsonb)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid := public.admin_atual_id_v11();
  v_atual public.configuracao_sistema%rowtype; v_valor jsonb; v_emp jsonb;
  v_nova integer; v_id uuid; i integer; v_ant integer := -1;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if p_config is null or jsonb_typeof(p_config->'faixas_pedidos') <> 'array'
     or jsonb_typeof(p_config->'percentuais') <> 'array'
     or jsonb_array_length(p_config->'faixas_pedidos')
        <> jsonb_array_length(p_config->'percentuais')
     or jsonb_array_length(p_config->'faixas_pedidos') not between 1 and 6 then
    raise exception 'fidelidade_invalida'; end if;
  for i in 0 .. jsonb_array_length(p_config->'faixas_pedidos') - 1 loop
    if (p_config->'faixas_pedidos'->>i)::integer <= v_ant
       or (p_config->'percentuais'->>i)::numeric not between 0 and 8 then
      raise exception 'fidelidade_fora_limites_teto_8'; end if;
    v_ant := (p_config->'faixas_pedidos'->>i)::integer;
  end loop;
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:fidelidade'));
  select * into v_atual from public.configuracao_sistema
    where chave='fidelidade' and vigente_desde <= now() order by versao desc limit 1;
  v_emp := coalesce(v_atual.valor->'empresarial','{}'::jsonb) || jsonb_build_object(
    'faixas_pedidos', p_config->'faixas_pedidos',
    'percentuais', p_config->'percentuais',
    'teto_percentual', 8, 'desconto_ativo', true);
  v_valor := jsonb_set(v_atual.valor, '{empresarial}', v_emp);
  select coalesce(max(versao),0)+1 into v_nova from public.configuracao_sistema where chave='fidelidade';
  insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
  values ('fidelidade',v_nova,v_valor,now(),v_admin,'126 v11: fidelidade empresarial pelo administrador')
  returning id into v_id;
  insert into public.auditoria (ator_tipo,ator_id,acao,entidade,entidade_id,resumo_antes,resumo_depois,origem)
  values ('admin',v_admin,'atualizar_config_fidelidade_empresarial','configuracao_sistema',v_id,
    v_atual.valor->'empresarial', v_emp, 'funcao_servidor');
  return jsonb_build_object('versao',v_nova,'empresarial',v_emp);
end $$;

create or replace function public.atualizar_config_espera_cancelamento(p_config jsonb)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid := public.admin_atual_id_v11();
  v_atual public.configuracao_sistema%rowtype; v_valor jsonb; v_nova integer; v_id uuid;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if p_config is null or jsonb_typeof(p_config) <> 'object' then
    raise exception 'config_invalida'; end if;
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:espera'));
  select * into v_atual from public.configuracao_sistema
    where chave='espera' and vigente_desde <= now() order by versao desc limit 1;
  v_valor := coalesce(v_atual.valor,'{}'::jsonb) || p_config;
  if coalesce((v_valor->>'centavos_por_minuto')::integer,50) not between 0 and 10000
     or coalesce((v_valor->'minutos_gratis'->>'passageiro')::integer,2) not between 0 and 120
     or coalesce((v_valor->'minutos_gratis'->>'entrega')::integer,2) not between 0 and 120
     or coalesce((v_valor->'minutos_gratis'->>'presencial_banco_cartorio')::integer,5)
        not between 0 and 120
     or coalesce((v_valor->>'taxa_cancelamento_apos_deslocamento_centavos')::bigint,500)
        not between 0 and 100000 then
    raise exception 'espera_fora_limites'; end if;
  select coalesce(max(versao),0)+1 into v_nova from public.configuracao_sistema where chave='espera';
  insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
  values ('espera',v_nova,v_valor,now(),v_admin,'126 v11: espera/cancelamento pelo administrador')
  returning id into v_id;
  insert into public.auditoria (ator_tipo,ator_id,acao,entidade,entidade_id,resumo_antes,resumo_depois,origem)
  values ('admin',v_admin,'atualizar_config_espera_cancelamento','configuracao_sistema',v_id,
    v_atual.valor, v_valor, 'funcao_servidor');
  return jsonb_build_object('versao',v_nova,'config',v_valor);
end $$;

-- regras publicas v11 para a tela (sem segredo)
create or replace function public.estado_regras_v11()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  return jsonb_build_object(
    'espera', public.config_atual_v11('espera'),
    'indicacao', (public.config_atual_v11('indicacao')
      - 'link_download'),
    'repasse', public.config_atual_v11('repasse'),
    'negociacao', jsonb_build_object(
      'economica_opcional', true,
      'validade_s', (public.config_atual_v11('despacho')->>'negociacao_validade_s')::integer));
end $$;

-- preferencia de servico do profissional + estado v11
create or replace function public.definir_preferencia_servico(p_preferencia text)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
begin
  if auth.uid() is null or v_prof is null then
    raise exception 'perfil_profissional_necessario'; end if;
  if p_preferencia not in ('entregas','passageiros','ambos') then
    raise exception 'preferencia_invalida'; end if;
  update public.perfil_profissional set preferencia_servico = p_preferencia
   where id = v_prof;
  return jsonb_build_object('perfil_profissional_id', v_prof,
    'preferencia_servico', p_preferencia);
end $$;

create or replace function public.meu_estado_v11()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v jsonb := public.meu_estado_v10();
  v_prof uuid := public.perfil_profissional_atual_id();
begin
  return v || jsonb_build_object(
    'preferencia_servico',
      (select preferencia_servico from public.perfil_profissional where id = v_prof),
    'repasse_semanal_dia', 'segunda-feira');
end $$;

-- ================= despacho automatico =================
create or replace function public.profissional_elegivel_v11(
  p_profissional_id uuid, p_solicitacao_id uuid, p_exigir_presenca boolean default true)
returns boolean language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_cfg jsonb := public.config_atual_v11('despacho');
  v_raio integer := coalesce((v_cfg->>'raio_m')::integer, 5000);
  v_fresca integer := coalesce((v_cfg->>'presenca_fresca_s')::integer, 180);
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  if not found then return false; end if;
  return exists (
    select 1
    from public.perfil_profissional pp
    join public.presenca_profissional pr on pr.profissional_id = pp.id
    where pp.id = p_profissional_id
      and pp.situacao_aprovacao = 'aprovado'
      and pp.online and pr.online and not pr.em_servico
      and (pp.preferencia_servico = 'ambos'
           or (v_sol.tipo = 'corrida' and pp.preferencia_servico = 'passageiros')
           or (v_sol.tipo <> 'corrida' and pp.preferencia_servico = 'entregas'))
      and exists (select 1 from public.veiculo v
                   where v.profissional_id = pp.id and v.ativo
                     and v.tipo = v_sol.veiculo)
      and (not p_exigir_presenca or (
            pr.posicao is not null
            and pr.atualizado_em >= now() - make_interval(secs => v_fresca)
            and st_dwithin(pr.posicao, v_sol.origem_posicao, v_raio))));
end $$;

create or replace function public.despachar_automatico_v11(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_cfg jsonb := public.config_atual_v11('despacho');
  v_validade integer := coalesce((v_cfg->>'validade_oferta_s')::integer, 60);
  v_raio integer := coalesce((v_cfg->>'raio_m')::integer, 5000);
  v_fresca integer := coalesce((v_cfg->>'presenca_fresca_s')::integer, 180);
  v_criadas integer := 0; v_prof record; v_oferta uuid; v_expira timestamptz;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  -- expira ofertas vencidas e negociacao vencida sem acordo
  update public.oferta_despacho set resposta = 'expirada', respondida_em = now()
   where solicitacao_id = p_solicitacao_id and resposta = 'pendente'
     and expira_em <= now();
  update public.negociacao_oferta set situacao = 'expirada', respondida_em = now()
   where solicitacao_id = p_solicitacao_id and situacao = 'pendente'
     and expira_em <= now();
  if v_sol.situacao not in ('criada','ofertada') then
    return jsonb_build_object('solicitacao_id', p_solicitacao_id,
      'situacao', v_sol.situacao, 'ofertas_criadas', 0);
  end if;
  if v_sol.negociacao_ativa and v_sol.negociacao_situacao in
       ('aguardando_profissional','contraproposta_pendente')
     and v_sol.negociacao_expira_em is not null
     and v_sol.negociacao_expira_em <= now()
     and not exists (select 1 from public.negociacao_oferta
                      where solicitacao_id = p_solicitacao_id
                        and situacao = 'pendente' and autor_tipo = 'profissional') then
    update public.oferta_despacho set resposta = 'expirada', respondida_em = now()
     where solicitacao_id = p_solicitacao_id and resposta = 'pendente';
    update public.solicitacao set situacao = 'expirada_sem_aceite',
      negociacao_situacao = 'expirada', atualizado_em = now()
     where id = p_solicitacao_id;
    insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, detalhe)
    values (p_solicitacao_id, 'negociacao_expirada', 'sistema',
      jsonb_build_object('versao_rpc','v11'));
    return jsonb_build_object('solicitacao_id', p_solicitacao_id,
      'situacao', 'expirada_sem_aceite', 'ofertas_criadas', 0,
      'negociacao_situacao', 'expirada');
  end if;
  v_expira := now() + make_interval(secs => v_validade);
  for v_prof in
    select pp.id as profissional_id, pp.pessoa_id,
           round(st_distance(pr.posicao, v_sol.origem_posicao))::integer as distancia_m
    from public.perfil_profissional pp
    join public.presenca_profissional pr on pr.profissional_id = pp.id
    where pp.situacao_aprovacao = 'aprovado' and pp.online and pr.online
      and not pr.em_servico
      and (pp.preferencia_servico = 'ambos'
           or (v_sol.tipo = 'corrida' and pp.preferencia_servico = 'passageiros')
           or (v_sol.tipo <> 'corrida' and pp.preferencia_servico = 'entregas'))
      and exists (select 1 from public.veiculo v
                   where v.profissional_id = pp.id and v.ativo
                     and v.tipo = v_sol.veiculo)
      and pr.posicao is not null
      and pr.atualizado_em >= now() - make_interval(secs => v_fresca)
      and st_dwithin(pr.posicao, v_sol.origem_posicao, v_raio)
      -- nao reoferta a quem ja recusou esta solicitacao (sem punicao)
      and not exists (select 1 from public.oferta_despacho o
                       where o.solicitacao_id = p_solicitacao_id
                         and o.profissional_id = pp.id
                         and o.resposta in ('pendente','recusada','aceita'))
    order by distancia_m
  loop
    insert into public.oferta_despacho
      (solicitacao_id, profissional_id, distancia_retirada_m, expira_em)
    values (p_solicitacao_id, v_prof.profissional_id, v_prof.distancia_m, v_expira)
    returning id into v_oferta;
    v_criadas := v_criadas + 1;
    perform public.enfileirar_push_v11(v_prof.pessoa_id, 'nova_oferta',
      jsonb_build_object('solicitacao_id', p_solicitacao_id, 'oferta_id', v_oferta,
        'tipo', v_sol.tipo, 'preco_final_centavos', v_sol.preco_final_centavos,
        'negociacao_ativa', v_sol.negociacao_ativa, 'expira_em', v_expira));
  end loop;
  if v_criadas > 0 or exists (select 1 from public.oferta_despacho
      where solicitacao_id = p_solicitacao_id and resposta = 'pendente') then
    update public.solicitacao set situacao = 'ofertada',
      oferta_expira_em = greatest(coalesce(oferta_expira_em, v_expira), v_expira),
      atualizado_em = now()
     where id = p_solicitacao_id;
    insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, detalhe)
    values (p_solicitacao_id, 'despacho_automatico', 'sistema',
      jsonb_build_object('ofertas_criadas', v_criadas, 'raio_m', v_raio,
        'validade_s', v_validade, 'versao_rpc', 'v11'));
  end if;
  return jsonb_build_object('solicitacao_id', p_solicitacao_id,
    'situacao', (select situacao from public.solicitacao where id = p_solicitacao_id),
    'ofertas_criadas', v_criadas,
    'ofertas_pendentes', (select count(*)::integer from public.oferta_despacho
      where solicitacao_id = p_solicitacao_id and resposta = 'pendente'
        and expira_em > now()),
    'raio_m', v_raio, 'validade_oferta_s', v_validade);
end $$;

create or replace function public.despachar_pendentes_profissional_v11(p_profissional_id uuid)
returns integer language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol record; v_total integer := 0; v_r jsonb;
begin
  for v_sol in select id from public.solicitacao
    where situacao in ('criada','ofertada')
      and criada_em >= now() - interval '2 hours'
    order by criada_em limit 20
  loop
    v_r := public.despachar_automatico_v11(v_sol.id);
    v_total := v_total + coalesce((v_r->>'ofertas_criadas')::integer, 0);
  end loop;
  return v_total;
end $$;

-- app/cliente/admin pode pedir re-despacho (ex.: polling "procurando")
create or replace function public.despachar_automatico_solicitacao(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if not (public.eh_admin() or v_sol.solicitado_por = public.pessoa_atual_id()) then
    raise exception 'sem_permissao'; end if;
  return public.despachar_automatico_v11(p_solicitacao_id);
end $$;

-- aceite atomico compartilhado (oferta normal, oferta do cliente na
-- negociacao ou contraproposta aceita): trava a solicitacao, um vencedor,
-- some para os demais.
create or replace function public.aceitar_profissional_v11(
  p_solicitacao_id uuid, p_profissional_id uuid, p_preco_acordado bigint default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_veiculo uuid;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if v_sol.situacao not in ('criada','ofertada') or v_sol.profissional_id is not null then
    raise exception 'solicitacao_indisponivel'; end if;
  if not public.profissional_elegivel_v11(p_profissional_id, p_solicitacao_id, false) then
    raise exception 'profissional_nao_elegivel'; end if;
  select id into v_veiculo from public.veiculo
   where profissional_id = p_profissional_id and ativo and tipo = v_sol.veiculo limit 1;
  update public.oferta_despacho set resposta = 'aceita', respondida_em = now()
   where solicitacao_id = p_solicitacao_id and profissional_id = p_profissional_id
     and resposta = 'pendente';
  if not found then
    insert into public.oferta_despacho
      (solicitacao_id, profissional_id, distancia_retirada_m, expira_em, resposta, respondida_em)
    values (p_solicitacao_id, p_profissional_id, 0, now() + interval '1 minute',
      'aceita', now());
  end if;
  update public.oferta_despacho set resposta = 'substituida', respondida_em = now()
   where solicitacao_id = p_solicitacao_id and resposta = 'pendente';
  update public.negociacao_oferta set situacao = 'substituida', respondida_em = now()
   where solicitacao_id = p_solicitacao_id and situacao = 'pendente'
     and not (autor_tipo = 'profissional' and profissional_id = p_profissional_id
              and p_preco_acordado is not null
              and valor_centavos = p_preco_acordado);
  update public.solicitacao set situacao = 'aceita',
    profissional_id = p_profissional_id, veiculo_id = v_veiculo, aceita_em = now(),
    preco_final_centavos = coalesce(p_preco_acordado, preco_final_centavos)
      - desconto_indicacao_centavos * 0, -- desconto ja aplicado na criacao
    preco_acordado_centavos = coalesce(p_preco_acordado, preco_acordado_centavos),
    valor_profissional_centavos = coalesce(p_preco_acordado,
      valor_profissional_centavos, preco_final_centavos),
    negociacao_situacao = case when negociacao_ativa then 'acordada'
                               else negociacao_situacao end,
    atualizado_em = now()
   where id = p_solicitacao_id;
  -- na negociacao acordada o cliente paga o acordado (sem desconto indicacao
  -- empilhado: desconto aplicado na criacao e devolvido ao saldo disponivel)
  if p_preco_acordado is not null and v_sol.desconto_indicacao_centavos > 0 then
    update public.solicitacao set desconto_indicacao_centavos = 0,
      preco_final_centavos = p_preco_acordado where id = p_solicitacao_id;
    update public.indicacao set desconto_disponivel_centavos =
        desconto_disponivel_centavos + v_sol.desconto_indicacao_centavos,
      desconto_usado_em = null, desconto_solicitacao_id = null,
      situacao = 'beneficio_liberado'
     where desconto_solicitacao_id = p_solicitacao_id;
  end if;
  insert into public.presenca_profissional
    (profissional_id, online, em_servico, solicitacao_atual_id)
  values (p_profissional_id, true, true, p_solicitacao_id)
  on conflict (profissional_id) do update set em_servico = true,
    solicitacao_atual_id = excluded.solicitacao_atual_id, atualizado_em = now();
  insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (p_solicitacao_id, 'aceita', 'sistema', null,
    jsonb_build_object('profissional_id', p_profissional_id,
      'preco_acordado_centavos', p_preco_acordado, 'versao_rpc', 'v11'));
  perform public.enfileirar_push_v11(v_sol.solicitado_por, 'profissional_aceitou',
    jsonb_build_object('solicitacao_id', p_solicitacao_id));
  return jsonb_build_object('solicitacao_id', p_solicitacao_id,
    'situacao', 'aceita', 'profissional_id', p_profissional_id,
    'preco_final_centavos', (select preco_final_centavos from public.solicitacao
                              where id = p_solicitacao_id));
end $$;

-- responder oferta (assinatura v10): aceitar/recusar sem punicao, atomico
create or replace function public.responder_oferta(p_oferta_id uuid, p_aceitar boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_of public.oferta_despacho%rowtype; v_sol public.solicitacao%rowtype; v_r jsonb;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  select * into v_of from public.oferta_despacho where id = p_oferta_id;
  if not found or v_of.profissional_id <> v_prof then
    raise exception 'oferta_nao_encontrada'; end if;
  select * into v_sol from public.solicitacao where id = v_of.solicitacao_id for update;
  select * into v_of from public.oferta_despacho where id = p_oferta_id for update;
  if v_of.resposta <> 'pendente' then
    -- repeticao idempotente do proprio aceite
    if p_aceitar and v_of.resposta = 'aceita'
       and v_sol.profissional_id = v_prof then
      return jsonb_build_object('resposta','aceita',
        'solicitacao_id', v_of.solicitacao_id, 'repetida', true);
    end if;
    if not p_aceitar and v_of.resposta = 'recusada' then
      return jsonb_build_object('resposta','recusada','repetida',true);
    end if;
    raise exception 'oferta_nao_pendente';
  end if;
  if v_of.expira_em <= now() then
    update public.oferta_despacho set resposta='expirada', respondida_em=now()
     where id = p_oferta_id;
    raise exception 'oferta_expirada';
  end if;
  if not p_aceitar then
    update public.oferta_despacho set resposta='recusada', respondida_em=now()
     where id = p_oferta_id;
    update public.negociacao_oferta set situacao='recusada', respondida_em=now()
     where solicitacao_id = v_of.solicitacao_id and profissional_id = v_prof
       and situacao = 'pendente';
    insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id)
    values (v_of.solicitacao_id, 'oferta_recusada_sem_punicao', 'pessoa',
      public.pessoa_atual_id());
    return jsonb_build_object('resposta','recusada','punicao',false);
  end if;
  if v_sol.negociacao_ativa and v_sol.negociacao_situacao in
       ('aguardando_profissional','contraproposta_pendente') then
    if v_sol.negociacao_expira_em is not null and v_sol.negociacao_expira_em <= now() then
      raise exception 'negociacao_expirada'; end if;
    -- aceitar a oferta do cliente: acordado = oferta do cliente
    update public.negociacao_oferta set situacao='aceita', respondida_em=now()
     where solicitacao_id = v_of.solicitacao_id and autor_tipo='cliente'
       and situacao='pendente';
    v_r := public.aceitar_profissional_v11(v_of.solicitacao_id, v_prof,
      v_sol.oferta_cliente_centavos);
  else
    v_r := public.aceitar_profissional_v11(v_of.solicitacao_id, v_prof, null);
  end if;
  return jsonb_build_object('resposta','aceita',
    'solicitacao_id', v_of.solicitacao_id,
    'preco_final_centavos', (v_r->>'preco_final_centavos')::bigint);
end $$;

-- ================= negociacao Economica =================
create or replace function public.valores_rapidos_negociacao_v11(
  p_oferta_cliente bigint, p_referencia bigint)
returns jsonb language sql immutable security definer
set search_path = public, pg_temp as $$
  select coalesce(jsonb_agg(v order by v), '[]'::jsonb) from (
    select distinct v from unnest(array[
      p_oferta_cliente + 100, p_oferta_cliente + 200,
      coalesce(p_referencia, p_oferta_cliente) + 100]) as v
    where v > p_oferta_cliente) s
$$;

create or replace function public.contrapropor_negociacao(
  p_oferta_id uuid, p_valor_centavos bigint, p_chave_idempotencia text)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_of public.oferta_despacho%rowtype; v_sol public.solicitacao%rowtype;
  v_exist public.negociacao_oferta%rowtype; v_id uuid;
  v_cfg jsonb := public.config_atual_v11('despacho');
  v_validade integer := coalesce((v_cfg->>'negociacao_validade_s')::integer,120);
  v_max_pct numeric := coalesce(
    (v_cfg->>'negociacao_contraproposta_max_percentual_referencia')::numeric,110);
  v_expira timestamptz;
begin
  if auth.uid() is null or v_prof is null then
    raise exception 'perfil_profissional_necessario'; end if;
  if length(trim(coalesce(p_chave_idempotencia,''))) = 0 then
    raise exception 'chave_idempotencia_obrigatoria'; end if;
  select * into v_exist from public.negociacao_oferta
   where autor_tipo='profissional' and profissional_id=v_prof
     and chave_idempotencia=p_chave_idempotencia;
  if found then
    return jsonb_build_object('negociacao_id', v_exist.id,
      'solicitacao_id', v_exist.solicitacao_id,
      'valor_centavos', v_exist.valor_centavos,
      'situacao', v_exist.situacao, 'expira_em', v_exist.expira_em,
      'repetida', true);
  end if;
  select * into v_of from public.oferta_despacho where id = p_oferta_id;
  if not found or v_of.profissional_id <> v_prof then
    raise exception 'oferta_nao_encontrada'; end if;
  select * into v_sol from public.solicitacao where id = v_of.solicitacao_id for update;
  select * into v_of from public.oferta_despacho where id = p_oferta_id for update;
  if not v_sol.negociacao_ativa
     or v_sol.negociacao_situacao not in
        ('aguardando_profissional','contraproposta_pendente')
     or v_sol.situacao not in ('criada','ofertada') then
    raise exception 'negociacao_nao_ativa'; end if;
  if v_of.resposta <> 'pendente' or v_of.expira_em <= now() then
    raise exception 'oferta_nao_pendente'; end if;
  if v_sol.negociacao_expira_em is not null and v_sol.negociacao_expira_em <= now() then
    raise exception 'negociacao_expirada'; end if;
  if p_valor_centavos is null or p_valor_centavos <= v_sol.oferta_cliente_centavos then
    raise exception 'contraproposta_deve_superar_oferta_cliente'; end if;
  if p_valor_centavos > round(coalesce(v_sol.preco_referencia_centavos,
        v_sol.oferta_cliente_centavos) * v_max_pct / 100) then
    raise exception 'contraproposta_acima_teto'; end if;
  -- uma contraproposta pendente por profissional: substitui a anterior
  update public.negociacao_oferta set situacao='substituida', respondida_em=now()
   where solicitacao_id=v_sol.id and profissional_id=v_prof
     and autor_tipo='profissional' and situacao='pendente';
  v_expira := least(now() + make_interval(secs => v_validade),
    coalesce(v_sol.negociacao_expira_em, now() + make_interval(secs => v_validade)));
  if v_expira <= now() then raise exception 'negociacao_expirada'; end if;
  insert into public.negociacao_oferta (solicitacao_id, profissional_id,
    autor_tipo, valor_centavos, chave_idempotencia, expira_em)
  values (v_sol.id, v_prof, 'profissional', p_valor_centavos,
    p_chave_idempotencia, v_expira)
  returning id into v_id;
  update public.solicitacao set negociacao_situacao='contraproposta_pendente',
    atualizado_em=now() where id=v_sol.id;
  insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (v_sol.id, 'contraproposta', 'pessoa', public.pessoa_atual_id(),
    jsonb_build_object('negociacao_id', v_id, 'valor_centavos', p_valor_centavos));
  perform public.enfileirar_push_v11(v_sol.solicitado_por, 'contraproposta',
    jsonb_build_object('solicitacao_id', v_sol.id, 'negociacao_id', v_id,
      'valor_centavos', p_valor_centavos, 'expira_em', v_expira));
  return jsonb_build_object('negociacao_id', v_id, 'solicitacao_id', v_sol.id,
    'valor_centavos', p_valor_centavos, 'situacao', 'pendente',
    'expira_em', v_expira, 'repetida', false);
end $$;

create or replace function public.listar_contrapropostas(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  perform public.despachar_automatico_v11(p_solicitacao_id);
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if not (public.eh_admin() or v_sol.solicitado_por = public.pessoa_atual_id()) then
    raise exception 'sem_permissao'; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'negociacao_id', n.id, 'valor_centavos', n.valor_centavos,
      'situacao', n.situacao, 'expira_em', n.expira_em,
      'profissional_nome', (select p.nome from public.perfil_profissional pr
        join public.pessoa p on p.id = pr.pessoa_id where pr.id = n.profissional_id),
      'profissional_placa', (select v.placa from public.veiculo v
        where v.profissional_id = n.profissional_id and v.ativo limit 1))
      order by n.valor_centavos, n.criado_em), '[]'::jsonb) into v
  from public.negociacao_oferta n
  where n.solicitacao_id = p_solicitacao_id and n.autor_tipo = 'profissional'
    and n.situacao = 'pendente' and n.expira_em > now();
  return jsonb_build_object('solicitacao_id', p_solicitacao_id,
    'situacao', v_sol.situacao, 'negociacao_situacao', v_sol.negociacao_situacao,
    'oferta_cliente_centavos', v_sol.oferta_cliente_centavos,
    'preco_referencia_centavos', v_sol.preco_referencia_centavos,
    'negociacao_expira_em', v_sol.negociacao_expira_em,
    'contrapropostas', v);
end $$;

create or replace function public.aceitar_contraproposta(
  p_negociacao_id uuid, p_chave_idempotencia text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_neg public.negociacao_oferta%rowtype; v_sol public.solicitacao%rowtype;
  v_r jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  select * into v_neg from public.negociacao_oferta where id = p_negociacao_id;
  if not found or v_neg.autor_tipo <> 'profissional' then
    raise exception 'contraproposta_nao_encontrada'; end if;
  select * into v_sol from public.solicitacao
   where id = v_neg.solicitacao_id for update;
  if v_sol.solicitado_por <> public.pessoa_atual_id() and not public.eh_admin() then
    raise exception 'sem_permissao'; end if;
  select * into v_neg from public.negociacao_oferta where id = p_negociacao_id for update;
  if v_neg.situacao = 'aceita' and v_sol.profissional_id = v_neg.profissional_id then
    return jsonb_build_object('negociacao_id', v_neg.id,
      'solicitacao_id', v_sol.id, 'situacao', v_sol.situacao,
      'preco_final_centavos', v_sol.preco_final_centavos, 'repetida', true);
  end if;
  if v_neg.situacao <> 'pendente' then raise exception 'contraproposta_nao_pendente'; end if;
  if v_neg.expira_em <= now() then
    update public.negociacao_oferta set situacao='expirada', respondida_em=now()
     where id = p_negociacao_id;
    raise exception 'contraproposta_expirada';
  end if;
  update public.negociacao_oferta set situacao='aceita', respondida_em=now()
   where id = p_negociacao_id;
  v_r := public.aceitar_profissional_v11(v_sol.id, v_neg.profissional_id,
    v_neg.valor_centavos);
  return jsonb_build_object('negociacao_id', v_neg.id,
    'solicitacao_id', v_sol.id, 'situacao', 'aceita',
    'preco_final_centavos', (v_r->>'preco_final_centavos')::bigint,
    'repetida', false);
end $$;

create or replace function public.recusar_contraproposta(p_negociacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_neg public.negociacao_oferta%rowtype; v_sol public.solicitacao%rowtype;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  select * into v_neg from public.negociacao_oferta where id = p_negociacao_id;
  if not found or v_neg.autor_tipo <> 'profissional' then
    raise exception 'contraproposta_nao_encontrada'; end if;
  select * into v_sol from public.solicitacao
   where id = v_neg.solicitacao_id for update;
  if v_sol.solicitado_por <> public.pessoa_atual_id() and not public.eh_admin() then
    raise exception 'sem_permissao'; end if;
  select * into v_neg from public.negociacao_oferta where id = p_negociacao_id for update;
  if v_neg.situacao = 'recusada' then
    return jsonb_build_object('negociacao_id', v_neg.id,
      'situacao', 'recusada', 'repetida', true, 'punicao', false);
  end if;
  if v_neg.situacao <> 'pendente' then raise exception 'contraproposta_nao_pendente'; end if;
  update public.negociacao_oferta set situacao='recusada', respondida_em=now()
   where id = p_negociacao_id;
  if not exists (select 1 from public.negociacao_oferta
      where solicitacao_id = v_sol.id and autor_tipo='profissional'
        and situacao='pendente' and expira_em > now()) then
    update public.solicitacao set negociacao_situacao='aguardando_profissional',
      atualizado_em=now() where id=v_sol.id
      and negociacao_situacao='contraproposta_pendente';
  end if;
  insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (v_sol.id, 'contraproposta_recusada_sem_punicao', 'pessoa',
    public.pessoa_atual_id(), jsonb_build_object('negociacao_id', p_negociacao_id));
  return jsonb_build_object('negociacao_id', v_neg.id, 'situacao', 'recusada',
    'repetida', false, 'punicao', false);
end $$;

-- cliente desiste de negociar: volta ao preco de referencia e re-despacha
create or replace function public.encerrar_negociacao(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_r jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if v_sol.solicitado_por <> public.pessoa_atual_id() and not public.eh_admin() then
    raise exception 'sem_permissao'; end if;
  if not v_sol.negociacao_ativa or v_sol.situacao not in ('criada','ofertada') then
    raise exception 'negociacao_nao_ativa'; end if;
  update public.negociacao_oferta set situacao='substituida', respondida_em=now()
   where solicitacao_id=p_solicitacao_id and situacao='pendente';
  update public.solicitacao set negociacao_ativa=false,
    negociacao_situacao='encerrada_sem_acordo',
    preco_final_centavos = coalesce(preco_referencia_centavos, preco_final_centavos)
      - desconto_indicacao_centavos,
    valor_profissional_centavos = coalesce(preco_referencia_centavos,
      valor_profissional_centavos),
    atualizado_em=now()
   where id=p_solicitacao_id;
  v_r := public.despachar_automatico_v11(p_solicitacao_id);
  return jsonb_build_object('solicitacao_id', p_solicitacao_id,
    'negociacao_situacao', 'encerrada_sem_acordo',
    'preco_final_centavos', (select preco_final_centavos from public.solicitacao
                              where id=p_solicitacao_id),
    'despacho', v_r);
end $$;

-- ofertas do profissional (assinatura v10 + campos v11; despacho preguicoso)
create or replace function public.listar_ofertas_profissional()
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id(); v jsonb; v_pos geography;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  perform public.despachar_pendentes_profissional_v11(v_prof);
  select posicao into v_pos from public.presenca_profissional
    where profissional_id = v_prof;
  select coalesce(jsonb_agg(jsonb_build_object(
      'oferta_id', o.id, 'solicitacao_id', s.id, 'tipo', s.tipo,
      'veiculo', s.veiculo, 'modalidade_empresarial', s.modalidade_empresarial,
      'origem_texto', s.origem_texto, 'destino_texto', s.destino_texto,
      'origem_lat', st_y(s.origem_posicao::geometry),
      'origem_lng', st_x(s.origem_posicao::geometry),
      'destino_lat', st_y(s.destino_posicao::geometry),
      'destino_lng', st_x(s.destino_posicao::geometry),
      'passageiro_lat', s.passageiro_lat, 'passageiro_lng', s.passageiro_lng,
      'passageiro_precisao_m', s.passageiro_precisao_m,
      'ida_volta', s.ida_volta, 'paradas', public.paradas_json_v7(s.id),
      'objeto_descricao', s.objeto_descricao, 'objeto_peso_g', s.objeto_peso_g,
      'distancia_rota_m', s.distancia_rota_m,
      'distancia_retirada_m', o.distancia_retirada_m,
      'distancia_profissional_retirada_m', case when v_pos is null then null
        else round(st_distance(v_pos, s.origem_posicao))::integer end,
      'preco_final_centavos', s.preco_final_centavos,
      'negociacao_ativa', s.negociacao_ativa,
      'negociacao_situacao', s.negociacao_situacao,
      'oferta_cliente_centavos', s.oferta_cliente_centavos,
      'preco_referencia_centavos', s.preco_referencia_centavos,
      'valores_rapidos_contraproposta', case when s.negociacao_ativa
        then public.valores_rapidos_negociacao_v11(
          s.oferta_cliente_centavos, s.preco_referencia_centavos)
        else '[]'::jsonb end,
      'negociacao_expira_em', s.negociacao_expira_em,
      'espera_tipo', s.espera_tipo,
      'expira_em', o.expira_em) order by o.ofertada_em), '[]'::jsonb)
    into v
  from public.oferta_despacho o
  join public.solicitacao s on s.id = o.solicitacao_id
  where o.profissional_id = v_prof and o.resposta = 'pendente'
    and o.expira_em > now() and s.situacao in ('criada','ofertada');
  return jsonb_build_object('ofertas', v);
end $$;

-- ================= indicacao R$3 + R$3 =================
create or replace function public.processar_indicacao_v11(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_ind public.indicacao%rowtype;
  v_cfg jsonb := public.config_atual_v11('indicacao');
  v_credito bigint := coalesce((v_cfg->>'credito_indicador_centavos')::bigint,300);
  v_desconto bigint := coalesce((v_cfg->>'desconto_indicado_centavos')::bigint,300);
  v_cart uuid; v_prof_pessoa uuid;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  if not found or v_sol.situacao <> 'concluida'
     or v_sol.pagamento_confirmado_em is null
     or v_sol.preco_final_centavos + v_sol.desconto_indicacao_centavos <= 0 then
    return jsonb_build_object('liberado', false, 'motivo', 'sem_conclusao_paga');
  end if;
  select * into v_ind from public.indicacao
   where indicado_pessoa_id = v_sol.solicitado_por for update;
  if not found then
    return jsonb_build_object('liberado', false, 'motivo', 'sem_indicacao');
  end if;
  if v_ind.situacao in ('beneficio_liberado','desconto_utilizado') then
    return jsonb_build_object('liberado', true, 'repetida', true,
      'situacao', v_ind.situacao);
  end if;
  if v_ind.situacao in ('inelegivel','cancelada') then
    return jsonb_build_object('liberado', false, 'situacao', v_ind.situacao,
      'motivo', v_ind.antifraude_motivo);
  end if;
  -- antifraude: indicacao registrada depois da 1a conclusao paga nao vale
  if exists (select 1 from public.solicitacao s
      where s.solicitado_por = v_ind.indicado_pessoa_id
        and s.situacao = 'concluida' and s.pagamento_confirmado_em is not null
        and s.id <> p_solicitacao_id
        and s.concluida_em < v_ind.criado_em) then
    update public.indicacao set situacao='inelegivel',
      antifraude_motivo='indicacao_apos_primeira_concluida' where id=v_ind.id;
    return jsonb_build_object('liberado', false,
      'motivo', 'indicacao_apos_primeira_concluida');
  end if;
  -- antifraude: indicador nao pode executar o pedido que libera o beneficio
  select pessoa_id into v_prof_pessoa from public.perfil_profissional
   where id = v_sol.profissional_id;
  if v_prof_pessoa is not null and v_prof_pessoa = v_ind.indicador_pessoa_id then
    update public.indicacao set situacao='inelegivel',
      antifraude_motivo='indicador_executou_primeiro_pedido' where id=v_ind.id;
    return jsonb_build_object('liberado', false,
      'motivo', 'indicador_executou_primeiro_pedido');
  end if;
  if v_ind.indicador_pessoa_id = v_ind.indicado_pessoa_id then
    update public.indicacao set situacao='inelegivel',
      antifraude_motivo='autoindicacao' where id=v_ind.id;
    return jsonb_build_object('liberado', false, 'motivo', 'autoindicacao');
  end if;
  v_cart := public.carteira_da_pessoa_v11(v_ind.indicador_pessoa_id);
  if v_cart is null then
    return jsonb_build_object('liberado', false, 'motivo', 'indicador_sem_carteira');
  end if;
  perform public.movimentar_interno_v11(v_cart, 'credito', v_credito,
    'indicacao', v_ind.id, 'indicacao:credito:' || v_ind.id::text,
    'Credito de indicacao VAI E VEM (primeira solicitacao paga e concluida)');
  update public.indicacao set situacao='beneficio_liberado',
    beneficio_liberado_em=now(), primeira_solicitacao_id=p_solicitacao_id,
    desconto_disponivel_centavos=v_desconto,
    beneficio_indicador=jsonb_build_object('credito_centavos', v_credito),
    beneficio_indicado=jsonb_build_object('desconto_centavos', v_desconto,
      'aplicacao', 'proximo_pedido')
   where id=v_ind.id;
  perform public.enfileirar_push_v11(v_ind.indicador_pessoa_id,
    'indicacao_credito', jsonb_build_object('valor_centavos', v_credito));
  perform public.enfileirar_push_v11(v_ind.indicado_pessoa_id,
    'indicacao_desconto', jsonb_build_object('valor_centavos', v_desconto));
  return jsonb_build_object('liberado', true, 'repetida', false,
    'credito_indicador_centavos', v_credito,
    'desconto_indicado_centavos', v_desconto);
end $$;

-- aplica desconto de indicacao disponivel (plataforma subsidia)
create or replace function public.aplicar_desconto_indicacao_v11(p_solicitacao_id uuid)
returns bigint language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_ind public.indicacao%rowtype;
  v_desconto bigint;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found or v_sol.negociacao_ativa then return 0; end if;
  select * into v_ind from public.indicacao
   where indicado_pessoa_id = v_sol.solicitado_por
     and situacao = 'beneficio_liberado'
     and desconto_disponivel_centavos > 0 for update;
  if not found then return 0; end if;
  v_desconto := least(v_ind.desconto_disponivel_centavos, v_sol.preco_final_centavos);
  if v_desconto <= 0 then return 0; end if;
  update public.solicitacao set
    preco_final_centavos = preco_final_centavos - v_desconto,
    desconto_indicacao_centavos = v_desconto, atualizado_em = now()
   where id = p_solicitacao_id;
  update public.indicacao set
    desconto_disponivel_centavos = desconto_disponivel_centavos - v_desconto,
    desconto_usado_em = now(), desconto_solicitacao_id = p_solicitacao_id,
    situacao = case when desconto_disponivel_centavos - v_desconto > 0
                    then 'beneficio_liberado' else 'desconto_utilizado' end
   where id = v_ind.id;
  return v_desconto;
end $$;

create or replace function public.minha_indicacao()
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id(); v_codigo text; v_cfg jsonb;
  v_qtd integer; v_ind public.indicacao%rowtype;
begin
  if auth.uid() is null or v_pessoa is null then raise exception 'perfil_necessario'; end if;
  select codigo into v_codigo from public.codigo_indicacao where pessoa_id=v_pessoa;
  if v_codigo is null then
    loop
      v_codigo := upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
      begin
        insert into public.codigo_indicacao(pessoa_id,codigo) values (v_pessoa,v_codigo);
        exit;
      exception when unique_violation then
        select codigo into v_codigo from public.codigo_indicacao where pessoa_id=v_pessoa;
        if v_codigo is not null then exit; end if;
      end;
    end loop;
  end if;
  v_cfg := public.config_atual_v11('indicacao');
  select count(*)::integer into v_qtd from public.indicacao
   where indicador_pessoa_id=v_pessoa;
  select * into v_ind from public.indicacao where indicado_pessoa_id=v_pessoa;
  return jsonb_build_object('codigo',v_codigo,
    'link_download',v_cfg->>'link_download',
    'texto_compartilhar','Conheca o VAI E VEM: corridas e entregas do seu jeito. '
      || case when nullif(v_cfg->>'link_download','') is not null
              then 'Baixe aqui: '||(v_cfg->>'link_download')||' '
              else 'Peca o link de download para quem te indicou. ' end
      || 'Use meu codigo de indicacao: '||v_codigo,
    'indicados_qtd',v_qtd,
    'beneficio_definido',coalesce((v_cfg->>'beneficio_definido')::boolean,false),
    'credito_indicador_centavos',
      coalesce((v_cfg->>'credito_indicador_centavos')::bigint,300),
    'desconto_indicado_centavos',
      coalesce((v_cfg->>'desconto_indicado_centavos')::bigint,300),
    'beneficio_observacao','Apos a primeira solicitacao paga e concluida de '
      || 'quem foi indicado: R$ 3,00 de credito para quem indicou e '
      || 'R$ 3,00 de desconto no proximo pedido de quem foi indicado.',
    'minha_indicacao_situacao', v_ind.situacao,
    'meu_desconto_disponivel_centavos',
      coalesce(v_ind.desconto_disponivel_centavos,0));
end $$;

create or replace function public.registrar_indicacao(p_codigo text)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id(); v_indicador uuid;
  v_codigo text := upper(trim(coalesce(p_codigo,'')));
  v_exist public.indicacao%rowtype; v_id uuid; v_situacao text := 'registrada';
  v_motivo text;
begin
  if auth.uid() is null or v_pessoa is null then raise exception 'perfil_necessario'; end if;
  if v_codigo = '' then return jsonb_build_object('registrada',false,'motivo','sem_codigo'); end if;
  select pessoa_id into v_indicador from public.codigo_indicacao where codigo=v_codigo;
  if v_indicador is null then raise exception 'codigo_indicacao_invalido'; end if;
  if v_indicador = v_pessoa then raise exception 'indicacao_propria_nao_permitida'; end if;
  select * into v_exist from public.indicacao where indicado_pessoa_id=v_pessoa;
  if found then
    return jsonb_build_object('registrada',true,'repetida',true,'situacao',v_exist.situacao);
  end if;
  if exists (select 1 from public.solicitacao
      where solicitado_por=v_pessoa and situacao='concluida'
        and pagamento_confirmado_em is not null) then
    v_situacao := 'inelegivel'; v_motivo := 'indicacao_apos_primeira_concluida';
  end if;
  insert into public.indicacao(indicador_pessoa_id,indicado_pessoa_id,codigo,
    situacao, antifraude_motivo)
  values (v_indicador,v_pessoa,v_codigo,v_situacao,v_motivo) returning id into v_id;
  return jsonb_build_object('registrada',true,'repetida',false,
    'situacao',v_situacao,'motivo',v_motivo,
    'credito_indicador_centavos',300,'desconto_indicado_centavos',300);
end $$;

-- ================= criar solicitacao v11 =================
create or replace function public.criar_solicitacao_v11(
  p_tipo text, p_veiculo text, p_modalidade text,
  p_origem_texto text, p_destino_texto text,
  p_origem_lat double precision, p_origem_lng double precision,
  p_destino_lat double precision, p_destino_lng double precision,
  p_distancia_rota_m integer, p_chave_idempotencia text,
  p_objeto_descricao text default null, p_objeto_peso_g integer default null,
  p_passageiros_qtd integer default null,
  p_ida_volta boolean default false,
  p_paradas jsonb default '[]'::jsonb,
  p_passageiro_lat double precision default null,
  p_passageiro_lng double precision default null,
  p_passageiro_precisao_m integer default null,
  p_negociacao_oferta_centavos bigint default null,
  p_espera_tipo text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
  v_perfil uuid := public.perfil_passageiro_atual_id();
  v_preco jsonb; v_id uuid; v_exist uuid; v_concluidos integer; v_qtd integer;
  v_dest_texto text := p_destino_texto;
  v_dest_lat double precision := p_destino_lat;
  v_dest_lng double precision := p_destino_lng;
  v_referencia bigint; v_final bigint; v_espera text;
  v_cfg jsonb := public.config_atual_v11('despacho');
  v_neg_validade integer := coalesce((v_cfg->>'negociacao_validade_s')::integer,120);
  v_desconto bigint := 0; v_despacho jsonb; v_neg_expira timestamptz;
begin
  if v_pessoa is null or v_perfil is null then
    raise exception 'perfil_passageiro_necessario'; end if;
  if p_tipo = 'entrega_empresarial' then
    raise exception 'usar_criar_solicitacao_empresa_v11'; end if;
  if p_tipo not in ('corrida','entrega_pf') then raise exception 'tipo_invalido'; end if;
  if p_veiculo not in ('moto','carro') then raise exception 'veiculo_invalido'; end if;
  if p_tipo='corrida' and p_veiculo='moto' and coalesce(p_passageiros_qtd,1) > 1 then
    raise exception 'moto_um_passageiro'; end if;
  if p_objeto_peso_g is not null and p_objeto_peso_g > 20000 then
    raise exception 'peso_acima_limite'; end if;
  if p_origem_lat not between -90 and 90 or p_destino_lat not between -90 and 90
     or p_origem_lng not between -180 and 180 or p_destino_lng not between -180 and 180
     or (p_passageiro_lat is null) <> (p_passageiro_lng is null)
     or p_passageiro_lat not between -90 and 90
     or p_passageiro_lng not between -180 and 180
     or (p_passageiro_precisao_m is not null
         and p_passageiro_precisao_m not between 0 and 10000) then
    raise exception 'coordenada_invalida'; end if;
  v_espera := coalesce(p_espera_tipo,
    case when p_tipo='corrida' then 'passageiro' else 'entrega' end);
  if v_espera not in ('passageiro','entrega','presencial_banco_cartorio') then
    raise exception 'espera_tipo_invalido'; end if;
  if v_espera = 'presencial_banco_cartorio' and p_tipo = 'corrida' then
    raise exception 'espera_presencial_somente_entrega'; end if;
  if p_negociacao_oferta_centavos is not null then
    if p_tipo <> 'corrida' then
      raise exception 'negociacao_somente_corrida_economica'; end if;
    if p_negociacao_oferta_centavos <= 0 then
      raise exception 'oferta_negociacao_invalida'; end if;
  end if;
  if p_chave_idempotencia is not null then
    select id into v_exist from public.solicitacao
      where solicitado_por = v_pessoa and chave_idempotencia = p_chave_idempotencia;
    if v_exist is not null then
      return (select jsonb_build_object('solicitacao_id', id,
        'preco_final_centavos', preco_final_centavos,
        'preco_referencia_centavos', preco_referencia_centavos,
        'situacao', situacao, 'negociacao_ativa', negociacao_ativa,
        'negociacao_situacao', negociacao_situacao,
        'oferta_cliente_centavos', oferta_cliente_centavos,
        'desconto_indicacao_centavos', desconto_indicacao_centavos,
        'ida_volta', ida_volta, 'paradas', public.paradas_json_v7(id),
        'repetida', true) from public.solicitacao where id = v_exist);
    end if;
  end if;
  if p_paradas is not null and jsonb_typeof(p_paradas)='array'
     and jsonb_array_length(p_paradas) > 0 then
    v_dest_texto := trim(p_paradas->-1->>'endereco_texto');
    v_dest_lat := (p_paradas->-1->>'lat')::double precision;
    v_dest_lng := (p_paradas->-1->>'lng')::double precision;
  end if;
  select pedidos_concluidos into v_concluidos
    from public.perfil_passageiro where id = v_perfil;
  v_preco := public.calcular_preco_v10_em(p_tipo, p_veiculo, p_modalidade,
    p_distancia_rota_m, v_concluidos, now(), coalesce(p_ida_volta,false), null, false,
    p_origem_lat, p_origem_lng, null, null);
  v_referencia := (v_preco->>'preco_final_centavos')::bigint;
  if p_negociacao_oferta_centavos is not null
     and p_negociacao_oferta_centavos > v_referencia then
    raise exception 'oferta_acima_preco_referencia'; end if;
  v_final := coalesce(p_negociacao_oferta_centavos, v_referencia);
  v_neg_expira := case when p_negociacao_oferta_centavos is null then null
    else now() + make_interval(secs => v_neg_validade) end;
  insert into public.solicitacao (tipo, veiculo, modalidade_empresarial,
    solicitante_passageiro_id, solicitado_por, origem_texto, destino_texto,
    origem_posicao, destino_posicao, distancia_rota_m, preco_final_centavos,
    preco_referencia_centavos, valor_profissional_centavos,
    regra_tarifaria_versao, fidelidade_desconto_centavos, dinamica_percentual,
    deslocamento_motivo_zero, forma_pagamento, objeto_descricao, objeto_peso_g,
    passageiros_qtd, chave_idempotencia, ida_volta,
    passageiro_lat, passageiro_lng, passageiro_precisao_m, passageiro_posicao_em,
    negociacao_ativa, negociacao_situacao, oferta_cliente_centavos,
    negociacao_expira_em, espera_tipo)
  values (p_tipo, p_veiculo, null, v_perfil, v_pessoa,
    p_origem_texto, v_dest_texto,
    st_setsrid(st_makepoint(p_origem_lng, p_origem_lat),4326)::geography,
    st_setsrid(st_makepoint(v_dest_lng, v_dest_lat),4326)::geography,
    p_distancia_rota_m, v_final, v_referencia, v_final,
    (v_preco->>'regra_tarifaria_versao')::integer,
    (v_preco->>'fidelidade_desconto_centavos')::bigint,
    (v_preco->>'dinamica_percentual')::numeric, 'sem_posicao_profissional',
    'individual', p_objeto_descricao, p_objeto_peso_g, p_passageiros_qtd,
    p_chave_idempotencia, coalesce(p_ida_volta,false),
    p_passageiro_lat, p_passageiro_lng, p_passageiro_precisao_m,
    case when p_passageiro_lat is null then null else now() end,
    p_negociacao_oferta_centavos is not null,
    case when p_negociacao_oferta_centavos is null then null
         else 'aguardando_profissional' end,
    p_negociacao_oferta_centavos, v_neg_expira, v_espera)
  returning id into v_id;
  v_qtd := public.registrar_paradas_v7(v_id, p_paradas,
    p_destino_texto, p_destino_lat, p_destino_lng);
  if p_negociacao_oferta_centavos is not null then
    insert into public.negociacao_oferta (solicitacao_id, autor_tipo,
      valor_centavos, chave_idempotencia, expira_em)
    values (v_id, 'cliente', p_negociacao_oferta_centavos,
      'cliente:' || v_id::text, v_neg_expira);
  else
    v_desconto := public.aplicar_desconto_indicacao_v11(v_id);
  end if;
  insert into public.evento_solicitacao
    (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (v_id, 'criada', 'pessoa', v_pessoa,
    jsonb_build_object('ida_volta', coalesce(p_ida_volta,false),
      'paradas_qtd', v_qtd, 'negociacao_ativa',
      p_negociacao_oferta_centavos is not null, 'espera_tipo', v_espera,
      'versao_rpc', 'v11'));
  v_despacho := public.despachar_automatico_v11(v_id);
  return jsonb_build_object('solicitacao_id', v_id,
    'preco_final_centavos', (select preco_final_centavos from public.solicitacao
                              where id=v_id),
    'preco_referencia_centavos', v_referencia,
    'situacao', (select situacao from public.solicitacao where id=v_id),
    'negociacao_ativa', p_negociacao_oferta_centavos is not null,
    'negociacao_situacao', case when p_negociacao_oferta_centavos is null
      then null else 'aguardando_profissional' end,
    'oferta_cliente_centavos', p_negociacao_oferta_centavos,
    'negociacao_expira_em', v_neg_expira,
    'desconto_indicacao_centavos', v_desconto,
    'espera_tipo', v_espera,
    'ida_volta', coalesce(p_ida_volta,false),
    'paradas', public.paradas_json_v7(v_id),
    'despacho', v_despacho, 'repetida', false);
end $$;

create or replace function public.criar_solicitacao_empresa_v11(
  p_modalidade text, p_veiculo text,
  p_origem_texto text, p_destino_texto text,
  p_origem_lat double precision, p_origem_lng double precision,
  p_destino_lat double precision, p_destino_lng double precision,
  p_distancia_rota_m integer, p_chave_idempotencia text,
  p_objeto_descricao text default null, p_objeto_peso_g integer default null,
  p_ida_volta boolean default false,
  p_paradas jsonb default '[]'::jsonb,
  p_empresa_id uuid default null,
  p_espera_tipo text default null)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id();
  v_empresa uuid := coalesce(p_empresa_id, public.empresa_atual_id());
  v_preco jsonb; v_id uuid; v_exist uuid; v_qtd integer;
  v_contrato public.contrato_empresarial%rowtype;
  v_forma text := 'individual'; v_aviso text; v_comprometido bigint;
  v_dest_texto text := p_destino_texto;
  v_dest_lat double precision := p_destino_lat;
  v_dest_lng double precision := p_destino_lng;
  v_espera text := coalesce(p_espera_tipo, 'entrega'); v_despacho jsonb;
begin
  if auth.uid() is null or v_pessoa is null then raise exception 'nao_autenticado'; end if;
  if v_empresa is null then raise exception 'empresa_necessaria_criar_empresa_teste'; end if;
  if not public.eh_admin() and not exists (
      select 1 from public.empresa e where e.id = v_empresa
        and e.responsavel_perfil_id = public.perfil_passageiro_atual_id()
        and e.situacao = 'ativa') then
    raise exception 'sem_permissao_empresa'; end if;
  if p_modalidade not in ('economica','normal','urgente') then
    raise exception 'modalidade_invalida'; end if;
  if p_veiculo not in ('moto','carro') then raise exception 'veiculo_invalido'; end if;
  if p_objeto_peso_g is not null and p_objeto_peso_g > 20000 then
    raise exception 'peso_acima_limite'; end if;
  if v_espera not in ('entrega','presencial_banco_cartorio') then
    raise exception 'espera_tipo_invalido'; end if;
  if p_origem_lat not between -90 and 90 or p_destino_lat not between -90 and 90
     or p_origem_lng not between -180 and 180 or p_destino_lng not between -180 and 180 then
    raise exception 'coordenada_invalida'; end if;
  if p_chave_idempotencia is not null then
    select id into v_exist from public.solicitacao
      where solicitado_por = v_pessoa and chave_idempotencia = p_chave_idempotencia;
    if v_exist is not null then
      return (select jsonb_build_object('solicitacao_id', id,
        'preco_final_centavos', preco_final_centavos, 'situacao', situacao,
        'forma_pagamento', forma_pagamento,
        'faturamento_contrato', forma_pagamento = 'contrato',
        'fidelidade_desconto_centavos', fidelidade_desconto_centavos,
        'ida_volta', ida_volta, 'paradas', public.paradas_json_v7(id),
        'repetida', true) from public.solicitacao where id = v_exist);
    end if;
  end if;
  if p_paradas is not null and jsonb_typeof(p_paradas)='array'
     and jsonb_array_length(p_paradas) > 0 then
    v_dest_texto := trim(p_paradas->-1->>'endereco_texto');
    v_dest_lat := (p_paradas->-1->>'lat')::double precision;
    v_dest_lng := (p_paradas->-1->>'lng')::double precision;
  end if;
  v_preco := public.calcular_preco_v10_em('entrega_empresarial', p_veiculo,
    p_modalidade, p_distancia_rota_m, public.empresa_concluidos_v11(v_empresa),
    now(), coalesce(p_ida_volta,false), null, false,
    p_origem_lat, p_origem_lng, null, null);
  select * into v_contrato from public.contrato_empresarial
   where empresa_id = v_empresa and situacao = 'ativo'
     and vigencia_inicio <= current_date
     and (vigencia_fim is null or vigencia_fim >= current_date)
   order by criado_em desc limit 1;
  if v_contrato.id is null then
    v_aviso := 'sem_contrato_ativo_pagamento_individual';
  elsif not (p_modalidade = any (v_contrato.modalidades_autorizadas)) then
    v_aviso := 'modalidade_nao_autorizada_no_contrato_pagamento_individual';
  else
    select coalesce(sum(preco_final_centavos),0) into v_comprometido
      from public.solicitacao
     where contrato_id = v_contrato.id and forma_pagamento = 'contrato'
       and situacao not in ('cancelada_solicitante','cancelada_profissional',
                            'expirada_sem_aceite');
    if v_comprometido + (v_preco->>'preco_final_centavos')::bigint
         > v_contrato.limite_credito_centavos then
      v_aviso := 'limite_credito_insuficiente_para_esta_entrega_pagamento_individual';
    else
      v_forma := 'contrato';
    end if;
  end if;
  insert into public.solicitacao (tipo, veiculo, modalidade_empresarial,
    empresa_id, solicitado_por, origem_texto, destino_texto,
    origem_posicao, destino_posicao, distancia_rota_m, preco_final_centavos,
    preco_referencia_centavos, valor_profissional_centavos,
    regra_tarifaria_versao, fidelidade_desconto_centavos, dinamica_percentual,
    deslocamento_motivo_zero, forma_pagamento, contrato_id,
    objeto_descricao, objeto_peso_g, chave_idempotencia, ida_volta, espera_tipo)
  values ('entrega_empresarial', p_veiculo, p_modalidade,
    v_empresa, v_pessoa, p_origem_texto, v_dest_texto,
    st_setsrid(st_makepoint(p_origem_lng, p_origem_lat),4326)::geography,
    st_setsrid(st_makepoint(v_dest_lng, v_dest_lat),4326)::geography,
    p_distancia_rota_m, (v_preco->>'preco_final_centavos')::bigint,
    (v_preco->>'preco_final_centavos')::bigint,
    (v_preco->>'preco_final_centavos')::bigint,
    (v_preco->>'regra_tarifaria_versao')::integer,
    (v_preco->>'fidelidade_desconto_centavos')::bigint,
    (v_preco->>'dinamica_percentual')::numeric, 'sem_posicao_profissional',
    v_forma, case when v_forma='contrato' then v_contrato.id end,
    p_objeto_descricao, p_objeto_peso_g, p_chave_idempotencia,
    coalesce(p_ida_volta,false), v_espera)
  returning id into v_id;
  v_qtd := public.registrar_paradas_v7(v_id, p_paradas,
    p_destino_texto, p_destino_lat, p_destino_lng);
  insert into public.evento_solicitacao
    (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (v_id, 'criada', 'pessoa', v_pessoa,
    jsonb_build_object('empresa_id', v_empresa, 'forma_pagamento', v_forma,
      'aviso', v_aviso, 'ida_volta', coalesce(p_ida_volta,false),
      'paradas_qtd', v_qtd, 'espera_tipo', v_espera, 'versao_rpc', 'v11'));
  v_despacho := public.despachar_automatico_v11(v_id);
  return jsonb_build_object('solicitacao_id', v_id,
    'preco_final_centavos', (v_preco->>'preco_final_centavos')::bigint,
    'fidelidade_desconto_centavos',
      (v_preco->>'fidelidade_desconto_centavos')::bigint,
    'situacao', (select situacao from public.solicitacao where id=v_id),
    'empresa_id', v_empresa, 'forma_pagamento', v_forma,
    'faturamento_contrato', v_forma = 'contrato', 'aviso', v_aviso,
    'espera_tipo', v_espera, 'ida_volta', coalesce(p_ida_volta,false),
    'paradas', public.paradas_json_v7(v_id), 'despacho', v_despacho,
    'repetida', false);
end $$;

-- ================= presenca: online/localizacao disparam despacho =================
create or replace function public.definir_online_profissional(p_online boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id(); v_desp integer := 0;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  if p_online and not exists (select 1 from public.perfil_profissional
      where id = v_prof and situacao_aprovacao = 'aprovado') then
    raise exception 'profissional_nao_aprovado';
  end if;
  update public.perfil_profissional set online = p_online where id = v_prof;
  insert into public.presenca_profissional (profissional_id, online, atualizado_em)
    values (v_prof, p_online, now())
    on conflict (profissional_id) do update set online = excluded.online,
      atualizado_em = now();
  if p_online then
    v_desp := public.despachar_pendentes_profissional_v11(v_prof);
  end if;
  return jsonb_build_object('perfil_profissional_id', v_prof, 'online', p_online,
    'ofertas_despachadas', v_desp);
end $$;

create or replace function public.atualizar_localizacao_profissional(
  p_lat double precision, p_lng double precision,
  p_precisao_m integer default null, p_velocidade numeric default null,
  p_rumo numeric default null, p_registrado_em timestamptz default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_pres public.presenca_profissional%rowtype; v_desp integer := 0;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  if not exists (select 1 from public.perfil_profissional
      where id = v_prof and situacao_aprovacao = 'aprovado') then
    raise exception 'profissional_nao_aprovado'; end if;
  if p_lat is null or p_lng is null or p_lat not between -90 and 90
     or p_lng not between -180 and 180 then
    raise exception 'coordenada_invalida'; end if;
  if p_precisao_m is not null and p_precisao_m not between 0 and 10000 then
    raise exception 'precisao_invalida'; end if;
  if p_velocidade is not null and p_velocidade < 0 then
    raise exception 'velocidade_invalida'; end if;
  if p_rumo is not null and p_rumo not between 0 and 360 then
    raise exception 'rumo_invalido'; end if;
  if p_registrado_em is not null
     and (p_registrado_em < now() - interval '5 minutes'
          or p_registrado_em > now() + interval '1 minute') then
    raise exception 'timestamp_fora_da_janela'; end if;
  select * into v_pres from public.presenca_profissional
   where profissional_id = v_prof for update;
  if not found or not (v_pres.online or v_pres.em_servico) then
    raise exception 'profissional_offline'; end if;
  update public.presenca_profissional set
    posicao = st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography,
    precisao_m = p_precisao_m, velocidade = p_velocidade, rumo = p_rumo,
    atualizado_em = now()
  where profissional_id = v_prof;
  if v_pres.online and not v_pres.em_servico then
    v_desp := public.despachar_pendentes_profissional_v11(v_prof);
  end if;
  return jsonb_build_object('perfil_profissional_id', v_prof,
    'lat', p_lat, 'lng', p_lng, 'precisao_m', p_precisao_m,
    'atualizado_em', now(), 'ofertas_despachadas', v_desp);
end $$;

-- ================= espera cobrada + CHEGUEI + retomar =================
create or replace function public.minutos_gratis_espera_v11(p_espera_tipo text)
returns integer language sql stable security definer
set search_path = public, pg_temp as $$
  select coalesce((public.config_atual_v11('espera')
    ->'minutos_gratis'->>coalesce(p_espera_tipo,'entrega'))::integer,
    case when p_espera_tipo='presencial_banco_cartorio' then 5 else 2 end)
$$;

create or replace function public.fechar_espera_v11(
  p_solicitacao_id uuid, p_quando timestamptz default now())
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_med public.medicao_espera%rowtype; v_sol public.solicitacao%rowtype;
  v_cfg jsonb := public.config_atual_v11('espera');
  v_cent_min integer := coalesce((v_cfg->>'centavos_por_minuto')::integer,50);
  v_seg integer; v_exc integer; v_valor bigint; v_gratis integer;
begin
  select * into v_med from public.medicao_espera
   where solicitacao_id = p_solicitacao_id for update;
  if not found then
    return jsonb_build_object('espera_valor_centavos', 0, 'sem_medicao', true);
  end if;
  if v_med.fim_em is not null then
    return jsonb_build_object('espera_valor_centavos',
      coalesce(v_med.valor_cobrado_centavos,0),
      'segundos_medidos', v_med.segundos_medidos,
      'segundos_excedentes', v_med.segundos_excedentes,
      'minutos_gratis', v_med.minutos_gratis, 'repetida', true);
  end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  v_gratis := coalesce(v_med.minutos_gratis,
    public.minutos_gratis_espera_v11(coalesce(v_med.espera_tipo, v_sol.espera_tipo)));
  v_seg := greatest(0, floor(extract(epoch from (p_quando - v_med.inicio_em)))::integer);
  v_exc := greatest(0, v_seg - v_gratis * 60);
  v_valor := round(v_exc::numeric * v_cent_min / 60)::bigint;
  update public.medicao_espera set fim_em = p_quando, segundos_medidos = v_seg,
    segundos_excedentes = v_exc, minutos_gratis = v_gratis,
    valor_cobrado_centavos = v_valor, regra_versao = 11,
    espera_tipo = coalesce(espera_tipo, v_sol.espera_tipo)
   where solicitacao_id = p_solicitacao_id;
  if v_valor > 0 then
    update public.solicitacao set
      preco_final_centavos = preco_final_centavos + v_valor,
      valor_profissional_centavos = coalesce(valor_profissional_centavos,
        preco_final_centavos) + v_valor,
      espera_valor_centavos = v_valor, atualizado_em = now()
     where id = p_solicitacao_id;
  else
    update public.solicitacao set espera_valor_centavos = 0, atualizado_em = now()
     where id = p_solicitacao_id;
  end if;
  return jsonb_build_object('espera_valor_centavos', v_valor,
    'segundos_medidos', v_seg, 'segundos_excedentes', v_exc,
    'minutos_gratis', v_gratis, 'centavos_por_minuto', v_cent_min,
    'repetida', false);
end $$;

create or replace function public.registrar_cheguei(
  p_solicitacao_id uuid, p_lat double precision default null,
  p_lng double precision default null, p_precisao_m integer default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_sol public.solicitacao%rowtype; v_exist public.registro_chegada%rowtype;
  v_dist integer; v_gratis integer;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if v_sol.profissional_id is distinct from v_prof then
    raise exception 'somente_designado'; end if;
  v_gratis := public.minutos_gratis_espera_v11(v_sol.espera_tipo);
  select * into v_exist from public.registro_chegada
   where solicitacao_id = p_solicitacao_id;
  if found then
    return jsonb_build_object('solicitacao_id', p_solicitacao_id,
      'registrado_em', v_exist.registrado_em, 'repetida', true,
      'espera_tipo', v_sol.espera_tipo, 'minutos_gratis', v_gratis,
      'gratis_ate', v_exist.registrado_em + make_interval(mins => v_gratis),
      'centavos_por_minuto', coalesce(
        (public.config_atual_v11('espera')->>'centavos_por_minuto')::integer,50));
  end if;
  if v_sol.situacao not in ('aceita','a_caminho_retirada') then
    raise exception 'transicao_invalida'; end if;
  if (p_lat is null) <> (p_lng is null)
     or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'coordenada_invalida'; end if;
  if p_lat is not null then
    v_dist := round(st_distance(
      st_setsrid(st_makepoint(p_lng, p_lat),4326)::geography,
      v_sol.origem_posicao))::integer;
  end if;
  insert into public.registro_chegada
    (solicitacao_id, profissional_id, posicao, precisao_m, distancia_ponto_m)
  values (p_solicitacao_id, v_prof,
    case when p_lat is null then null
      else st_setsrid(st_makepoint(p_lng, p_lat),4326)::geography end,
    p_precisao_m, v_dist);
  insert into public.medicao_espera
    (solicitacao_id, inicio_em, minutos_gratis, espera_tipo)
  values (p_solicitacao_id, now(), v_gratis, v_sol.espera_tipo)
  on conflict (solicitacao_id) do nothing;
  update public.solicitacao set situacao = 'chegou_retirada', chegou_em = now(),
    deslocamento_iniciado_em = coalesce(deslocamento_iniciado_em, now()),
    atualizado_em = now()
   where id = p_solicitacao_id;
  insert into public.evento_solicitacao
    (solicitacao_id, tipo_evento, ator_tipo, ator_id, posicao, precisao_m, detalhe)
  values (p_solicitacao_id, 'chegou_retirada', 'pessoa', public.pessoa_atual_id(),
    case when p_lat is null then null
      else st_setsrid(st_makepoint(p_lng, p_lat),4326)::geography end,
    p_precisao_m, jsonb_build_object('espera_tipo', v_sol.espera_tipo,
      'minutos_gratis', v_gratis, 'versao_rpc', 'v11'));
  return jsonb_build_object('solicitacao_id', p_solicitacao_id,
    'registrado_em', now(), 'distancia_ponto_m', v_dist,
    'espera_tipo', v_sol.espera_tipo, 'minutos_gratis', v_gratis,
    'gratis_ate', now() + make_interval(mins => v_gratis),
    'centavos_por_minuto', coalesce(
      (public.config_atual_v11('espera')->>'centavos_por_minuto')::integer,50));
end $$;

create or replace function public.iniciar_deslocamento(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_sol public.solicitacao%rowtype;
begin
  if auth.uid() is null or v_prof is null then
    raise exception 'perfil_profissional_necessario'; end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if v_sol.profissional_id is distinct from v_prof then
    raise exception 'somente_designado'; end if;
  if v_sol.situacao = 'a_caminho_retirada' then
    return jsonb_build_object('solicitacao_id', p_solicitacao_id,
      'situacao', v_sol.situacao,
      'deslocamento_iniciado_em', v_sol.deslocamento_iniciado_em,
      'repetida', true);
  end if;
  if v_sol.situacao <> 'aceita' then raise exception 'transicao_invalida'; end if;
  update public.solicitacao set situacao='a_caminho_retirada',
    deslocamento_iniciado_em = coalesce(deslocamento_iniciado_em, now()),
    atualizado_em = now()
   where id = p_solicitacao_id;
  insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id)
  values (p_solicitacao_id, 'deslocamento_iniciado', 'pessoa', public.pessoa_atual_id());
  return jsonb_build_object('solicitacao_id', p_solicitacao_id,
    'situacao', 'a_caminho_retirada', 'deslocamento_iniciado_em', now(),
    'repetida', false);
end $$;

create or replace function public.retomar_apos_espera(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_sol public.solicitacao%rowtype; v_espera jsonb;
begin
  if auth.uid() is null or v_prof is null then
    raise exception 'perfil_profissional_necessario'; end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if v_sol.profissional_id is distinct from v_prof then
    raise exception 'somente_designado'; end if;
  if v_sol.situacao = 'em_andamento' then
    v_espera := public.fechar_espera_v11(p_solicitacao_id);
    return jsonb_build_object('solicitacao_id', p_solicitacao_id,
      'situacao', 'em_andamento', 'espera', v_espera,
      'preco_final_centavos', (select preco_final_centavos
        from public.solicitacao where id=p_solicitacao_id), 'repetida', true);
  end if;
  if v_sol.situacao <> 'chegou_retirada' then
    raise exception 'transicao_invalida'; end if;
  v_espera := public.fechar_espera_v11(p_solicitacao_id);
  update public.solicitacao set situacao='em_andamento',
    coletou_embarcou_em = coalesce(coletou_embarcou_em, now()),
    atualizado_em = now()
   where id = p_solicitacao_id;
  insert into public.evento_solicitacao
    (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
  values (p_solicitacao_id, 'retomou_apos_espera', 'pessoa',
    public.pessoa_atual_id(), v_espera);
  return jsonb_build_object('solicitacao_id', p_solicitacao_id,
    'situacao', 'em_andamento', 'espera', v_espera,
    'preco_final_centavos', (select preco_final_centavos
      from public.solicitacao where id=p_solicitacao_id), 'repetida', false);
end $$;

-- ================= transicoes: concluir / cancelar / retomar / deslocar =================
create or replace function public.transicao_solicitacao(
  p_solicitacao_id uuid, p_acao text, p_motivo text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_pessoa uuid := public.pessoa_atual_id();
  v_prof uuid := public.perfil_profissional_atual_id(); v_nova text;
  v_espera jsonb; v_taxa bigint := 0; v_cfg jsonb; v_cart uuid;
  v_valor_prof bigint; v_indicacao jsonb; v_periodo text;
begin
  if p_acao = 'retomar' then
    return public.retomar_apos_espera(p_solicitacao_id);
  end if;
  if p_acao = 'iniciar_deslocamento' then
    return public.iniciar_deslocamento(p_solicitacao_id);
  end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;

  if p_acao = 'concluir' then
    if v_sol.profissional_id is distinct from v_prof then
      raise exception 'somente_designado'; end if;
    if v_sol.situacao = 'concluida' then
      return jsonb_build_object('situacao','concluida','repetida',true,
        'preco_final_centavos', v_sol.preco_final_centavos);
    end if;
    if v_sol.situacao not in ('aceita','a_caminho_retirada','chegou_retirada','em_andamento') then
      raise exception 'transicao_invalida'; end if;
    v_espera := public.fechar_espera_v11(p_solicitacao_id);
    select * into v_sol from public.solicitacao where id = p_solicitacao_id;
    v_nova := 'concluida';
    update public.solicitacao set situacao=v_nova, concluida_em=now(),
      atualizado_em=now(),
      pagamento_confirmado_em = coalesce(pagamento_confirmado_em,
        case when exists (select 1 from public.pix_transacao
              where solicitacao_id=p_solicitacao_id
                and tipo='cobranca_cliente' and situacao='criada_simulada')
             then null else now() end)
     where id=p_solicitacao_id;
    if v_sol.solicitante_passageiro_id is not null then
      update public.perfil_passageiro
         set pedidos_concluidos = pedidos_concluidos + 1
       where id = v_sol.solicitante_passageiro_id;
    end if;
    if v_sol.empresa_id is not null then
      update public.empresa set pedidos_concluidos_mes = pedidos_concluidos_mes + 1,
        atualizado_em = now() where id = v_sol.empresa_id;
      v_periodo := to_char(now() at time zone 'America/Sao_Paulo', 'YYYY-MM');
      insert into public.fidelidade_contagem (empresa_id, periodo, concluidos_qtd)
      values (v_sol.empresa_id, v_periodo, 1)
      on conflict (empresa_id, periodo) where empresa_id is not null
      do update set concluidos_qtd = public.fidelidade_contagem.concluidos_qtd + 1,
        atualizado_em = now();
    end if;
    update public.presenca_profissional set em_servico=false,
      solicitacao_atual_id=null, atualizado_em=now()
     where profissional_id = v_prof;
    -- credito ao profissional: valor_profissional (acordado/referencia +
    -- espera; desconto de indicacao subsidiado pela plataforma)
    v_valor_prof := coalesce(v_sol.valor_profissional_centavos,
      v_sol.preco_final_centavos);
    select id into v_cart from public.carteira
     where perfil_profissional_id = v_prof;
    if v_cart is not null and v_valor_prof > 0 then
      perform public.movimentar_interno_v11(v_cart, 'credito', v_valor_prof,
        'solicitacao', p_solicitacao_id,
        'conclusao:' || p_solicitacao_id::text,
        'Conclusao VAI E VEM v11 (teste, sem dinheiro real)');
    end if;
    v_indicacao := public.processar_indicacao_v11(p_solicitacao_id);
    insert into public.evento_solicitacao
      (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
    values (p_solicitacao_id, 'concluida', 'pessoa', v_pessoa,
      jsonb_build_object('espera', v_espera, 'indicacao', v_indicacao,
        'valor_profissional_centavos', v_valor_prof, 'versao_rpc','v11'));
    return jsonb_build_object('situacao', v_nova, 'repetida', false,
      'preco_final_centavos', (select preco_final_centavos
        from public.solicitacao where id=p_solicitacao_id),
      'valor_profissional_centavos', v_valor_prof,
      'espera', v_espera, 'indicacao', v_indicacao);
  end if;

  if p_acao = 'cancelar' then
    if v_sol.situacao in ('cancelada_solicitante','cancelada_profissional') then
      return jsonb_build_object('situacao', v_sol.situacao, 'repetida', true,
        'taxa_cancelamento_centavos', v_sol.taxa_cancelamento_centavos);
    end if;
    if v_sol.situacao in ('concluida','expirada_sem_aceite') then
      raise exception 'transicao_invalida'; end if;
    if v_sol.solicitado_por <> v_pessoa
       and v_sol.profissional_id is distinct from v_prof
       and not public.eh_admin() then raise exception 'sem_permissao'; end if;
    v_cfg := public.config_atual_v11('espera');
    if v_sol.profissional_id is not null and v_sol.profissional_id = v_prof
       and v_sol.solicitado_por <> v_pessoa then
      -- profissional cancela: sem taxa ao cliente
      v_nova := 'cancelada_profissional'; v_taxa := 0;
    elsif public.eh_admin() and v_sol.solicitado_por <> v_pessoa then
      v_nova := 'cancelada_solicitante'; v_taxa := 0;
    else
      -- cliente: gratis antes do aceite e antes do deslocamento;
      -- apos deslocamento iniciado, taxa configurada (R$ 5,00)
      v_nova := 'cancelada_solicitante';
      if v_sol.profissional_id is not null
         and (v_sol.deslocamento_iniciado_em is not null
              or v_sol.situacao in
                 ('a_caminho_retirada','chegou_retirada','em_andamento')) then
        v_taxa := coalesce(
          (v_cfg->>'taxa_cancelamento_apos_deslocamento_centavos')::bigint, 500);
      else
        v_taxa := 0;
      end if;
    end if;
    -- fecha espera aberta sem cobrar alem da taxa (espera so apos CHEGUEI;
    -- se ja retomou, espera ja foi cobrada no preco)
    if exists (select 1 from public.medicao_espera
        where solicitacao_id=p_solicitacao_id and fim_em is null) then
      update public.medicao_espera set fim_em=now(),
        segundos_medidos=greatest(0,
          floor(extract(epoch from (now()-inicio_em)))::integer),
        valor_cobrado_centavos=0, regra_versao=11
       where solicitacao_id=p_solicitacao_id and fim_em is null;
    end if;
    update public.solicitacao set situacao=v_nova, cancelada_em=now(),
      cancelamento_motivo=p_motivo, cancelado_por=v_pessoa,
      taxa_cancelamento_centavos=v_taxa, atualizado_em=now(),
      negociacao_situacao = case when negociacao_ativa
        and negociacao_situacao in ('aguardando_profissional','contraproposta_pendente')
        then 'encerrada_sem_acordo' else negociacao_situacao end
     where id=p_solicitacao_id;
    update public.oferta_despacho set resposta='substituida', respondida_em=now()
     where solicitacao_id=p_solicitacao_id and resposta='pendente';
    update public.negociacao_oferta set situacao='substituida', respondida_em=now()
     where solicitacao_id=p_solicitacao_id and situacao='pendente';
    update public.presenca_profissional set em_servico=false,
      solicitacao_atual_id=null, atualizado_em=now()
     where solicitacao_atual_id=p_solicitacao_id;
    if v_taxa > 0 then
      -- debita o cliente (carteira pode ficar negativa = valor a pagar;
      -- empresa sem carteira: taxa registrada na solicitacao/evento)
      v_cart := public.carteira_da_pessoa_v11(v_sol.solicitado_por);
      if v_cart is not null and v_sol.empresa_id is null then
        perform public.movimentar_interno_v11(v_cart, 'debito', v_taxa,
          'cancelamento', p_solicitacao_id,
          'cancelamento:cliente:' || p_solicitacao_id::text,
          'Taxa de cancelamento apos deslocamento (teste)');
      end if;
      select id into v_cart from public.carteira
       where perfil_profissional_id = v_sol.profissional_id;
      if v_cart is not null then
        perform public.movimentar_interno_v11(v_cart, 'credito', v_taxa,
          'cancelamento', p_solicitacao_id,
          'cancelamento:profissional:' || p_solicitacao_id::text,
          'Compensacao cancelamento apos deslocamento (teste)');
      end if;
    end if;
    insert into public.evento_solicitacao
      (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
    values (p_solicitacao_id, v_nova, 'pessoa', v_pessoa,
      jsonb_build_object('motivo', p_motivo,
        'taxa_cancelamento_centavos', v_taxa, 'versao_rpc','v11'));
    return jsonb_build_object('situacao', v_nova, 'repetida', false,
      'taxa_cancelamento_centavos', v_taxa);
  end if;
  raise exception 'acao_invalida';
end $$;

-- acompanhamento / minhas solicitacoes com campos v11
create or replace function public.acompanhamento_solicitacao(p_solicitacao_id uuid)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_pres public.presenca_profissional%rowtype;
  v_med public.medicao_espera%rowtype; v_eh_prof boolean;
begin
  perform public.despachar_automatico_v11(p_solicitacao_id);
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  v_eh_prof := v_sol.profissional_id is not null
    and v_sol.profissional_id = public.perfil_profissional_atual_id();
  if not (public.eh_admin()
      or v_sol.solicitante_passageiro_id = public.perfil_passageiro_atual_id()
      or v_sol.empresa_id = public.empresa_atual_id()
      or v_eh_prof) then
    raise exception 'sem_permissao'; end if;
  if v_sol.profissional_id is not null then
    select * into v_pres from public.presenca_profissional
      where profissional_id = v_sol.profissional_id;
  end if;
  select * into v_med from public.medicao_espera where solicitacao_id = v_sol.id;
  return jsonb_build_object(
    'solicitacao_id', v_sol.id, 'situacao', v_sol.situacao,
    'tipo', v_sol.tipo, 'veiculo', v_sol.veiculo,
    'modalidade_empresarial', v_sol.modalidade_empresarial,
    'forma_pagamento', v_sol.forma_pagamento, 'ida_volta', v_sol.ida_volta,
    'origem_texto', v_sol.origem_texto, 'destino_texto', v_sol.destino_texto,
    'origem_lat', st_y(v_sol.origem_posicao::geometry),
    'origem_lng', st_x(v_sol.origem_posicao::geometry),
    'destino_lat', st_y(v_sol.destino_posicao::geometry),
    'destino_lng', st_x(v_sol.destino_posicao::geometry),
    'passageiro_lat', v_sol.passageiro_lat,
    'passageiro_lng', v_sol.passageiro_lng,
    'passageiro_precisao_m', v_sol.passageiro_precisao_m,
    'passageiro_posicao_em', v_sol.passageiro_posicao_em,
    'paradas', public.paradas_json_v7(v_sol.id),
    'distancia_rota_m', v_sol.distancia_rota_m,
    'preco_final_centavos', v_sol.preco_final_centavos,
    'preco_referencia_centavos', v_sol.preco_referencia_centavos,
    'valor_profissional_centavos', case when v_eh_prof or public.eh_admin()
      then v_sol.valor_profissional_centavos else null end,
    'negociacao_ativa', v_sol.negociacao_ativa,
    'negociacao_situacao', v_sol.negociacao_situacao,
    'oferta_cliente_centavos', v_sol.oferta_cliente_centavos,
    'preco_acordado_centavos', v_sol.preco_acordado_centavos,
    'negociacao_expira_em', v_sol.negociacao_expira_em,
    'contrapropostas_pendentes', (select count(*)::integer
      from public.negociacao_oferta where solicitacao_id=v_sol.id
        and autor_tipo='profissional' and situacao='pendente'
        and expira_em > now()),
    'espera_tipo', v_sol.espera_tipo,
    'espera_valor_centavos', v_sol.espera_valor_centavos,
    'espera_inicio_em', v_med.inicio_em,
    'espera_minutos_gratis', v_med.minutos_gratis,
    'espera_gratis_ate', case when v_med.inicio_em is null then null
      else v_med.inicio_em + make_interval(mins => coalesce(v_med.minutos_gratis,0)) end,
    'espera_segundos_medidos', v_med.segundos_medidos,
    'taxa_cancelamento_centavos', v_sol.taxa_cancelamento_centavos,
    'desconto_indicacao_centavos', v_sol.desconto_indicacao_centavos,
    'deslocamento_iniciado_em', v_sol.deslocamento_iniciado_em,
    'chegou_em', v_sol.chegou_em, 'concluida_em', v_sol.concluida_em,
    'profissional_nome', (select p.nome from public.perfil_profissional pr
      join public.pessoa p on p.id = pr.pessoa_id where pr.id = v_sol.profissional_id),
    'profissional_placa', (select v.placa from public.veiculo v
      where v.profissional_id = v_sol.profissional_id and v.ativo limit 1),
    'profissional_lat', case when v_pres.posicao is null then null
      else st_y(v_pres.posicao::geometry) end,
    'profissional_lng', case when v_pres.posicao is null then null
      else st_x(v_pres.posicao::geometry) end,
    'profissional_precisao_m', v_pres.precisao_m,
    'profissional_posicao_em', v_pres.atualizado_em,
    'distancia_profissional_retirada_m', case when v_pres.posicao is null then null
      else round(st_distance(v_pres.posicao, v_sol.origem_posicao))::integer end);
end $$;

create or replace function public.minhas_solicitacoes()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_pass uuid := public.perfil_passageiro_atual_id();
  v_prof uuid := public.perfil_profissional_atual_id();
  v_empresa uuid := public.empresa_atual_id(); v jsonb;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'solicitacao_id',s.id,'tipo',s.tipo,'veiculo',s.veiculo,
      'modalidade_empresarial',s.modalidade_empresarial,
      'origem_texto',s.origem_texto,'destino_texto',s.destino_texto,
      'distancia_rota_m',s.distancia_rota_m,
      'preco_final_centavos',s.preco_final_centavos,
      'situacao',s.situacao,'forma_pagamento',s.forma_pagamento,
      'ida_volta',s.ida_volta,'criada_em',s.criada_em,
      'concluida_em',s.concluida_em,
      'negociacao_ativa',s.negociacao_ativa,
      'negociacao_situacao',s.negociacao_situacao,
      'oferta_cliente_centavos',s.oferta_cliente_centavos,
      'espera_tipo',s.espera_tipo,
      'espera_valor_centavos',s.espera_valor_centavos,
      'taxa_cancelamento_centavos',s.taxa_cancelamento_centavos,
      'sou_profissional',s.profissional_id is not null and s.profissional_id=v_prof)
      order by s.criada_em desc),'[]'::jsonb) into v
  from (select * from public.solicitacao
        where (v_pass is not null and solicitante_passageiro_id=v_pass)
           or (v_empresa is not null and empresa_id=v_empresa)
           or (v_prof is not null and profissional_id=v_prof)
        order by criada_em desc limit 50) s;
  return jsonb_build_object('solicitacoes',v);
end $$;

-- ================= repasse segunda-feira + antecipado =================
create or replace function public.proxima_segunda_v11(p_data date default null)
returns date language sql stable security definer
set search_path = public, pg_temp as $$
  select case when extract(isodow from d)::integer = 1 then d
              else d + (8 - extract(isodow from d)::integer) end
  from (select coalesce(p_data,
    (now() at time zone 'America/Sao_Paulo')::date) as d) s
$$;

create or replace function public.minha_carteira_resumo()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_cart public.carteira%rowtype; v_reservado bigint; v_cred bigint; v_deb bigint;
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  select * into v_cart from public.carteira where perfil_profissional_id = v_prof;
  if not found then raise exception 'carteira_nao_encontrada'; end if;
  select coalesce(sum(valor_centavos),0) into v_reservado
    from public.solicitacao_resgate
   where profissional_id = v_prof and situacao in ('solicitada','aprovada');
  select coalesce(sum(valor_centavos) filter (where tipo in ('credito','estorno')),0),
         coalesce(sum(valor_centavos) filter (where tipo='debito'),0)
    into v_cred, v_deb
    from public.movimentacao_financeira where carteira_id = v_cart.id;
  return jsonb_build_object('carteira_id', v_cart.id,
    'saldo_centavos', v_cart.saldo_centavos,
    'pendente_resgate_centavos', v_reservado,
    'disponivel_centavos', greatest(v_cart.saldo_centavos - v_reservado, 0),
    'total_creditos_centavos', v_cred, 'total_debitos_centavos', v_deb,
    'repasse_semanal_dia', 'segunda-feira',
    'proximo_repasse_em', public.proxima_segunda_v11(),
    'resgate_antecipado_disponivel', true,
    'repasse_semanal_observacao',
      'Repasse semanal na segunda-feira; resgate antecipado disponivel pela carteira.');
end $$;

create or replace function public.solicitar_resgate(
  p_valor_centavos bigint, p_chave_idempotencia text)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_cart public.carteira%rowtype; v_exist public.solicitacao_resgate%rowtype;
  v_reservado bigint; v_id uuid;
  v_tipo text := case when extract(isodow from
      (now() at time zone 'America/Sao_Paulo')::date)::integer = 1
    then 'semanal_segunda' else 'antecipado' end;
begin
  if auth.uid() is null or v_prof is null then
    raise exception 'perfil_profissional_necessario'; end if;
  if p_valor_centavos is null or p_valor_centavos <= 0 then
    raise exception 'valor_positivo_obrigatorio'; end if;
  if length(trim(coalesce(p_chave_idempotencia,''))) = 0 then
    raise exception 'chave_idempotencia_obrigatoria'; end if;
  select * into v_exist from public.solicitacao_resgate
   where profissional_id = v_prof and chave_idempotencia = p_chave_idempotencia;
  if found then
    if v_exist.valor_centavos <> p_valor_centavos then
      raise exception 'idempotencia_conteudo_diferente'; end if;
    return jsonb_build_object('resgate_id', v_exist.id,
      'valor_centavos', v_exist.valor_centavos, 'situacao', v_exist.situacao,
      'tipo_resgate', v_exist.tipo_resgate,
      'proximo_repasse_em', public.proxima_segunda_v11(), 'repetida', true);
  end if;
  select * into v_cart from public.carteira
   where perfil_profissional_id = v_prof for update;
  if not found then raise exception 'carteira_nao_encontrada'; end if;
  select coalesce(sum(valor_centavos),0) into v_reservado
    from public.solicitacao_resgate
   where profissional_id = v_prof and situacao in ('solicitada','aprovada');
  if p_valor_centavos > v_cart.saldo_centavos - v_reservado then
    raise exception 'saldo_disponivel_insuficiente'; end if;
  insert into public.solicitacao_resgate
    (profissional_id, carteira_id, valor_centavos, chave_idempotencia, tipo_resgate)
  values (v_prof, v_cart.id, p_valor_centavos, p_chave_idempotencia, v_tipo)
  returning id into v_id;
  insert into public.auditoria (ator_tipo, ator_id, acao, entidade,
    entidade_id, resumo_depois, origem)
  values ('sistema', public.pessoa_atual_id(), 'solicitar_resgate',
    'solicitacao_resgate', v_id,
    jsonb_build_object('valor_centavos', p_valor_centavos,
      'profissional_id', v_prof, 'tipo_resgate', v_tipo), 'funcao_servidor');
  return jsonb_build_object('resgate_id', v_id,
    'valor_centavos', p_valor_centavos, 'situacao', 'solicitada',
    'tipo_resgate', v_tipo,
    'proximo_repasse_em', public.proxima_segunda_v11(), 'repetida', false);
end $$;

-- gera repasses semanais (segunda) ja aprovados p/ pagamento do admin;
-- p_simulacao=true permite testar fora da segunda (somente admin/teste).
create or replace function public.admin_gerar_repasses_semanais(
  p_simulacao boolean default false)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid := public.admin_atual_id_v11();
  v_hoje date := (now() at time zone 'America/Sao_Paulo')::date;
  v_segunda date := public.proxima_segunda_v11();
  v_prof record; v_id uuid; v_gerados jsonb := '[]'::jsonb; v_disp bigint;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if extract(isodow from v_hoje)::integer <> 1
     and not coalesce(p_simulacao,false) then
    raise exception 'repasse_semanal_somente_segunda_feira';
  end if;
  for v_prof in
    select pp.id as profissional_id, c.id as carteira_id, c.saldo_centavos,
      coalesce((select sum(r.valor_centavos) from public.solicitacao_resgate r
        where r.profissional_id = pp.id
          and r.situacao in ('solicitada','aprovada')),0) as reservado
    from public.perfil_profissional pp
    join public.carteira c on c.perfil_profissional_id = pp.id
    where pp.situacao_aprovacao = 'aprovado'
  loop
    v_disp := v_prof.saldo_centavos - v_prof.reservado;
    if v_disp > 0 then
      insert into public.solicitacao_resgate (profissional_id, carteira_id,
        valor_centavos, situacao, chave_idempotencia, tipo_resgate,
        aprovado_por, aprovado_em, observacao)
      values (v_prof.profissional_id, v_prof.carteira_id, v_disp, 'aprovada',
        'repasse-semanal:' || v_prof.profissional_id::text || ':' || v_segunda::text,
        'semanal_segunda', v_admin, now(),
        case when coalesce(p_simulacao,false)
             then 'Simulacao de repasse semanal (teste)'
             else 'Repasse semanal segunda-feira' end)
      on conflict (profissional_id, chave_idempotencia) do nothing
      returning id into v_id;
      if v_id is not null then
        v_gerados := v_gerados || jsonb_build_object('resgate_id', v_id,
          'profissional_id', v_prof.profissional_id,
          'valor_centavos', v_disp);
      end if;
    end if;
  end loop;
  insert into public.auditoria (ator_tipo, ator_id, acao, entidade,
    resumo_depois, origem)
  values ('admin', v_admin, 'gerar_repasses_semanais', 'solicitacao_resgate',
    jsonb_build_object('segunda', v_segunda, 'simulacao',
      coalesce(p_simulacao,false), 'gerados', v_gerados), 'funcao_servidor');
  return jsonb_build_object('segunda_feira', v_segunda,
    'simulacao', coalesce(p_simulacao,false), 'gerados', v_gerados);
end $$;

-- ================= Pix homologacao / simulacao (sem dinheiro real) =================
create or replace function public.estado_pix_homologacao()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  return coalesce(public.config_atual_v11('pix'),'{}'::jsonb)
    || jsonb_build_object('dinheiro_real', false,
      'credenciais_configuradas', false);
end $$;

create or replace function public.admin_configurar_pix_homologacao(
  p_provedor text default null, p_simulacao_ativa boolean default true)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_admin uuid := public.admin_atual_id_v11();
  v_atual public.configuracao_sistema%rowtype; v_valor jsonb;
  v_nova integer; v_id uuid;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:pix'));
  select * into v_atual from public.configuracao_sistema
    where chave='pix' and vigente_desde <= now() order by versao desc limit 1;
  -- ambiente travado em homologacao; nenhuma credencial e aceita aqui
  v_valor := jsonb_build_object('ambiente','homologacao',
    'simulacao_ativa', coalesce(p_simulacao_ativa,true),
    'provedor', nullif(trim(coalesce(p_provedor,'')),''),
    'credenciais_configuradas', false, 'dinheiro_real', false,
    'observacao', 'Somente homologacao/simulacao ate contratacao por Carlos.');
  select coalesce(max(versao),0)+1 into v_nova
    from public.configuracao_sistema where chave='pix';
  insert into public.configuracao_sistema (chave,versao,valor,vigente_desde,criado_por,motivo)
  values ('pix',v_nova,v_valor,now(),v_admin,'126 v11: Pix homologacao pelo administrador')
  returning id into v_id;
  insert into public.auditoria (ator_tipo,ator_id,acao,entidade,entidade_id,
    resumo_antes,resumo_depois,origem)
  values ('admin',v_admin,'configurar_pix_homologacao','configuracao_sistema',
    v_id, v_atual.valor, v_valor, 'funcao_servidor');
  return v_valor || jsonb_build_object('versao', v_nova);
end $$;

create or replace function public.criar_cobranca_pix_simulada(
  p_solicitacao_id uuid, p_chave_idempotencia text)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_exist public.pix_transacao%rowtype;
  v_id uuid; v_txid text; v_cfg jsonb := public.config_atual_v11('pix');
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  if length(trim(coalesce(p_chave_idempotencia,''))) = 0 then
    raise exception 'chave_idempotencia_obrigatoria'; end if;
  if not coalesce((v_cfg->>'simulacao_ativa')::boolean,false) then
    raise exception 'pix_simulacao_inativa'; end if;
  select * into v_exist from public.pix_transacao
   where tipo='cobranca_cliente' and chave_idempotencia=p_chave_idempotencia;
  if found then
    return jsonb_build_object('pix_transacao_id', v_exist.id,
      'solicitacao_id', v_exist.solicitacao_id,
      'valor_centavos', v_exist.valor_centavos, 'ambiente', 'homologacao',
      'situacao', v_exist.situacao, 'txid', v_exist.txid,
      'copia_cola_simulado', v_exist.copia_cola_simulado,
      'dinheiro_real', false, 'repetida', true);
  end if;
  select * into v_sol from public.solicitacao where id=p_solicitacao_id;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if v_sol.solicitado_por <> public.pessoa_atual_id() and not public.eh_admin() then
    raise exception 'sem_permissao'; end if;
  if v_sol.situacao in ('cancelada_solicitante','cancelada_profissional',
                        'expirada_sem_aceite') then
    raise exception 'solicitacao_cancelada'; end if;
  v_txid := 'SIMULACAO' || upper(substr(replace(gen_random_uuid()::text,'-',''),1,20));
  insert into public.pix_transacao (tipo, solicitacao_id, valor_centavos,
    ambiente, provedor, txid, copia_cola_simulado, chave_idempotencia)
  values ('cobranca_cliente', p_solicitacao_id, v_sol.preco_final_centavos,
    'homologacao', v_cfg->>'provedor', v_txid,
    'SIMULACAO-HOMOLOGACAO-NAO-PAGAR:' || v_txid || ':'
      || v_sol.preco_final_centavos::text,
    p_chave_idempotencia)
  returning id into v_id;
  return jsonb_build_object('pix_transacao_id', v_id,
    'solicitacao_id', p_solicitacao_id,
    'valor_centavos', v_sol.preco_final_centavos, 'ambiente', 'homologacao',
    'situacao', 'criada_simulada', 'txid', v_txid,
    'copia_cola_simulado', 'SIMULACAO-HOMOLOGACAO-NAO-PAGAR:' || v_txid
      || ':' || v_sol.preco_final_centavos::text,
    'dinheiro_real', false, 'repetida', false);
end $$;

create or replace function public.simular_confirmacao_pix(
  p_pix_transacao_id uuid, p_aprovado boolean default true)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_tx public.pix_transacao%rowtype; v_nova text; v_ind jsonb;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  select * into v_tx from public.pix_transacao
   where id=p_pix_transacao_id for update;
  if not found then raise exception 'pix_transacao_nao_encontrada'; end if;
  v_nova := case when coalesce(p_aprovado,true)
                 then 'paga_simulada' else 'recusada_simulada' end;
  if v_tx.situacao = v_nova then
    return jsonb_build_object('pix_transacao_id', v_tx.id,
      'situacao', v_nova, 'dinheiro_real', false, 'repetida', true);
  end if;
  if v_tx.situacao <> 'criada_simulada' then
    raise exception 'pix_transacao_nao_pendente'; end if;
  update public.pix_transacao set situacao=v_nova,
    confirmada_em = case when v_nova='paga_simulada' then now() end
   where id=p_pix_transacao_id;
  if v_nova='paga_simulada' and v_tx.solicitacao_id is not null then
    update public.solicitacao set pagamento_confirmado_em =
      coalesce(pagamento_confirmado_em, now()), atualizado_em=now()
     where id=v_tx.solicitacao_id;
    v_ind := public.processar_indicacao_v11(v_tx.solicitacao_id);
  end if;
  insert into public.auditoria (ator_tipo, ator_id, acao, entidade, entidade_id,
    resumo_depois, origem)
  values ('admin', public.admin_atual_id_v11(), 'simular_confirmacao_pix',
    'pix_transacao', p_pix_transacao_id,
    jsonb_build_object('situacao', v_nova, 'dinheiro_real', false),
    'funcao_servidor');
  return jsonb_build_object('pix_transacao_id', p_pix_transacao_id,
    'situacao', v_nova, 'dinheiro_real', false, 'indicacao', v_ind,
    'repetida', false);
end $$;

create or replace function public.admin_listar_fila_push(
  p_limite integer default 50)
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v jsonb;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('fila_id', id, 'tipo', tipo,
      'situacao', situacao, 'payload', payload, 'criado_em', criado_em)
      order by criado_em desc), '[]'::jsonb) into v
  from (select * from public.fila_notificacao_push
        order by criado_em desc
        limit least(greatest(coalesce(p_limite,50),1),200)) f;
  return jsonb_build_object('fila_push', v, 'push_ativo', false,
    'observacao', 'Envio FCM depende do Firebase de Carlos; fila apenas preparada.');
end $$;

-- ================= permissoes =================
revoke all on function public.config_atual_v11(text) from public, anon, authenticated;
revoke all on function public.admin_atual_id_v11() from public, anon, authenticated;
revoke all on function public.enfileirar_push_v11(uuid,text,jsonb) from public, anon, authenticated;
revoke all on function public.movimentar_interno_v11(uuid,text,bigint,text,uuid,text,text) from public, anon, authenticated;
revoke all on function public.carteira_da_pessoa_v11(uuid) from public, anon, authenticated;
revoke all on function public.empresa_concluidos_v11(uuid) from public, anon, authenticated;
revoke all on function public.profissional_elegivel_v11(uuid,uuid,boolean) from public, anon, authenticated;
revoke all on function public.despachar_automatico_v11(uuid) from public, anon, authenticated;
revoke all on function public.despachar_pendentes_profissional_v11(uuid) from public, anon, authenticated;
revoke all on function public.aceitar_profissional_v11(uuid,uuid,bigint) from public, anon, authenticated;
revoke all on function public.valores_rapidos_negociacao_v11(bigint,bigint) from public, anon, authenticated;
revoke all on function public.processar_indicacao_v11(uuid) from public, anon, authenticated;
revoke all on function public.aplicar_desconto_indicacao_v11(uuid) from public, anon, authenticated;
revoke all on function public.minutos_gratis_espera_v11(text) from public, anon, authenticated;
revoke all on function public.fechar_espera_v11(uuid,timestamptz) from public, anon, authenticated;
revoke all on function public.proxima_segunda_v11(date) from public, anon, authenticated;
revoke all on function public.calcular_preco_v10_em(text,text,text,integer,integer,timestamptz,boolean,boolean,boolean,double precision,double precision,integer,integer) from public, anon, authenticated;

revoke all on function public.prever_preco_v11(text,text,text,integer,boolean,double precision,double precision) from public, anon;
revoke all on function public.estado_despacho() from public, anon;
revoke all on function public.atualizar_config_despacho(jsonb) from public, anon;
revoke all on function public.estado_fidelidade_empresarial() from public, anon;
revoke all on function public.atualizar_config_fidelidade_empresarial(jsonb) from public, anon;
revoke all on function public.atualizar_config_espera_cancelamento(jsonb) from public, anon;
revoke all on function public.estado_regras_v11() from public, anon;
revoke all on function public.definir_preferencia_servico(text) from public, anon;
revoke all on function public.meu_estado_v11() from public, anon;
revoke all on function public.despachar_automatico_solicitacao(uuid) from public, anon;
revoke all on function public.contrapropor_negociacao(uuid,bigint,text) from public, anon;
revoke all on function public.listar_contrapropostas(uuid) from public, anon;
revoke all on function public.aceitar_contraproposta(uuid,text) from public, anon;
revoke all on function public.recusar_contraproposta(uuid) from public, anon;
revoke all on function public.encerrar_negociacao(uuid) from public, anon;
revoke all on function public.criar_solicitacao_v11(text,text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,integer,boolean,jsonb,double precision,double precision,integer,bigint,text) from public, anon;
revoke all on function public.criar_solicitacao_empresa_v11(text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,boolean,jsonb,uuid,text) from public, anon;
revoke all on function public.iniciar_deslocamento(uuid) from public, anon;
revoke all on function public.retomar_apos_espera(uuid) from public, anon;
revoke all on function public.admin_gerar_repasses_semanais(boolean) from public, anon;
revoke all on function public.estado_pix_homologacao() from public, anon;
revoke all on function public.admin_configurar_pix_homologacao(text,boolean) from public, anon;
revoke all on function public.criar_cobranca_pix_simulada(uuid,text) from public, anon;
revoke all on function public.simular_confirmacao_pix(uuid,boolean) from public, anon;
revoke all on function public.admin_listar_fila_push(integer) from public, anon;

grant execute on function public.prever_preco_v11(text,text,text,integer,boolean,double precision,double precision) to authenticated;
grant execute on function public.estado_despacho() to authenticated;
grant execute on function public.atualizar_config_despacho(jsonb) to authenticated;
grant execute on function public.estado_fidelidade_empresarial() to authenticated;
grant execute on function public.atualizar_config_fidelidade_empresarial(jsonb) to authenticated;
grant execute on function public.atualizar_config_espera_cancelamento(jsonb) to authenticated;
grant execute on function public.estado_regras_v11() to authenticated;
grant execute on function public.definir_preferencia_servico(text) to authenticated;
grant execute on function public.meu_estado_v11() to authenticated;
grant execute on function public.despachar_automatico_solicitacao(uuid) to authenticated;
grant execute on function public.contrapropor_negociacao(uuid,bigint,text) to authenticated;
grant execute on function public.listar_contrapropostas(uuid) to authenticated;
grant execute on function public.aceitar_contraproposta(uuid,text) to authenticated;
grant execute on function public.recusar_contraproposta(uuid) to authenticated;
grant execute on function public.encerrar_negociacao(uuid) to authenticated;
grant execute on function public.criar_solicitacao_v11(text,text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,integer,boolean,jsonb,double precision,double precision,integer,bigint,text) to authenticated;
grant execute on function public.criar_solicitacao_empresa_v11(text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,boolean,jsonb,uuid,text) to authenticated;
grant execute on function public.iniciar_deslocamento(uuid) to authenticated;
grant execute on function public.retomar_apos_espera(uuid) to authenticated;
grant execute on function public.admin_gerar_repasses_semanais(boolean) to authenticated;
grant execute on function public.estado_pix_homologacao() to authenticated;
grant execute on function public.admin_configurar_pix_homologacao(text,boolean) to authenticated;
grant execute on function public.criar_cobranca_pix_simulada(uuid,text) to authenticated;
grant execute on function public.simular_confirmacao_pix(uuid,boolean) to authenticated;
grant execute on function public.admin_listar_fila_push(integer) to authenticated;
-- assinaturas v10 substituidas: grants preservados, reaplicar por seguranca
revoke all on function public.responder_oferta(uuid,boolean) from public, anon;
revoke all on function public.listar_ofertas_profissional() from public, anon;
revoke all on function public.acompanhamento_solicitacao(uuid) from public, anon;
revoke all on function public.registrar_cheguei(uuid,double precision,double precision,integer) from public, anon;
revoke all on function public.transicao_solicitacao(uuid,text,text) from public, anon;
revoke all on function public.definir_online_profissional(boolean) from public, anon;
revoke all on function public.atualizar_localizacao_profissional(double precision,double precision,integer,numeric,numeric,timestamptz) from public, anon;
revoke all on function public.minha_indicacao() from public, anon;
revoke all on function public.registrar_indicacao(text) from public, anon;
revoke all on function public.minha_carteira_resumo() from public, anon;
revoke all on function public.solicitar_resgate(bigint,text) from public, anon;
revoke all on function public.minhas_solicitacoes() from public, anon;
revoke all on function public.prever_preco_v10(text,text,text,integer,boolean,double precision,double precision) from public, anon;
revoke all on function public.atualizar_config_dinamica(jsonb) from public, anon;
grant execute on function public.responder_oferta(uuid,boolean) to authenticated;
grant execute on function public.listar_ofertas_profissional() to authenticated;
grant execute on function public.acompanhamento_solicitacao(uuid) to authenticated;
grant execute on function public.registrar_cheguei(uuid,double precision,double precision,integer) to authenticated;
grant execute on function public.transicao_solicitacao(uuid,text,text) to authenticated;
grant execute on function public.definir_online_profissional(boolean) to authenticated;
grant execute on function public.atualizar_localizacao_profissional(double precision,double precision,integer,numeric,numeric,timestamptz) to authenticated;
grant execute on function public.minha_indicacao() to authenticated;
grant execute on function public.registrar_indicacao(text) to authenticated;
grant execute on function public.minha_carteira_resumo() to authenticated;
grant execute on function public.solicitar_resgate(bigint,text) to authenticated;
grant execute on function public.minhas_solicitacoes() to authenticated;
grant execute on function public.prever_preco_v10(text,text,text,integer,boolean,double precision,double precision) to authenticated;
grant execute on function public.atualizar_config_dinamica(jsonb) to authenticated;

-- vigencia igual a anterior com versao maior nao e retroativa (duas
-- atualizacoes do admin na mesma transacao/segundo nao podem colidir)
create or replace function public.validar_nova_configuracao()
returns trigger language plpgsql security definer
set search_path = public, pg_temp as $$
declare maior_versao integer; maior_vigencia timestamptz;
begin
  if current_user not in ('postgres','service_role','supabase_admin') then
    raise exception 'configuracao somente por funcao de servidor do administrador'
      using errcode = '42501';
  end if;
  if exists (select 1 from public.configuracao_sistema
              where chave = new.chave and versao = new.versao) then
    return new;
  end if;
  select max(versao), max(vigente_desde) into maior_versao, maior_vigencia
    from public.configuracao_sistema where chave = new.chave;
  if maior_versao is not null and new.versao <= maior_versao then
    raise exception 'versao de configuracao deve ser maior que a atual'
      using errcode = '23514';
  end if;
  if maior_vigencia is not null and new.vigente_desde < maior_vigencia then
    raise exception 'vigencia de configuracao nao pode ser retroativa'
      using errcode = '23514';
  end if;
  if new.vigente_desde < now() - interval '5 minutes' then
    raise exception 'vigencia de configuracao nao pode nascer no passado'
      using errcode = '23514';
  end if;
  if maior_versao is not null and new.criado_por is null then
    raise exception 'nova versao de configuracao exige administrador'
      using errcode = '23514';
  end if;
  return new;
end $$;
revoke all on function public.validar_nova_configuracao() from public, anon, authenticated;

commit;
