-- 116: Funcoes de servidor (RPC security definer) - primeira leva
-- Regras: FUNCOES_SERVIDOR.md. auth.uid() obrigatorio; preco/saldo/papel
-- nunca vem do app; transacao + trava + idempotencia + evento/auditoria.
-- Somente teste. Nenhum segredo neste arquivo.
begin;

alter table public.solicitacao add column if not exists chave_idempotencia text;
create unique index if not exists solicitacao_idempotencia_idx
  on public.solicitacao (solicitado_por, chave_idempotencia)
  where chave_idempotencia is not null;

-- ---------- cadastro passageiro ----------
create or replace function public.criar_perfil_passageiro(p_nome text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid(); v_email text := lower(coalesce(auth.jwt()->>'email',''));
  v_pessoa uuid; v_perfil uuid;
begin
  if v_uid is null or v_email = '' then raise exception 'nao_autenticado'; end if;
  if length(trim(coalesce(p_nome,''))) = 0 then raise exception 'nome_obrigatorio'; end if;
  select id into v_pessoa from public.pessoa where auth_user_id = v_uid;
  if v_pessoa is null then
    insert into public.pessoa (auth_user_id, nome) values (v_uid, trim(p_nome)) returning id into v_pessoa;
  end if;
  select id into v_perfil from public.perfil_passageiro where pessoa_id = v_pessoa;
  if v_perfil is null then
    insert into public.perfil_passageiro (pessoa_id, email_login) values (v_pessoa, v_email) returning id into v_perfil;
    insert into public.carteira (perfil_passageiro_id, tipo) values (v_perfil, 'passageiro')
      on conflict (perfil_passageiro_id) do nothing;
  end if;
  return jsonb_build_object('perfil_passageiro_id', v_perfil);
end $$;

-- ---------- cadastro profissional (nasce em_analise, sem autoaprovacao) ----------
create or replace function public.criar_perfil_profissional(p_nome text, p_whatsapp text, p_categoria text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_uid uuid := auth.uid(); v_pessoa uuid; v_perfil uuid;
begin
  if v_uid is null then raise exception 'nao_autenticado'; end if;
  if length(trim(coalesce(p_nome,''))) = 0 then raise exception 'nome_obrigatorio'; end if;
  if p_categoria not in ('motoboy','motorista') then raise exception 'categoria_invalida'; end if;
  if length(regexp_replace(coalesce(p_whatsapp,''), '\D', '', 'g')) < 10 then raise exception 'whatsapp_invalido'; end if;
  select id into v_pessoa from public.pessoa where auth_user_id = v_uid;
  if v_pessoa is null then
    insert into public.pessoa (auth_user_id, nome) values (v_uid, trim(p_nome)) returning id into v_pessoa;
  end if;
  select id into v_perfil from public.perfil_profissional where pessoa_id = v_pessoa;
  if v_perfil is null then
    insert into public.perfil_profissional (pessoa_id, whatsapp_login, categoria)
      values (v_pessoa, regexp_replace(p_whatsapp,'\D','','g'), p_categoria) returning id into v_perfil;
    insert into public.carteira (perfil_profissional_id, tipo) values (v_perfil, 'profissional')
      on conflict (perfil_profissional_id) do nothing;
  end if;
  return jsonb_build_object('perfil_profissional_id', v_perfil, 'situacao_aprovacao',
    (select situacao_aprovacao from public.perfil_profissional where id = v_perfil));
end $$;

-- ---------- preco no servidor ----------
create or replace function public.calcular_preco(p_tipo text, p_veiculo text, p_modalidade text,
  p_distancia_m integer, p_pedidos_concluidos integer)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare t jsonb; d jsonb; f jsonb; v_km numeric; v_cent_km bigint; v_minimo bigint;
  v_base bigint; v_din numeric := 0; v_hora time; v_desc_pct numeric := 0; v_desc bigint; v_final bigint; v_versao integer;
begin
  select valor, versao into t, v_versao from public.configuracao_sistema
    where chave='tarifas' and vigente_desde <= now() order by versao desc limit 1;
  select valor into d from public.configuracao_sistema
    where chave='dinamica' and vigente_desde <= now() order by versao desc limit 1;
  select valor into f from public.configuracao_sistema
    where chave='fidelidade' and vigente_desde <= now() order by versao desc limit 1;
  if t is null or p_distancia_m is null or p_distancia_m < 0 then raise exception 'config_ou_distancia_invalida'; end if;
  v_km := p_distancia_m / 1000.0;
  if p_tipo = 'corrida' then
    v_cent_km := (t->>('corrida_'||p_veiculo||'_centavos_km'))::bigint;
    v_minimo := coalesce((t->>('corrida_'||p_veiculo||'_minimo_centavos'))::bigint, 0);
  elsif p_tipo = 'entrega_pf' then
    v_cent_km := (t->>('entrega_pf_'||p_veiculo||'_centavos_km'))::bigint;
    v_minimo := (t->>('entrega_pf_'||p_veiculo||'_minimo_centavos'))::bigint;
  elsif p_tipo = 'entrega_empresarial' then
    if p_modalidade not in ('economica','normal','urgente') then raise exception 'modalidade_invalida'; end if;
    v_cent_km := (t->'empresarial'->p_modalidade->>(p_veiculo||'_centavos_km'))::bigint;
    v_minimo := (t->'empresarial'->>'minimo_centavos')::bigint;
  else raise exception 'tipo_invalido'; end if;
  if v_cent_km is null then raise exception 'tarifa_nao_encontrada'; end if;
  v_base := greatest(round(v_km * v_cent_km)::bigint, v_minimo);
  -- dinamica vigente: pico +10% (chuva manual sem painel = nao aplicada), teto 25%
  v_hora := (now() at time zone 'America/Sao_Paulo')::time;
  if (v_hora >= '07:00' and v_hora < '09:00') or (v_hora >= '17:00' and v_hora < '20:00') then
    v_din := least((d->'vigente'->>'pico_percentual')::numeric, (d->'vigente'->>'teto_percentual')::numeric);
  end if;
  -- fidelidade PF aplicada; empresarial somente contagem (desconto 0)
  if p_tipo <> 'entrega_empresarial' and (f->'pf'->>'desconto_ativo')::boolean then
    v_desc_pct := case when coalesce(p_pedidos_concluidos,0) >= 20 then 10
                       when coalesce(p_pedidos_concluidos,0) >= 10 then 7
                       when coalesce(p_pedidos_concluidos,0) >= 5 then 5 else 0 end;
  end if;
  v_desc := round(v_base * v_desc_pct / 100)::bigint;
  v_final := round((v_base - v_desc) * (1 + v_din/100))::bigint;
  return jsonb_build_object('preco_final_centavos', v_final, 'dinamica_percentual', v_din,
    'fidelidade_desconto_centavos', v_desc, 'regra_tarifaria_versao', v_versao);
end $$;

-- ---------- criar solicitacao ----------
create or replace function public.criar_solicitacao(
  p_tipo text, p_veiculo text, p_modalidade text,
  p_origem_texto text, p_destino_texto text,
  p_origem_lat double precision, p_origem_lng double precision,
  p_destino_lat double precision, p_destino_lng double precision,
  p_distancia_rota_m integer, p_chave_idempotencia text,
  p_objeto_descricao text default null, p_objeto_peso_g integer default null,
  p_passageiros_qtd integer default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_pessoa uuid := public.pessoa_atual_id(); v_perfil uuid := public.perfil_passageiro_atual_id();
  v_preco jsonb; v_id uuid; v_exist uuid; v_concluidos integer;
begin
  if v_pessoa is null or v_perfil is null then raise exception 'perfil_passageiro_necessario'; end if;
  if p_veiculo not in ('moto','carro') then raise exception 'veiculo_invalido'; end if;
  if p_tipo = 'corrida' and p_veiculo = 'moto' and coalesce(p_passageiros_qtd,1) > 1 then
    raise exception 'moto_um_passageiro'; end if;
  if p_objeto_peso_g is not null and p_objeto_peso_g > 20000 then raise exception 'peso_acima_limite'; end if;
  if p_origem_lat not between -90 and 90 or p_destino_lat not between -90 and 90
     or p_origem_lng not between -180 and 180 or p_destino_lng not between -180 and 180 then
    raise exception 'coordenada_invalida'; end if;
  if p_chave_idempotencia is not null then
    select id into v_exist from public.solicitacao
      where solicitado_por = v_pessoa and chave_idempotencia = p_chave_idempotencia;
    if v_exist is not null then
      return (select jsonb_build_object('solicitacao_id', id, 'preco_final_centavos', preco_final_centavos,
        'situacao', situacao, 'repetida', true) from public.solicitacao where id = v_exist);
    end if;
  end if;
  select pedidos_concluidos into v_concluidos from public.perfil_passageiro where id = v_perfil;
  v_preco := public.calcular_preco(p_tipo, p_veiculo, p_modalidade, p_distancia_rota_m, v_concluidos);
  insert into public.solicitacao (tipo, veiculo, modalidade_empresarial,
    solicitante_passageiro_id, solicitado_por, origem_texto, destino_texto,
    origem_posicao, destino_posicao, distancia_rota_m, preco_final_centavos,
    regra_tarifaria_versao, fidelidade_desconto_centavos, dinamica_percentual,
    deslocamento_motivo_zero, forma_pagamento, objeto_descricao, objeto_peso_g,
    passageiros_qtd, chave_idempotencia)
  values (p_tipo, p_veiculo, case when p_tipo='entrega_empresarial' then p_modalidade end,
    v_perfil, v_pessoa, p_origem_texto, p_destino_texto,
    st_setsrid(st_makepoint(p_origem_lng, p_origem_lat),4326)::geography,
    st_setsrid(st_makepoint(p_destino_lng, p_destino_lat),4326)::geography,
    p_distancia_rota_m, (v_preco->>'preco_final_centavos')::bigint,
    (v_preco->>'regra_tarifaria_versao')::integer, (v_preco->>'fidelidade_desconto_centavos')::bigint,
    (v_preco->>'dinamica_percentual')::numeric, 'sem_posicao_profissional',
    'individual', p_objeto_descricao, p_objeto_peso_g, p_passageiros_qtd, p_chave_idempotencia)
  returning id into v_id;
  insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id)
    values (v_id, 'criada', 'pessoa', v_pessoa);
  return jsonb_build_object('solicitacao_id', v_id,
    'preco_final_centavos', (v_preco->>'preco_final_centavos')::bigint, 'situacao', 'criada');
end $$;

-- ---------- despachar oferta (admin, teste: raio/validade pendentes) ----------
create or replace function public.despachar_oferta(p_solicitacao_id uuid, p_profissional_id uuid, p_validade_s integer)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_dist integer; v_id uuid;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if p_validade_s is null or p_validade_s <= 0 then raise exception 'validade_obrigatoria_decisao_pendente'; end if;
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found or v_sol.situacao not in ('criada','ofertada') then raise exception 'solicitacao_nao_ofertavel'; end if;
  if not exists (select 1 from public.perfil_profissional
      where id = p_profissional_id and situacao_aprovacao='aprovado' and online) then
    raise exception 'profissional_nao_elegivel'; end if;
  select coalesce(round(st_distance(pr.posicao, v_sol.origem_posicao))::integer, 0) into v_dist
    from public.presenca_profissional pr where pr.profissional_id = p_profissional_id;
  insert into public.oferta_despacho (solicitacao_id, profissional_id, distancia_retirada_m, expira_em)
    values (p_solicitacao_id, p_profissional_id, coalesce(v_dist,0), now() + make_interval(secs => p_validade_s))
    returning id into v_id;
  update public.solicitacao set situacao='ofertada', oferta_expira_em = now() + make_interval(secs => p_validade_s)
    where id = p_solicitacao_id;
  insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, detalhe)
    values (p_solicitacao_id, 'ofertada', 'admin', jsonb_build_object('oferta_id', v_id));
  return jsonb_build_object('oferta_id', v_id, 'distancia_retirada_m', coalesce(v_dist,0));
end $$;

-- ---------- aceitar / recusar oferta ----------
create or replace function public.responder_oferta(p_oferta_id uuid, p_aceitar boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id(); v_of public.oferta_despacho%rowtype;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  select * into v_of from public.oferta_despacho where id = p_oferta_id for update;
  if not found or v_of.profissional_id <> v_prof then raise exception 'oferta_nao_encontrada'; end if;
  if v_of.resposta <> 'pendente' or v_of.expira_em <= now() then raise exception 'oferta_nao_pendente'; end if;
  perform 1 from public.solicitacao where id = v_of.solicitacao_id for update;
  if not p_aceitar then
    update public.oferta_despacho set resposta='recusada', respondida_em=now() where id = p_oferta_id;
    insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id)
      values (v_of.solicitacao_id, 'oferta_recusada_sem_punicao', 'pessoa', public.pessoa_atual_id());
    return jsonb_build_object('resposta','recusada');
  end if;
  if exists (select 1 from public.solicitacao where id=v_of.solicitacao_id and situacao not in ('criada','ofertada')) then
    raise exception 'solicitacao_indisponivel'; end if;
  update public.oferta_despacho set resposta='aceita', respondida_em=now() where id = p_oferta_id;
  update public.oferta_despacho set resposta='substituida', respondida_em=now()
    where solicitacao_id = v_of.solicitacao_id and id <> p_oferta_id and resposta='pendente';
  update public.solicitacao set situacao='aceita', profissional_id=v_prof, aceita_em=now()
    where id = v_of.solicitacao_id;
  insert into public.presenca_profissional (profissional_id, online, em_servico, solicitacao_atual_id)
    values (v_prof, true, true, v_of.solicitacao_id)
    on conflict (profissional_id) do update set em_servico=true, solicitacao_atual_id=excluded.solicitacao_atual_id, atualizado_em=now();
  insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id)
    values (v_of.solicitacao_id, 'aceita', 'pessoa', public.pessoa_atual_id());
  return jsonb_build_object('resposta','aceita','solicitacao_id', v_of.solicitacao_id);
