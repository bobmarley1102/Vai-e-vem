-- 119: GPS Etapa 2 (teste) - localizacao profissional, ofertas no app,
-- acompanhamento entre partes, CHEGUEI/espera medida sem cobranca,
-- conclusao com credito idempotente na carteira do profissional.
-- Somente teste. Nenhum segredo. Regras/tarifas preservadas.
-- Push FCM NAO entra aqui (conta Firebase e acao de Carlos).
begin;

-- ---------- estado do proprio usuario (ids dos perfis, sem segredo) ----------
create or replace function public.meu_estado()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
begin
  if auth.uid() is null then raise exception 'nao_autenticado'; end if;
  return jsonb_build_object(
    'pessoa_id', public.pessoa_atual_id(),
    'perfil_passageiro_id', public.perfil_passageiro_atual_id(),
    'perfil_profissional_id', v_prof,
    'situacao_profissional', (select situacao_aprovacao from public.perfil_profissional where id = v_prof),
    'online', coalesce((select online from public.perfil_profissional where id = v_prof), false),
    'eh_admin', public.eh_admin());
end $$;

-- ---------- localizacao do proprio profissional aprovado ----------
-- So online ou em servico; coordenada/precisao/timestamp validados;
-- horario gravado e o do servidor (cliente nao manda tempo confiavel).
create or replace function public.atualizar_localizacao_profissional(
  p_lat double precision, p_lng double precision,
  p_precisao_m integer default null, p_velocidade numeric default null,
  p_rumo numeric default null, p_registrado_em timestamptz default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id(); v_pres public.presenca_profissional%rowtype;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  if not exists (select 1 from public.perfil_profissional
      where id = v_prof and situacao_aprovacao = 'aprovado') then
    raise exception 'profissional_nao_aprovado'; end if;
  if p_lat is null or p_lng is null or p_lat not between -90 and 90 or p_lng not between -180 and 180 then
    raise exception 'coordenada_invalida'; end if;
  if p_precisao_m is not null and p_precisao_m not between 0 and 10000 then
    raise exception 'precisao_invalida'; end if;
  if p_velocidade is not null and p_velocidade < 0 then raise exception 'velocidade_invalida'; end if;
  if p_rumo is not null and p_rumo not between 0 and 360 then raise exception 'rumo_invalido'; end if;
  if p_registrado_em is not null
     and (p_registrado_em < now() - interval '5 minutes' or p_registrado_em > now() + interval '1 minute') then
    raise exception 'timestamp_fora_da_janela'; end if;
  select * into v_pres from public.presenca_profissional where profissional_id = v_prof for update;
  if not found or not (v_pres.online or v_pres.em_servico) then
    raise exception 'profissional_offline'; end if;
  update public.presenca_profissional set
    posicao = st_setsrid(st_makepoint(p_lng, p_lat), 4326)::geography,
    precisao_m = p_precisao_m, velocidade = p_velocidade, rumo = p_rumo,
    atualizado_em = now()
  where profissional_id = v_prof;
  return jsonb_build_object('perfil_profissional_id', v_prof,
    'lat', p_lat, 'lng', p_lng, 'precisao_m', p_precisao_m, 'atualizado_em', now());
end $$;

-- ---------- ofertas pendentes do proprio profissional ----------
create or replace function public.listar_ofertas_profissional()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id(); v jsonb;
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'oferta_id', o.id, 'solicitacao_id', s.id, 'tipo', s.tipo, 'veiculo', s.veiculo,
      'origem_texto', s.origem_texto, 'destino_texto', s.destino_texto,
      'distancia_rota_m', s.distancia_rota_m,
      'distancia_retirada_m', o.distancia_retirada_m,
      'preco_final_centavos', s.preco_final_centavos,
      'expira_em', o.expira_em) order by o.ofertada_em), '[]'::jsonb)
    into v
  from public.oferta_despacho o
  join public.solicitacao s on s.id = o.solicitacao_id
  where o.profissional_id = v_prof and o.resposta = 'pendente' and o.expira_em > now()
    and s.situacao in ('criada','ofertada');
  return jsonb_build_object('ofertas', v);
end $$;

