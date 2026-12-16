-- Testes 125: ficticios, rollback total.
begin;
do $$
declare
  v_dia date := (now() at time zone 'America/Sao_Paulo')::date + 1;
  v_r jsonb; v_a_auth uuid := gen_random_uuid(); v_b_auth uuid := gen_random_uuid();
  v_admin_auth uuid; v_pessoa_a uuid; v_perfil_a uuid; v_pessoa_b uuid; v_perfil_b uuid;
  v_codigo text; v_empresa uuid; v_sol uuid;
begin
  -- madrugada: muitos online sem pendentes = minimo 15; nenhum online = 25
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '04:37') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,10,0);
  if (v_r->>'dinamica_percentual')::numeric <> 15
     or (v_r->>'preco_final_centavos')::bigint <> 2300 then
    raise exception 'madrugada minimo %',v_r; end if;
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '04:37') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,0,0);
  if (v_r->>'dinamica_percentual')::numeric <> 25
     or (v_r->>'preco_final_centavos')::bigint <> 2500 then
    raise exception 'madrugada falta total %',v_r; end if;
  -- pico sem falta (10 online, 0 pendentes): sem acrescimo
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '19:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,10,0);
  if (v_r->>'dinamica_percentual')::numeric <> 0
     or (v_r->>'preco_final_centavos')::bigint <> 2000 then
    raise exception 'pico sem falta %',v_r; end if;
  -- pico com falta (1 online): +10
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '19:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,1,0);
  if (v_r->>'dinamica_percentual')::numeric <> 10
     or (v_r->>'preco_final_centavos')::bigint <> 2200 then
    raise exception 'pico com falta %',v_r; end if;
  -- pico + chuva com falta: teto 25
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '19:00') at time zone 'America/Sao_Paulo'),false,true,false,
    -23.4538,-46.5333,1,0);
  if (v_r->>'dinamica_percentual')::numeric <> 25 then
    raise exception 'pico+chuva teto %',v_r; end if;
  -- faixa demanda percentual padrao 0 (pendente Carlos), mesmo com falta
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '10:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,0,5);
  if (v_r->>'dinamica_percentual')::numeric <> 0 then
    raise exception 'demanda padrao zero %',v_r; end if;
  -- empresarial modalidades v8 preservadas (sem dinamica 12h, online sobrando)
  v_r := public.calcular_preco_v10_em('entrega_empresarial','moto','economica',11379,0,
    ((v_dia+time '12:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,10,0);
  if (v_r->>'preco_final_centavos')::bigint <> 2162 then raise exception 'econ %',v_r; end if;
  v_r := public.calcular_preco_v10_em('entrega_empresarial','moto','normal',11379,0,
    ((v_dia+time '12:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,10,0);
  if (v_r->>'preco_final_centavos')::bigint <> 3186 then raise exception 'normal %',v_r; end if;
  v_r := public.calcular_preco_v10_em('entrega_empresarial','moto','urgente',11379,0,
    ((v_dia+time '12:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,10,0);
  if (v_r->>'preco_final_centavos')::bigint <> 3983 then raise exception 'urgente %',v_r; end if;
  raise notice 'dinamica demanda/madrugada/pico/chuva/teto + modalidades ok';

  -- usuarios ficticios A e B
  insert into public.pessoa(auth_user_id,nome) values(v_a_auth,'Ficticia A 125') returning id into v_pessoa_a;
  insert into public.perfil_passageiro(pessoa_id,email_login) values(v_pessoa_a,'a125@teste.local') returning id into v_perfil_a;
  insert into public.carteira(perfil_passageiro_id,tipo) values(v_perfil_a,'passageiro');
  insert into public.pessoa(auth_user_id,nome) values(v_b_auth,'Ficticio B 125') returning id into v_pessoa_b;
  insert into public.perfil_passageiro(pessoa_id,email_login) values(v_pessoa_b,'b125@teste.local') returning id into v_perfil_b;
  insert into public.carteira(perfil_passageiro_id,tipo) values(v_perfil_b,'passageiro');
  select auth_user_id into v_admin_auth from public.admin_usuario
    where papel='administrador' and ativo order by criado_em limit 1;

  -- indicacao: A gera codigo, B registra, repetido idempotente, beneficio pendente
  perform set_config('request.jwt.claims',jsonb_build_object('sub',v_a_auth,'role','authenticated')::text,true);
  v_r := public.minha_indicacao(); v_codigo := v_r->>'codigo';
  if v_codigo is null or (v_r->>'beneficio_definido')::boolean then
    raise exception 'minha_indicacao %',v_r; end if;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',v_b_auth,'role','authenticated')::text,true);
  v_r := public.registrar_indicacao(v_codigo);
  if not (v_r->>'registrada')::boolean or v_r->>'situacao' <> 'registrada_beneficio_a_definir' then
    raise exception 'registrar_indicacao %',v_r; end if;
  v_r := public.registrar_indicacao(v_codigo);
  if not (v_r->>'repetida')::boolean then raise exception 'indicacao repetida %',v_r; end if;
  begin
    perform set_config('request.jwt.claims',jsonb_build_object('sub',v_a_auth,'role','authenticated')::text,true);
    perform public.registrar_indicacao(v_codigo);
    raise exception 'autoindicacao nao bloqueou';
  exception when others then
    if sqlerrm not like '%indicacao_propria%' then raise; end if;
  end;
  raise notice 'indicacao ok, codigo %, beneficio pendente',v_codigo;

  -- contrato somente empresa: contratado nulo e nao exposto
  perform set_config('request.jwt.claims',jsonb_build_object('sub',v_a_auth,'role','authenticated')::text,true);
  v_r := public.criar_empresa_teste('Empresa Ficticia 125 LTDA',null,'11.222.333/0001-81');
  v_empresa := (v_r->>'empresa_id')::uuid;
  v_r := public.registrar_solicitacao_contrato_v10(
    '{"nome":"Empresa Ficticia 125 LTDA","cpf_cnpj":"11.222.333/0001-81",
      "rua":"Rua Ficticia","numero":"100","bairro":"Centro","cidade":"Guarulhos",
      "uf":"SP","cep":"07000-000","representante":"Representante Ficticio"}'::jsonb,
    v_empresa);
  if exists(select 1 from public.solicitacao_contrato
      where id=(v_r->>'solicitacao_contrato_id')::uuid and contratado_nome is not null) then
    raise exception 'contratado gravado indevidamente'; end if;
  v_r := public.meu_contrato_solicitacao((v_r->>'solicitacao_contrato_id')::uuid);
  if v_r ? 'contratado' or v_r->'contratante'->>'nome' <> 'Empresa Ficticia 125 LTDA' then
    raise exception 'meu_contrato expoe contratado %',v_r; end if;
  raise notice 'contrato somente empresa ok';

  -- isolamento: A cria pedido, B nao ve; A ve o proprio; preco previa v10
  v_r := public.prever_preco_v10('corrida','moto',null,10000,false,-23.4538,-46.5333);
  if (v_r->>'preco_final_centavos')::bigint <= 0 then raise exception 'previa %',v_r; end if;
  v_r := public.criar_solicitacao_v10('corrida','moto',null,'Origem A','Destino A',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'teste-125-'||txid_current()::text,
    null,null,1,false,'[]'::jsonb,null,null,null);
  v_sol := (v_r->>'solicitacao_id')::uuid;
  v_r := public.minhas_solicitacoes();
  if not exists(select 1 from jsonb_array_elements(v_r->'solicitacoes') x
      where (x->>'solicitacao_id')::uuid=v_sol) then
    raise exception 'A nao ve proprio pedido %',v_r; end if;
  v_r := public.meu_estado_v10();
  if v_r->>'nome' <> 'Ficticia A 125' then raise exception 'estado A %',v_r; end if;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',v_b_auth,'role','authenticated')::text,true);
  v_r := public.minhas_solicitacoes();
  if exists(select 1 from jsonb_array_elements(v_r->'solicitacoes') x
      where (x->>'solicitacao_id')::uuid=v_sol) then
    raise exception 'B viu pedido de A'; end if;
  v_r := public.meu_estado_v10();
  if v_r->>'nome' <> 'Ficticio B 125' then raise exception 'estado B %',v_r; end if;
  raise notice 'isolamento nova conta ok';

  -- admin config: nao-admin bloqueado; admin altera e volta (rollback no fim)
  begin
    perform public.atualizar_config_dinamica('{"demanda":{"demanda_09_1530_percentual":5}}'::jsonb);
    raise exception 'nao-admin alterou config';
  exception when others then
    if sqlerrm not like '%somente_admin%' then raise; end if;
  end;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',v_admin_auth,'role','authenticated')::text,true);
  v_r := public.atualizar_config_dinamica('{"demanda":{"demanda_09_1530_percentual":5}}'::jsonb);
  v_r := public.estado_dinamica();
  if (v_r->'demanda'->>'demanda_09_1530_percentual')::numeric <> 5 then
    raise exception 'config admin %',v_r; end if;
  raise notice 'config dinamica admin ok (rollback desfaz)';
end $$;
rollback;