end $$;

-- ---------- concluir / cancelar ----------
create or replace function public.transicao_solicitacao(p_solicitacao_id uuid, p_acao text, p_motivo text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_pessoa uuid := public.pessoa_atual_id();
  v_prof uuid := public.perfil_profissional_atual_id(); v_nova text;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if p_acao = 'concluir' then
    if v_sol.profissional_id is distinct from v_prof then raise exception 'somente_designado'; end if;
    if v_sol.situacao not in ('aceita','a_caminho_retirada','chegou_retirada','em_andamento') then
      raise exception 'transicao_invalida'; end if;
    v_nova := 'concluida';
    update public.solicitacao set situacao=v_nova, concluida_em=now() where id=p_solicitacao_id;
    update public.perfil_passageiro set pedidos_concluidos = pedidos_concluidos + 1
      where id = v_sol.solicitante_passageiro_id;
    update public.presenca_profissional set em_servico=false, solicitacao_atual_id=null, atualizado_em=now()
      where profissional_id = v_prof;
  elsif p_acao = 'cancelar' then
    if v_sol.solicitado_por <> v_pessoa and v_sol.profissional_id is distinct from v_prof
       and not public.eh_admin() then raise exception 'sem_permissao'; end if;
    if v_sol.situacao in ('concluida','cancelada_solicitante','cancelada_profissional','expirada_sem_aceite') then
      raise exception 'transicao_invalida'; end if;
    v_nova := case when v_sol.profissional_id is not null and v_sol.profissional_id = v_prof
                   then 'cancelada_profissional' else 'cancelada_solicitante' end;
    update public.solicitacao set situacao=v_nova, cancelada_em=now(),
      cancelamento_motivo=p_motivo where id=p_solicitacao_id;
    update public.oferta_despacho set resposta='substituida', respondida_em=now()
      where solicitacao_id=p_solicitacao_id and resposta='pendente';
  else raise exception 'acao_invalida'; end if;
  insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
    values (p_solicitacao_id, v_nova, 'pessoa', v_pessoa, jsonb_build_object('motivo', p_motivo));
  return jsonb_build_object('situacao', v_nova);
end $$;

-- ---------- carteira idempotente (servidor/admin) ----------
create or replace function public.movimentar_carteira(p_carteira_id uuid, p_tipo text,
  p_valor_centavos bigint, p_origem_tipo text, p_origem_id uuid, p_chave_idempotencia text)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_cart public.carteira%rowtype; v_exist public.movimentacao_financeira%rowtype; v_saldo bigint; v_id uuid;
begin
  if not public.eh_admin() then raise exception 'somente_admin_ou_servidor'; end if;
  if p_valor_centavos is null or p_valor_centavos <= 0 then raise exception 'valor_positivo_obrigatorio'; end if;
  select * into v_exist from public.movimentacao_financeira where chave_idempotencia = p_chave_idempotencia;
  if found then
    if v_exist.carteira_id <> p_carteira_id or v_exist.valor_centavos <> p_valor_centavos or v_exist.tipo <> p_tipo then
      raise exception 'idempotencia_conteudo_diferente'; end if;
    return jsonb_build_object('movimentacao_id', v_exist.id, 'saldo_apos_centavos', v_exist.saldo_apos_centavos, 'repetida', true);
  end if;
  select * into v_cart from public.carteira where id = p_carteira_id for update;
  if not found then raise exception 'carteira_nao_encontrada'; end if;
  v_saldo := v_cart.saldo_centavos + case when p_tipo='debito' then -p_valor_centavos else p_valor_centavos end;
  insert into public.movimentacao_financeira (carteira_id, tipo, valor_centavos, origem_tipo, origem_id,
    chave_idempotencia, saldo_apos_centavos, criado_por)
    values (p_carteira_id, p_tipo, p_valor_centavos, p_origem_tipo, p_origem_id,
    p_chave_idempotencia, v_saldo, 'admin:'||auth.uid()::text) returning id into v_id;
  update public.carteira set saldo_centavos=v_saldo, atualizado_em=now() where id=p_carteira_id;
  insert into public.auditoria (ator_tipo, acao, entidade, entidade_id, resumo_depois)
    values ('admin','movimentar_carteira','carteira',p_carteira_id,
    jsonb_build_object('movimentacao_id',v_id,'saldo_apos_centavos',v_saldo));
  return jsonb_build_object('movimentacao_id', v_id, 'saldo_apos_centavos', v_saldo);
end $$;

revoke all on function public.criar_perfil_passageiro(text) from public, anon;
revoke all on function public.criar_perfil_profissional(text,text,text) from public, anon;
revoke all on function public.calcular_preco(text,text,text,integer,integer) from public, anon;
revoke all on function public.criar_solicitacao(text,text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,integer) from public, anon;
revoke all on function public.despachar_oferta(uuid,uuid,integer) from public, anon;
revoke all on function public.responder_oferta(uuid,boolean) from public, anon;
revoke all on function public.transicao_solicitacao(uuid,text,text) from public, anon;
revoke all on function public.movimentar_carteira(uuid,text,bigint,text,uuid,text) from public, anon;
grant execute on function public.criar_perfil_passageiro(text) to authenticated;
grant execute on function public.criar_perfil_profissional(text,text,text) to authenticated;
grant execute on function public.calcular_preco(text,text,text,integer,integer) to authenticated;
grant execute on function public.criar_solicitacao(text,text,text,text,text,double precision,double precision,double precision,double precision,integer,text,text,integer,integer) to authenticated;
grant execute on function public.despachar_oferta(uuid,uuid,integer) to authenticated;
grant execute on function public.responder_oferta(uuid,boolean) to authenticated;
grant execute on function public.transicao_solicitacao(uuid,text,text) to authenticated;
grant execute on function public.movimentar_carteira(uuid,text,bigint,text,uuid,text) to authenticated;

commit;