-- ---------- acompanhamento: somente partes da solicitacao ou admin ----------
create or replace function public.acompanhamento_solicitacao(p_solicitacao_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_pres public.presenca_profissional%rowtype;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if not (public.eh_admin()
      or v_sol.solicitante_passageiro_id = public.perfil_passageiro_atual_id()
      or v_sol.empresa_id = public.empresa_atual_id()
      or v_sol.profissional_id = public.perfil_profissional_atual_id()) then
    raise exception 'sem_permissao'; end if;
  if v_sol.profissional_id is not null then
    select * into v_pres from public.presenca_profissional
      where profissional_id = v_sol.profissional_id;
  end if;
  return jsonb_build_object(
    'solicitacao_id', v_sol.id, 'situacao', v_sol.situacao,
    'origem_texto', v_sol.origem_texto, 'destino_texto', v_sol.destino_texto,
    'origem_lat', st_y(v_sol.origem_posicao::geometry),
    'origem_lng', st_x(v_sol.origem_posicao::geometry),
    'destino_lat', st_y(v_sol.destino_posicao::geometry),
    'destino_lng', st_x(v_sol.destino_posicao::geometry),
    'preco_final_centavos', v_sol.preco_final_centavos,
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
    'espera_segundos_medidos', (select segundos_medidos from public.medicao_espera
      where solicitacao_id = v_sol.id));
end $$;

-- ---------- CHEGUEI: timestamp do servidor, espera so medida ----------
create or replace function public.registrar_cheguei(
  p_solicitacao_id uuid, p_lat double precision default null,
  p_lng double precision default null, p_precisao_m integer default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
  v_sol public.solicitacao%rowtype; v_exist public.registro_chegada%rowtype; v_dist integer;
begin
  select * into v_sol from public.solicitacao where id = p_solicitacao_id for update;
  if not found then raise exception 'solicitacao_nao_encontrada'; end if;
  if v_sol.profissional_id is distinct from v_prof then raise exception 'somente_designado'; end if;
  select * into v_exist from public.registro_chegada where solicitacao_id = p_solicitacao_id;
  if found then
    return jsonb_build_object('solicitacao_id', p_solicitacao_id,
      'registrado_em', v_exist.registrado_em, 'repetida', true,
      'espera_cobranca', 'sem_cobranca_regra_pendente');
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
  insert into public.registro_chegada (solicitacao_id, profissional_id, posicao, precisao_m, distancia_ponto_m)
  values (p_solicitacao_id, v_prof,
    case when p_lat is null then null
      else st_setsrid(st_makepoint(p_lng, p_lat),4326)::geography end,
    p_precisao_m, v_dist);
  insert into public.medicao_espera (solicitacao_id, inicio_em)
  values (p_solicitacao_id, now())
  on conflict (solicitacao_id) do nothing;
  update public.solicitacao set situacao = 'chegou_retirada', chegou_em = now()
    where id = p_solicitacao_id;
  insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id, posicao, precisao_m)
  values (p_solicitacao_id, 'chegou_retirada', 'pessoa', public.pessoa_atual_id(),
    case when p_lat is null then null
      else st_setsrid(st_makepoint(p_lng, p_lat),4326)::geography end, p_precisao_m);
  return jsonb_build_object('solicitacao_id', p_solicitacao_id, 'registrado_em', now(),
    'distancia_ponto_m', v_dist, 'espera_cobranca', 'sem_cobranca_regra_pendente');
end $$;

-- ---------- concluir: fecha espera medida + credita carteira 1 vez ----------
-- Substitui transicao_solicitacao (116) mantendo as mesmas travas;
-- acrescimos: medicao_espera fim/segundos (sem valor cobrado) e
-- credito idempotente do preco final ao profissional designado.
create or replace function public.transicao_solicitacao(p_solicitacao_id uuid, p_acao text, p_motivo text default null)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_sol public.solicitacao%rowtype; v_pessoa uuid := public.pessoa_atual_id();
  v_prof uuid := public.perfil_profissional_atual_id(); v_nova text;
  v_cart public.carteira%rowtype; v_saldo bigint; v_chave text;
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
    -- espera somente medida: fecha o relogio, valor_cobrado segue nulo
    update public.medicao_espera
      set fim_em = now(),
          segundos_medidos = greatest(0, floor(extract(epoch from (now() - inicio_em)))::integer)
      where solicitacao_id = p_solicitacao_id and fim_em is null;
    -- credito do preco final ao profissional, idempotente por solicitacao
    v_chave := 'conclusao:' || p_solicitacao_id::text;
    if not exists (select 1 from public.movimentacao_financeira where chave_idempotencia = v_chave) then
      select * into v_cart from public.carteira
        where perfil_profissional_id = v_prof for update;
      if found and v_sol.preco_final_centavos > 0 then
        v_saldo := v_cart.saldo_centavos + v_sol.preco_final_centavos;
        insert into public.movimentacao_financeira (carteira_id, tipo, valor_centavos,
          origem_tipo, origem_id, chave_idempotencia, saldo_apos_centavos, criado_por)
        values (v_cart.id, 'credito', v_sol.preco_final_centavos, 'solicitacao',
          p_solicitacao_id, v_chave, v_saldo, 'servidor:conclusao');
        update public.carteira set saldo_centavos = v_saldo, atualizado_em = now()
          where id = v_cart.id;
      end if;
    end if;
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
    update public.presenca_profissional set em_servico=false, solicitacao_atual_id=null, atualizado_em=now()
      where solicitacao_atual_id = p_solicitacao_id;
  else raise exception 'acao_invalida'; end if;
  insert into public.evento_solicitacao (solicitacao_id, tipo_evento, ator_tipo, ator_id, detalhe)
    values (p_solicitacao_id, v_nova, 'pessoa', v_pessoa, jsonb_build_object('motivo', p_motivo));
  return jsonb_build_object('situacao', v_nova);
end $$;

revoke all on function public.meu_estado() from public, anon;
revoke all on function public.atualizar_localizacao_profissional(double precision,double precision,integer,numeric,numeric,timestamptz) from public, anon;
revoke all on function public.listar_ofertas_profissional() from public, anon;
revoke all on function public.acompanhamento_solicitacao(uuid) from public, anon;
revoke all on function public.registrar_cheguei(uuid,double precision,double precision,integer) from public, anon;
grant execute on function public.meu_estado() to authenticated;
grant execute on function public.atualizar_localizacao_profissional(double precision,double precision,integer,numeric,numeric,timestamptz) to authenticated;
grant execute on function public.listar_ofertas_profissional() to authenticated;
grant execute on function public.acompanhamento_solicitacao(uuid) to authenticated;
grant execute on function public.registrar_cheguei(uuid,double precision,double precision,integer) to authenticated;

commit;
