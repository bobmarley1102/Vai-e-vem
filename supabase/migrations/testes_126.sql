-- Testes 126 v11: ficticios, rollback total. Somente Supabase de teste.
begin;
do $$
declare
  v_dia date := (now() at time zone 'America/Sao_Paulo')::date + 1;
  v_r jsonb; v_r2 jsonb; v_admin_auth uuid;
  a_c uuid := gen_random_uuid(); a_i uuid := gen_random_uuid();
  a_d uuid := gen_random_uuid(); a_e uuid := gen_random_uuid();
  a_f uuid := gen_random_uuid(); a_g uuid := gen_random_uuid();
  a_h uuid := gen_random_uuid();
  a_p1 uuid := gen_random_uuid(); a_p2 uuid := gen_random_uuid();
  a_p3 uuid := gen_random_uuid(); a_p4 uuid := gen_random_uuid();
  a_p5 uuid := gen_random_uuid();
  c_pessoa uuid; c_perfil uuid; i_pessoa uuid; i_perfil uuid;
  d_pessoa uuid; d_perfil uuid; e_pessoa uuid; e_perfil uuid;
  f_pessoa uuid; f_perfil uuid; g_pessoa uuid; g_perfil uuid;
  h_pessoa uuid; h_perfil uuid;
  p1_pessoa uuid; p1 uuid; p2_pessoa uuid; p2 uuid; p3_pessoa uuid; p3 uuid;
  p4_pessoa uuid; p4 uuid; p5_pessoa uuid; p5 uuid;
  v_sol uuid; v_sol2 uuid; v_oferta uuid; v_oferta5 uuid; v_neg uuid;
  v_ref bigint; v_oferta_cliente bigint; v_preco bigint; v_saldo bigint;
  v_codigo text; v_codigo_p1 text; v_empresa uuid; v_pix uuid; i integer;
begin
  -- ===== 1) dinamica faixas v11 + fidelidade empresarial (calculo puro) =====
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '10:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,0,0);
  if (v_r->>'dinamica_percentual')::numeric <> 10
     or (v_r->>'preco_final_centavos')::bigint <> 2200 then
    raise exception 'faixa 09-1130 max %',v_r; end if;
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '10:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,10,0);
  if (v_r->>'dinamica_percentual')::numeric <> 0 then
    raise exception 'faixa sem falta %',v_r; end if;
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '12:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,0,0);
  if (v_r->>'dinamica_percentual')::numeric <> 15
     or (v_r->>'preco_final_centavos')::bigint <> 2300 then
    raise exception 'faixa 1130-1330 %',v_r; end if;
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '14:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,0,0);
  if (v_r->>'dinamica_percentual')::numeric <> 10 then
    raise exception 'faixa 1330-1530 %',v_r; end if;
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '21:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,0,0);
  if (v_r->>'dinamica_percentual')::numeric <> 15 then
    raise exception 'faixa 20-22 %',v_r; end if;
  -- proporcional: razao 1 (1 online, demanda 1) => falta 1/3 => 3,333%
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '10:00') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,1,0);
  if (v_r->>'dinamica_percentual')::numeric <> 3.333 then
    raise exception 'faixa proporcional %',v_r; end if;
  -- madrugada/pico/chuva/teto preservados
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '04:37') at time zone 'America/Sao_Paulo'),false,false,false,
    -23.4538,-46.5333,10,0);
  if (v_r->>'dinamica_percentual')::numeric <> 15 then
    raise exception 'madrugada min %',v_r; end if;
  v_r := public.calcular_preco_v10_em('corrida','moto',null,10000,0,
    ((v_dia+time '19:00') at time zone 'America/Sao_Paulo'),false,true,false,
    -23.4538,-46.5333,1,0);
  if (v_r->>'dinamica_percentual')::numeric <> 25 then
    raise exception 'pico+chuva teto %',v_r; end if;
  -- empresarial v8 preservada sem fidelidade; 10 concluidos=5%, 20+=8% teto
  v_r := public.calcular_preco_v10_em('entrega_empresarial','moto','economica',
    11379,0,((v_dia+time '12:00') at time zone 'America/Sao_Paulo'),
    false,false,false,-23.4538,-46.5333,10,0);
  if (v_r->>'preco_final_centavos')::bigint <> 2162 then
    raise exception 'econ v8 %',v_r; end if;
  v_r := public.calcular_preco_v10_em('entrega_empresarial','moto','economica',
    11379,10,((v_dia+time '12:00') at time zone 'America/Sao_Paulo'),
    false,false,false,-23.4538,-46.5333,10,0);
  if (v_r->>'fidelidade_percentual')::numeric <> 5
     or (v_r->>'fidelidade_desconto_centavos')::bigint <> 108
     or (v_r->>'preco_final_centavos')::bigint <> 2054 then
    raise exception 'fidelidade empresa 5 %',v_r; end if;
  v_r := public.calcular_preco_v10_em('entrega_empresarial','moto','economica',
    11379,100,((v_dia+time '12:00') at time zone 'America/Sao_Paulo'),
    false,false,false,-23.4538,-46.5333,10,0);
  if (v_r->>'fidelidade_percentual')::numeric <> 8
     or (v_r->>'preco_final_centavos')::bigint <> 1989 then
    raise exception 'fidelidade empresa teto 8 %',v_r; end if;
  raise notice '1 dinamica faixas + fidelidade empresarial ok';

  -- ===== usuarios ficticios =====
  insert into public.pessoa(auth_user_id,nome) values(a_c,'Cliente Ficticio 126') returning id into c_pessoa;
  insert into public.perfil_passageiro(pessoa_id,email_login) values(c_pessoa,'c126@teste.local') returning id into c_perfil;
  insert into public.carteira(perfil_passageiro_id,tipo) values(c_perfil,'passageiro');
  insert into public.pessoa(auth_user_id,nome) values(a_i,'Indicador Ficticio 126') returning id into i_pessoa;
  insert into public.perfil_passageiro(pessoa_id,email_login) values(i_pessoa,'i126@teste.local') returning id into i_perfil;
  insert into public.carteira(perfil_passageiro_id,tipo) values(i_perfil,'passageiro');
  insert into public.pessoa(auth_user_id,nome) values(a_d,'Indicado Ficticio 126') returning id into d_pessoa;
  insert into public.perfil_passageiro(pessoa_id,email_login) values(d_pessoa,'d126@teste.local') returning id into d_perfil;
  insert into public.carteira(perfil_passageiro_id,tipo) values(d_perfil,'passageiro');
  insert into public.pessoa(auth_user_id,nome) values(a_e,'Antigo Ficticio 126') returning id into e_pessoa;
  insert into public.perfil_passageiro(pessoa_id,email_login) values(e_pessoa,'e126@teste.local') returning id into e_perfil;
  insert into public.carteira(perfil_passageiro_id,tipo) values(e_perfil,'passageiro');
  insert into public.pessoa(auth_user_id,nome) values(a_f,'Indicador2 Ficticio 126') returning id into f_pessoa;
  insert into public.perfil_passageiro(pessoa_id,email_login) values(f_pessoa,'f126@teste.local') returning id into f_perfil;
  insert into public.carteira(perfil_passageiro_id,tipo) values(f_perfil,'passageiro');
  insert into public.pessoa(auth_user_id,nome) values(a_g,'Indicado2 Ficticio 126') returning id into g_pessoa;
  insert into public.perfil_passageiro(pessoa_id,email_login) values(g_pessoa,'g126@teste.local') returning id into g_perfil;
  insert into public.carteira(perfil_passageiro_id,tipo) values(g_perfil,'passageiro');
  insert into public.pessoa(auth_user_id,nome) values(a_h,'Indicado3 Ficticio 126') returning id into h_pessoa;
  insert into public.perfil_passageiro(pessoa_id,email_login) values(h_pessoa,'h126@teste.local') returning id into h_perfil;
  insert into public.carteira(perfil_passageiro_id,tipo) values(h_perfil,'passageiro');

  insert into public.pessoa(auth_user_id,nome) values(a_p1,'Prof Ambos Moto 126') returning id into p1_pessoa;
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,situacao_aprovacao,online,preferencia_servico)
    values(p1_pessoa,'5511900000121','motoboy','aprovado',true,'ambos') returning id into p1;
  insert into public.carteira(perfil_profissional_id,tipo) values(p1,'profissional');
  insert into public.veiculo(profissional_id,tipo,placa,ativo) values(p1,'moto','AAA1A11',true);
  insert into public.presenca_profissional(profissional_id,posicao,online,atualizado_em)
    values(p1, st_setsrid(st_makepoint(-46.5333,-23.4538),4326)::geography,true,now());

  insert into public.pessoa(auth_user_id,nome) values(a_p2,'Prof Entregas Moto 126') returning id into p2_pessoa;
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,situacao_aprovacao,online,preferencia_servico)
    values(p2_pessoa,'5511900000122','motoboy','aprovado',true,'entregas') returning id into p2;
  insert into public.carteira(perfil_profissional_id,tipo) values(p2,'profissional');
  insert into public.veiculo(profissional_id,tipo,placa,ativo) values(p2,'moto','BBB2B22',true);
  insert into public.presenca_profissional(profissional_id,posicao,online,atualizado_em)
    values(p2, st_setsrid(st_makepoint(-46.5333,-23.4538),4326)::geography,true,now());

  insert into public.pessoa(auth_user_id,nome) values(a_p3,'Prof Passageiros Carro 126') returning id into p3_pessoa;
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,situacao_aprovacao,online,preferencia_servico)
    values(p3_pessoa,'5511900000123','motorista','aprovado',true,'passageiros') returning id into p3;
  insert into public.carteira(perfil_profissional_id,tipo) values(p3,'profissional');
  insert into public.veiculo(profissional_id,tipo,placa,ativo) values(p3,'carro','CCC3C33',true);
  insert into public.presenca_profissional(profissional_id,posicao,online,atualizado_em)
    values(p3, st_setsrid(st_makepoint(-46.5333,-23.4538),4326)::geography,true,now());

  insert into public.pessoa(auth_user_id,nome) values(a_p4,'Prof Longe 126') returning id into p4_pessoa;
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,situacao_aprovacao,online,preferencia_servico)
    values(p4_pessoa,'5511900000124','motoboy','aprovado',true,'ambos') returning id into p4;
  insert into public.carteira(perfil_profissional_id,tipo) values(p4,'profissional');
  insert into public.veiculo(profissional_id,tipo,placa,ativo) values(p4,'moto','DDD4D44',true);
  insert into public.presenca_profissional(profissional_id,posicao,online,atualizado_em)
    values(p4, st_setsrid(st_makepoint(-46.9000,-23.9000),4326)::geography,true,now());

  insert into public.pessoa(auth_user_id,nome) values(a_p5,'Prof Ambos Moto2 126') returning id into p5_pessoa;
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,situacao_aprovacao,online,preferencia_servico)
    values(p5_pessoa,'5511900000125','motoboy','aprovado',true,'ambos') returning id into p5;
  insert into public.carteira(perfil_profissional_id,tipo) values(p5,'profissional');
  insert into public.veiculo(profissional_id,tipo,placa,ativo) values(p5,'moto','EEE5E55',true);
  insert into public.presenca_profissional(profissional_id,posicao,online,atualizado_em)
    values(p5, st_setsrid(st_makepoint(-46.5340,-23.4545),4326)::geography,true,now());

  select auth_user_id into v_admin_auth from public.admin_usuario
    where papel='administrador' and ativo order by criado_em limit 1;
  if v_admin_auth is null then raise exception 'admin ausente'; end if;

  -- preferencia RPC + estado v11
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p2,'role','authenticated')::text,true);
  v_r := public.definir_preferencia_servico('entregas');
  if v_r->>'preferencia_servico' <> 'entregas' then raise exception 'pref %',v_r; end if;

  -- ===== 2) despacho automatico corrida: pref/veiculo/raio =====
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem 126','Destino 126',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-corrida-1',null,null,1,
    false,'[]'::jsonb,null,null,null,null,null);
  v_sol := (v_r->>'solicitacao_id')::uuid;
  if v_r->>'situacao' <> 'ofertada' then raise exception 'despacho situacao %',v_r; end if;
  if not exists(select 1 from public.oferta_despacho where solicitacao_id=v_sol
      and profissional_id=p1 and resposta='pendente' and expira_em>now()) then
    raise exception 'p1 nao recebeu oferta'; end if;
  if not exists(select 1 from public.oferta_despacho where solicitacao_id=v_sol
      and profissional_id=p5 and resposta='pendente') then
    raise exception 'p5 nao recebeu oferta'; end if;
  if exists(select 1 from public.oferta_despacho where solicitacao_id=v_sol
      and profissional_id in (p2,p3,p4)) then
    raise exception 'inelegivel recebeu oferta (pref/veiculo/raio)'; end if;
  -- recusa sem punicao + nao reoferta
  select id into v_oferta from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p1;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  v_r := public.listar_ofertas_profissional();
  if not exists(select 1 from jsonb_array_elements(v_r->'ofertas') x
      where (x->>'solicitacao_id')::uuid=v_sol) then
    raise exception 'listar ofertas p1 %',v_r; end if;
  v_r := public.responder_oferta(v_oferta,false);
  if v_r->>'resposta' <> 'recusada' or (v_r->>'punicao')::boolean then
    raise exception 'recusa %',v_r; end if;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  perform public.despachar_automatico_solicitacao(v_sol);
  if exists(select 1 from public.oferta_despacho where solicitacao_id=v_sol
      and profissional_id=p1 and resposta='pendente') then
    raise exception 'reofertou quem recusou'; end if;
  -- aceite atomico: p5 aceita, some para os demais; p1 nao aceita depois
  select id into v_oferta5 from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p5 and resposta='pendente';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p5,'role','authenticated')::text,true);
  v_r := public.responder_oferta(v_oferta5,true);
  if v_r->>'resposta' <> 'aceita' then raise exception 'aceite p5 %',v_r; end if;
  v_r := public.responder_oferta(v_oferta5,true);
  if not (v_r->>'repetida')::boolean then raise exception 'aceite repetido %',v_r; end if;
  if exists(select 1 from public.oferta_despacho where solicitacao_id=v_sol
      and resposta='pendente') then raise exception 'oferta pendente apos aceite'; end if;
  -- cancelamento cliente antes do deslocamento: gratis
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.transicao_solicitacao(v_sol,'cancelar','teste');
  if (v_r->>'taxa_cancelamento_centavos')::bigint <> 0 then
    raise exception 'cancel antes deslocamento %',v_r; end if;
  raise notice '2 despacho automatico + recusa + aceite atomico ok';

  -- ===== 3) negociacao Economica =====
  update public.presenca_profissional set atualizado_em=now() where profissional_id in (p1,p2,p3,p4,p5);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.prever_preco_v11('corrida','moto',null,10000,false,-23.4538,-46.5333);
  v_ref := (v_r->>'preco_final_centavos')::bigint;
  v_oferta_cliente := v_ref - 300;
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem Neg','Destino Neg',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-neg-1',null,null,1,
    false,'[]'::jsonb,null,null,null,v_oferta_cliente,null);
  v_sol := (v_r->>'solicitacao_id')::uuid;
  if not (v_r->>'negociacao_ativa')::boolean
     or (v_r->>'preco_final_centavos')::bigint <> v_oferta_cliente then
    raise exception 'criar negociacao %',v_r; end if;
  select id into v_oferta from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p1 and resposta='pendente';
  if v_oferta is null then raise exception 'neg sem oferta p1'; end if;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  v_r := public.listar_ofertas_profissional();
  if not exists(select 1 from jsonb_array_elements(v_r->'ofertas') x
      where (x->>'solicitacao_id')::uuid=v_sol
        and (x->'valores_rapidos_contraproposta') @> to_jsonb(v_oferta_cliente+100)
        and (x->'valores_rapidos_contraproposta') @> to_jsonb(v_oferta_cliente+200)) then
    raise exception 'valores rapidos %',v_r; end if;
  v_r := public.contrapropor_negociacao(v_oferta, v_oferta_cliente+200, 't126-contra-1');
  v_neg := (v_r->>'negociacao_id')::uuid;
  v_r2 := public.contrapropor_negociacao(v_oferta, v_oferta_cliente+200, 't126-contra-1');
  if not (v_r2->>'repetida')::boolean or (v_r2->>'negociacao_id')::uuid <> v_neg then
    raise exception 'contra idempotente %',v_r2; end if;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.listar_contrapropostas(v_sol);
  if jsonb_array_length(v_r->'contrapropostas') < 1 then
    raise exception 'listar contra %',v_r; end if;
  v_r := public.recusar_contraproposta(v_neg);
  if (v_r->>'punicao')::boolean then raise exception 'recusar contra punicao'; end if;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  v_r := public.contrapropor_negociacao(v_oferta, v_oferta_cliente+100, 't126-contra-2');
  v_neg := (v_r->>'negociacao_id')::uuid;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.aceitar_contraproposta(v_neg,'t126-aceita-contra');
  if (v_r->>'preco_final_centavos')::bigint <> v_oferta_cliente+100 then
    raise exception 'acordado %',v_r; end if;
  v_r := public.aceitar_contraproposta(v_neg,'t126-aceita-contra');
  if not (v_r->>'repetida')::boolean then raise exception 'aceitar contra repetido %',v_r; end if;
  if exists(select 1 from public.oferta_despacho where solicitacao_id=v_sol
      and resposta='pendente') then raise exception 'neg pendente apos acordo'; end if;
  select saldo_centavos into v_saldo from public.carteira where perfil_profissional_id=p1;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  v_r := public.transicao_solicitacao(v_sol,'concluir');
  if (select saldo_centavos from public.carteira where perfil_profissional_id=p1)
     <> v_saldo + v_oferta_cliente + 100 then
    raise exception 'credito acordado'; end if;
  -- expiracao negociacao
  update public.presenca_profissional set atualizado_em=now() where profissional_id in (p1,p5);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem Exp','Destino Exp',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-neg-exp',null,null,1,
    false,'[]'::jsonb,null,null,null,v_oferta_cliente,null);
  v_sol2 := (v_r->>'solicitacao_id')::uuid;
  update public.solicitacao set negociacao_expira_em=now()-interval '1 minute'
   where id=v_sol2;
  update public.negociacao_oferta set expira_em=now()-interval '1 minute'
   where solicitacao_id=v_sol2;
  v_r := public.despachar_automatico_solicitacao(v_sol2);
  if v_r->>'situacao' <> 'expirada_sem_aceite' then
    raise exception 'neg expirada %',v_r; end if;
  raise notice '3 negociacao ok';

  -- ===== 4) espera presencial 5 + retomar; passageiro 2; entrega 2 =====
  update public.presenca_profissional set atualizado_em=now() where profissional_id in (p1,p2,p5);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.criar_solicitacao_v11('entrega_pf','moto',null,'Banco Ficticio','Destino 126',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-espera-pres', 'documentos',500,null,
    false,'[]'::jsonb,null,null,null,null,'presencial_banco_cartorio');
  v_sol := (v_r->>'solicitacao_id')::uuid; v_preco := (v_r->>'preco_final_centavos')::bigint;
  if exists(select 1 from public.oferta_despacho where solicitacao_id=v_sol
      and profissional_id=p3) then raise exception 'entrega p/ passageiros carro'; end if;
  select id into v_oferta from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p2 and resposta='pendente';
  if v_oferta is null then raise exception 'entrega sem oferta p2 entregas'; end if;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p2,'role','authenticated')::text,true);
  perform public.responder_oferta(v_oferta,true);
  perform public.iniciar_deslocamento(v_sol);
  v_r := public.registrar_cheguei(v_sol,-23.4538,-46.5333,10);
  if (v_r->>'minutos_gratis')::integer <> 5 then raise exception 'espera presencial %',v_r; end if;
  update public.medicao_espera set inicio_em=now()-interval '7 minutes'
   where solicitacao_id=v_sol;
  v_r := public.retomar_apos_espera(v_sol);
  if (v_r->'espera'->>'espera_valor_centavos')::bigint <> 100
     or (v_r->>'preco_final_centavos')::bigint <> v_preco+100 then
    raise exception 'espera 2min excedente=100 %',v_r; end if;
  v_r := public.retomar_apos_espera(v_sol);
  if (v_r->>'preco_final_centavos')::bigint <> v_preco+100 then
    raise exception 'espera cobrou 2x %',v_r; end if;
  perform public.transicao_solicitacao(v_sol,'concluir');

  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem 126','Destino 126',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-espera-pass',null,null,1,
    false,'[]'::jsonb,null,null,null,null,null);
  v_sol := (v_r->>'solicitacao_id')::uuid; v_preco := (v_r->>'preco_final_centavos')::bigint;
  select id into v_oferta from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p1 and resposta='pendente';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  perform public.responder_oferta(v_oferta,true);
  v_r := public.registrar_cheguei(v_sol,null,null,null);
  if (v_r->>'minutos_gratis')::integer <> 2 then raise exception 'espera passageiro %',v_r; end if;
  update public.medicao_espera set inicio_em=now()-interval '3 minutes'
   where solicitacao_id=v_sol;
  v_r := public.transicao_solicitacao(v_sol,'concluir');
  if (v_r->'espera'->>'espera_valor_centavos')::bigint <> 50
     or (v_r->>'preco_final_centavos')::bigint <> v_preco+50 then
    raise exception 'espera passageiro 1min=50 %',v_r; end if;
  raise notice '4 espera ok';

  -- ===== 5) cancelamentos =====
  update public.presenca_profissional set atualizado_em=now() where profissional_id in (p1,p2,p5);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem 126','Destino 126',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-canc-antes',null,null,1,
    false,'[]'::jsonb,null,null,null,null,null);
  v_sol := (v_r->>'solicitacao_id')::uuid;
  v_r := public.transicao_solicitacao(v_sol,'cancelar');
  if (v_r->>'taxa_cancelamento_centavos')::bigint <> 0 then
    raise exception 'canc antes aceite %',v_r; end if;
  -- apos deslocamento: taxa 500 debitada cliente / creditada profissional
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem 126','Destino 126',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-canc-depois',null,null,1,
    false,'[]'::jsonb,null,null,null,null,null);
  v_sol := (v_r->>'solicitacao_id')::uuid;
  select id into v_oferta from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p1 and resposta='pendente';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  perform public.responder_oferta(v_oferta,true);
  perform public.iniciar_deslocamento(v_sol);
  select saldo_centavos into v_saldo from public.carteira where perfil_passageiro_id=c_perfil;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.transicao_solicitacao(v_sol,'cancelar','desisti');
  if (v_r->>'taxa_cancelamento_centavos')::bigint <> 500 then
    raise exception 'canc apos deslocamento %',v_r; end if;
  if (select saldo_centavos from public.carteira where perfil_passageiro_id=c_perfil)
     <> v_saldo-500 then raise exception 'debito taxa cliente'; end if;
  v_r := public.transicao_solicitacao(v_sol,'cancelar','desisti');
  if not (v_r->>'repetida')::boolean
     or (select saldo_centavos from public.carteira where perfil_passageiro_id=c_perfil)
        <> v_saldo-500 then raise exception 'taxa duplicada %',v_r; end if;
  -- profissional cancela apos deslocamento: sem taxa
  update public.presenca_profissional set atualizado_em=now() where profissional_id=p1;
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem 126','Destino 126',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-canc-prof',null,null,1,
    false,'[]'::jsonb,null,null,null,null,null);
  v_sol := (v_r->>'solicitacao_id')::uuid;
  select id into v_oferta from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p1 and resposta='pendente';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  perform public.responder_oferta(v_oferta,true);
  perform public.iniciar_deslocamento(v_sol);
  v_r := public.transicao_solicitacao(v_sol,'cancelar','problema moto');
  if v_r->>'situacao' <> 'cancelada_profissional'
     or (v_r->>'taxa_cancelamento_centavos')::bigint <> 0 then
    raise exception 'canc profissional %',v_r; end if;
  raise notice '5 cancelamento ok';

  -- ===== 6) indicacao R$3+R$3, desconto proximo, antifraude =====
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_i,'role','authenticated')::text,true);
  v_r := public.minha_indicacao(); v_codigo := v_r->>'codigo';
  if not (v_r->>'beneficio_definido')::boolean
     or (v_r->>'credito_indicador_centavos')::bigint <> 300 then
    raise exception 'minha indicacao v11 %',v_r; end if;
  begin
    perform public.registrar_indicacao(v_codigo);
    raise exception 'autoindicacao nao bloqueou';
  exception when others then
    if sqlerrm not like '%indicacao_propria%' then raise; end if;
  end;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_d,'role','authenticated')::text,true);
  v_r := public.registrar_indicacao(v_codigo);
  if v_r->>'situacao' <> 'registrada' then raise exception 'registrar indicacao %',v_r; end if;
  update public.presenca_profissional set atualizado_em=now() where profissional_id=p1;
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem D','Destino D',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-ind-1',null,null,1,
    false,'[]'::jsonb,null,null,null,null,null);
  v_sol := (v_r->>'solicitacao_id')::uuid;
  select id into v_oferta from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p1 and resposta='pendente';
  select saldo_centavos into v_saldo from public.carteira where perfil_passageiro_id=i_perfil;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  perform public.responder_oferta(v_oferta,true);
  v_r := public.transicao_solicitacao(v_sol,'concluir');
  if not (v_r->'indicacao'->>'liberado')::boolean then
    raise exception 'indicacao liberacao %',v_r; end if;
  if (select saldo_centavos from public.carteira where perfil_passageiro_id=i_perfil)
     <> v_saldo+300 then raise exception 'credito indicador 300'; end if;
  v_r := public.processar_indicacao_v11(v_sol);
  if not (v_r->>'repetida')::boolean
     or (select saldo_centavos from public.carteira where perfil_passageiro_id=i_perfil)
        <> v_saldo+300 then raise exception 'indicacao duplicada %',v_r; end if;
  -- proximo pedido do indicado: desconto 300, profissional recebe referencia
  update public.presenca_profissional set atualizado_em=now() where profissional_id=p1;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_d,'role','authenticated')::text,true);
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem D2','Destino D2',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-ind-2',null,null,1,
    false,'[]'::jsonb,null,null,null,null,null);
  v_sol := (v_r->>'solicitacao_id')::uuid; v_ref := (v_r->>'preco_referencia_centavos')::bigint;
  if (v_r->>'desconto_indicacao_centavos')::bigint <> 300
     or (v_r->>'preco_final_centavos')::bigint <> v_ref-300 then
    raise exception 'desconto indicado %',v_r; end if;
  select id into v_oferta from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p1 and resposta='pendente';
  select saldo_centavos into v_saldo from public.carteira where perfil_profissional_id=p1;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  perform public.responder_oferta(v_oferta,true);
  perform public.transicao_solicitacao(v_sol,'concluir');
  if (select saldo_centavos from public.carteira where perfil_profissional_id=p1)
     <> v_saldo+v_ref then raise exception 'profissional subsidio indicacao'; end if;
  -- antifraude: indicacao apos primeira concluida
  update public.presenca_profissional set atualizado_em=now() where profissional_id=p1;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_e,'role','authenticated')::text,true);
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem E','Destino E',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-ind-e',null,null,1,
    false,'[]'::jsonb,null,null,null,null,null);
  v_sol := (v_r->>'solicitacao_id')::uuid;
  select id into v_oferta from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p1 and resposta='pendente';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  perform public.responder_oferta(v_oferta,true);
  perform public.transicao_solicitacao(v_sol,'concluir');
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_e,'role','authenticated')::text,true);
  v_r := public.registrar_indicacao(v_codigo);
  if v_r->>'situacao' <> 'inelegivel' then raise exception 'antifraude pos-1a %',v_r; end if;
  -- antifraude: indicador executa o primeiro pedido
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  v_r := public.minha_indicacao(); v_codigo_p1 := v_r->>'codigo';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_g,'role','authenticated')::text,true);
  perform public.registrar_indicacao(v_codigo_p1);
  update public.presenca_profissional set atualizado_em=now() where profissional_id=p1;
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem G','Destino G',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-ind-g',null,null,1,
    false,'[]'::jsonb,null,null,null,null,null);
  v_sol := (v_r->>'solicitacao_id')::uuid;
  select id into v_oferta from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p1 and resposta='pendente';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  perform public.responder_oferta(v_oferta,true);
  v_r := public.transicao_solicitacao(v_sol,'concluir');
  if (v_r->'indicacao'->>'liberado')::boolean then
    raise exception 'antifraude indicador executor %',v_r; end if;
  raise notice '6 indicacao ok';

  -- ===== 7) Pix homologacao + indicacao apos pagamento simulado =====
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_h,'role','authenticated')::text,true);
  perform public.registrar_indicacao(v_codigo);
  update public.presenca_profissional set atualizado_em=now() where profissional_id=p1;
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem H','Destino H',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-pix-h',null,null,1,
    false,'[]'::jsonb,null,null,null,null,null);
  v_sol := (v_r->>'solicitacao_id')::uuid;
  v_r := public.criar_cobranca_pix_simulada(v_sol,'t126-pix-1');
  v_pix := (v_r->>'pix_transacao_id')::uuid;
  if v_r->>'ambiente' <> 'homologacao' or (v_r->>'dinheiro_real')::boolean
     or v_r->>'copia_cola_simulado' not like 'SIMULACAO%' then
    raise exception 'pix simulado %',v_r; end if;
  v_r2 := public.criar_cobranca_pix_simulada(v_sol,'t126-pix-1');
  if not (v_r2->>'repetida')::boolean then raise exception 'pix idempotente %',v_r2; end if;
  select id into v_oferta from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p1 and resposta='pendente';
  select saldo_centavos into v_saldo from public.carteira where perfil_passageiro_id=i_perfil;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  perform public.responder_oferta(v_oferta,true);
  v_r := public.transicao_solicitacao(v_sol,'concluir');
  if (v_r->'indicacao'->>'liberado')::boolean then
    raise exception 'indicacao sem pagamento pix %',v_r; end if;
  begin
    perform public.simular_confirmacao_pix(v_pix,true);
    raise exception 'nao-admin confirmou pix';
  exception when others then
    if sqlerrm not like '%somente_admin%' then raise; end if;
  end;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',v_admin_auth,'role','authenticated')::text,true);
  v_r := public.estado_pix_homologacao();
  if (v_r->>'dinheiro_real')::boolean or (v_r->>'credenciais_configuradas')::boolean then
    raise exception 'estado pix %',v_r; end if;
  v_r := public.simular_confirmacao_pix(v_pix,true);
  if v_r->>'situacao' <> 'paga_simulada'
     or not (v_r->'indicacao'->>'liberado')::boolean then
    raise exception 'pix pago simulado %',v_r; end if;
  if (select saldo_centavos from public.carteira where perfil_passageiro_id=i_perfil)
     <> v_saldo+300 then raise exception 'credito indicacao pos-pix'; end if;
  raise notice '7 pix homologacao ok';

  -- ===== 8) repasse segunda + antecipado + geracao semanal =====
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  v_r := public.minha_carteira_resumo();
  if v_r->>'repasse_semanal_dia' <> 'segunda-feira'
     or extract(isodow from (v_r->>'proximo_repasse_em')::date)::integer <> 1
     or not (v_r->>'resgate_antecipado_disponivel')::boolean then
    raise exception 'carteira repasse %',v_r; end if;
  v_r := public.solicitar_resgate(100,'t126-resgate-1');
  v_r2 := public.solicitar_resgate(100,'t126-resgate-1');
  if not (v_r2->>'repetida')::boolean then raise exception 'resgate idempotente %',v_r2; end if;
  begin
    perform public.admin_gerar_repasses_semanais(true);
    raise exception 'nao-admin gerou repasse';
  exception when others then
    if sqlerrm not like '%somente_admin%' then raise; end if;
  end;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',v_admin_auth,'role','authenticated')::text,true);
  v_r := public.admin_gerar_repasses_semanais(true);
  if jsonb_array_length(v_r->'gerados') < 1 then
    raise exception 'gerar repasses simulacao %',v_r; end if;
  v_r2 := public.admin_gerar_repasses_semanais(true);
  if exists(select 1 from jsonb_array_elements(v_r2->'gerados') x
      where (x->>'profissional_id')::uuid = p1) then
    raise exception 'repasse semanal duplicado %',v_r2; end if;
  raise notice '8 repasse segunda/antecipado ok';

  -- ===== 9) config admin + fidelidade empresa integrada + FCM fila =====
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  begin
    perform public.atualizar_config_despacho('{"raio_m":6000}'::jsonb);
    raise exception 'nao-admin config despacho';
  exception when others then
    if sqlerrm not like '%somente_admin%' then raise; end if;
  end;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',v_admin_auth,'role','authenticated')::text,true);
  v_r := public.atualizar_config_despacho('{"raio_m":6000}'::jsonb);
  if (v_r->'config'->>'raio_m')::integer <> 6000 then raise exception 'config despacho %',v_r; end if;
  perform public.atualizar_config_despacho('{"raio_m":5000}'::jsonb);
  begin
    perform public.atualizar_config_fidelidade_empresarial(
      '{"faixas_pedidos":[0,10],"percentuais":[0,9]}'::jsonb);
    raise exception 'fidelidade acima teto 8 aceita';
  exception when others then
    if sqlerrm not like '%teto_8%' then raise; end if;
  end;
  v_r := public.estado_dinamica();
  if (v_r->'demanda'->>'demanda_09_1130_max_percentual')::numeric <> 10
     or (v_r->'demanda'->>'demanda_1130_1330_max_percentual')::numeric <> 15
     or (v_r->'demanda'->>'demanda_20_22_max_percentual')::numeric <> 15 then
    raise exception 'estado dinamica v11 %',v_r; end if;
  -- empresa com 10 concluidas: desconto 5% na criacao v11
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.criar_empresa_teste('Empresa Ficticia 126 LTDA',null,'11.222.333/0001-81');
  v_empresa := (v_r->>'empresa_id')::uuid;
  for i in 1..10 loop
    insert into public.solicitacao (tipo,veiculo,modalidade_empresarial,empresa_id,
      solicitado_por,origem_texto,destino_texto,origem_posicao,destino_posicao,
      distancia_rota_m,preco_final_centavos,regra_tarifaria_versao,forma_pagamento,
      situacao,concluida_em)
    values ('entrega_empresarial','moto','economica',v_empresa,c_pessoa,
      'Origem Hist','Destino Hist',
      st_setsrid(st_makepoint(-46.5333,-23.4538),4326)::geography,
      st_setsrid(st_makepoint(-46.4731,-23.4356),4326)::geography,
      10000,1900,1,'individual','concluida',now());
  end loop;
  update public.presenca_profissional set atualizado_em=now() where profissional_id in (p1,p2);
  v_r := public.criar_solicitacao_empresa_v11('economica','moto',
    'Origem Emp','Destino Emp',-23.4538,-46.5333,-23.4356,-46.4731,11379,
    't126-emp-1','caixa',1000,false,'[]'::jsonb,v_empresa,'presencial_banco_cartorio');
  if (v_r->>'fidelidade_desconto_centavos')::bigint <> 108 then
    raise exception 'empresa fidelidade criacao %',v_r; end if;
  v_sol := (v_r->>'solicitacao_id')::uuid;
  if not exists(select 1 from public.oferta_despacho where solicitacao_id=v_sol
      and profissional_id=p2 and resposta='pendente') then
    raise exception 'empresa sem despacho entregas'; end if;
  -- FCM: dispositivo + fila pendente
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  v_r := public.registrar_dispositivo_push('android','token-ficticio-126-abcdefghij');
  if (v_r->>'push_ativo')::boolean then raise exception 'push nao deveria estar ativo'; end if;
  update public.presenca_profissional set atualizado_em=now() where profissional_id=p1;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.criar_solicitacao_v11('corrida','moto',null,'Origem FCM','Destino FCM',
    -23.4538,-46.5333,-23.4356,-46.4731,10000,'t126-fcm-1',null,null,1,
    false,'[]'::jsonb,null,null,null,null,null);
  if not exists(select 1 from public.fila_notificacao_push
      where pessoa_id=p1_pessoa and tipo='nova_oferta'
        and situacao='pendente_fcm'
        and payload->>'solicitacao_id' = v_r->>'solicitacao_id') then
    raise exception 'fila push nao enfileirou'; end if;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',v_admin_auth,'role','authenticated')::text,true);
  v_r := public.admin_listar_fila_push(10);
  if (v_r->>'push_ativo')::boolean then raise exception 'fila push ativo %',v_r; end if;
  raise notice '9 config admin + empresa + FCM fila ok';
  raise notice 'TODOS TESTES 126 V11 OK (rollback)';
end $$;
rollback;
