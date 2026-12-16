-- Testes da 123 (somente teste, usuarios ficticios, tudo com ROLLBACK).
-- Ida e volta: 10 km ida, moto PF: base 180 x 2 x 10 = 3600;
-- pico 19h +10% = 3960; fidelidade 20+ (10%) + pico = 3564;
-- minimo entrega preservado: 1 km ida e volta 16h (v11: 12h tem faixa de demanda) = 800.
begin;
do $$
declare
  v_dia date := (now() at time zone 'America/Sao_Paulo')::date + 1;
  v_pass_auth uuid := gen_random_uuid();
  v_prof_auth uuid := gen_random_uuid();
  v_admin_auth uuid;
  v_pessoa_pass uuid; v_perfil_pass uuid;
  v_pessoa_prof uuid; v_perfil_prof uuid; v_cart_prof uuid;
  v_r jsonb; v_sol uuid; v_preco bigint; v_paradas jsonb;
  v_ids uuid[]; v_empresa uuid; v_resgate uuid; v_resumo jsonb;
begin
  -- ===== matematica ida e volta (instante simulado, nada gravado) =====
  v_r := public.calcular_preco_v7_em('entrega_pf','moto',null,10000,0,
    ((v_dia+time '16:00') at time zone 'America/Sao_Paulo'), true, false, false);
  if (v_r->>'preco_final_centavos')::bigint <> 3600 then
    raise exception 'teste ida_volta 16h (v11: 12h tem faixa de demanda) % esperado 3600', v_r; end if;
  v_r := public.calcular_preco_v7_em('entrega_pf','moto',null,10000,0,
    ((v_dia+time '19:00') at time zone 'America/Sao_Paulo'), true, false, false);
  if (v_r->>'preco_final_centavos')::bigint <> 3960 then
    raise exception 'teste ida_volta pico % esperado 3960', v_r; end if;
  v_r := public.calcular_preco_v7_em('entrega_pf','moto',null,10000,20,
    ((v_dia+time '19:00') at time zone 'America/Sao_Paulo'), true, false, false);
  if (v_r->>'preco_final_centavos')::bigint <> 3564 then
    raise exception 'teste ida_volta fidelidade+pico % esperado 3564', v_r; end if;
  v_r := public.calcular_preco_v7_em('entrega_pf','moto',null,1000,0,
    ((v_dia+time '16:00') at time zone 'America/Sao_Paulo'), true, false, false);
  if (v_r->>'preco_final_centavos')::bigint <> 800 then
    raise exception 'teste ida_volta minimo % esperado 800', v_r; end if;
  begin
    perform public.calcular_preco_v7_em('corrida','moto',null,10000,0,
      ((v_dia+time '16:00') at time zone 'America/Sao_Paulo'), true, false, false);
    raise exception 'teste: ida e volta em corrida nao bloqueou';
  exception when others then
    if sqlerrm not like '%ida_volta_somente_entrega%' then raise; end if;
  end;
  raise notice 'ida_volta math ok: 3600 / pico 3960 / fidelidade+pico 3564 / minimo 800';

  -- ===== usuarios ficticios =====
  insert into public.pessoa (auth_user_id, nome)
    values (v_pass_auth, 'Passageira Ficticia 123') returning id into v_pessoa_pass;
  insert into public.perfil_passageiro (pessoa_id, email_login)
    values (v_pessoa_pass, 'ficticia123@teste.local') returning id into v_perfil_pass;
  insert into public.carteira (perfil_passageiro_id, tipo) values (v_perfil_pass,'passageiro');
  insert into public.pessoa (auth_user_id, nome)
    values (v_prof_auth, 'Profissional Ficticio 123') returning id into v_pessoa_prof;
  insert into public.perfil_profissional
    (pessoa_id, whatsapp_login, categoria, situacao_aprovacao, online)
    values (v_pessoa_prof, '5511999990123', 'motoboy', 'aprovado', true)
    returning id into v_perfil_prof;
  insert into public.carteira (perfil_profissional_id, tipo, saldo_centavos)
    values (v_perfil_prof, 'profissional', 10000) returning id into v_cart_prof;
  insert into public.presenca_profissional (profissional_id, online, posicao, precisao_m)
    values (v_perfil_prof, true,
      st_setsrid(st_makepoint(-46.5333,-23.4538),4326)::geography, 5);
  select auth_user_id into v_admin_auth from public.admin_usuario
    where papel='administrador' and ativo order by criado_em limit 1;

  -- ===== multi-paradas + GPS passageiro + ida e volta =====
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', v_pass_auth, 'role','authenticated')::text, true);
  v_r := public.criar_solicitacao_v7('entrega_pf','moto',null,
    'Retirada ficticia','Destino 3 ficticio',
    -23.4538,-46.5333,-23.4356,-46.4731, 12000,
    'teste-123-'||txid_current()::text, 'Caixa ficticia', 1000, null,
    true,
    '[{"endereco_texto":"Destino 1 ficticio","lat":-23.4500,"lng":-46.5200},
      {"endereco_texto":"Destino 2 ficticio","lat":-23.4400,"lng":-46.5000},
      {"endereco_texto":"Destino 3 ficticio","lat":-23.4356,"lng":-46.4731}]'::jsonb,
    -23.4539,-46.5334, 4);
  v_sol := (v_r->>'solicitacao_id')::uuid;
  v_preco := (v_r->>'preco_final_centavos')::bigint;
  if jsonb_array_length(v_r->'paradas') <> 3 then
    raise exception 'teste: paradas % esperado 3', v_r; end if;
  if not exists (select 1 from public.solicitacao where id=v_sol
      and ida_volta and passageiro_precisao_m=4) then
    raise exception 'teste: ida_volta/GPS passageiro nao gravados'; end if;
  select array_agg((p->>'parada_id')::uuid order by (p->>'ordem')::int)
    into v_ids from jsonb_array_elements(v_r->'paradas') p;

  -- designa profissional (simula aceite) e reordena: preco intacto
  update public.solicitacao set profissional_id=v_perfil_prof, situacao='aceita',
    aceita_em=now() where id=v_sol;
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', v_prof_auth, 'role','authenticated')::text, true);
  v_r := public.reordenar_paradas(v_sol, array[v_ids[3], v_ids[1], v_ids[2]]);
  if (v_r->>'preco_final_centavos')::bigint <> v_preco then
    raise exception 'teste: reordenar mudou preco % <> %', v_r, v_preco; end if;
  if (v_r->'paradas'->0->>'endereco_texto') <> 'Destino 3 ficticio' then
    raise exception 'teste: ordem nova errada %', v_r->'paradas'; end if;
  if not exists (select 1 from public.evento_solicitacao
      where solicitacao_id=v_sol and tipo_evento='paradas_reordenadas') then
    raise exception 'teste: evento paradas_reordenadas ausente'; end if;
  -- acompanhamento mostra GPS passageiro + paradas + distancia profissional
  v_r := public.acompanhamento_solicitacao(v_sol);
  if (v_r->>'passageiro_precisao_m')::int <> 4
     or jsonb_array_length(v_r->'paradas') <> 3
     or (v_r->>'distancia_profissional_retirada_m') is null then
    raise exception 'teste: acompanhamento incompleto %', v_r; end if;
  raise notice 'multi-paradas + reordenacao (preco intacto %) ok', v_preco;

  -- ===== empresa + contrato: CPF invalido bloqueia, valido registra =====
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', v_pass_auth, 'role','authenticated')::text, true);
  v_r := public.criar_empresa_teste('Empresa Ficticia 123 LTDA','Ficticia 123',
    '11.222.333/0001-81');
  v_empresa := (v_r->>'empresa_id')::uuid;
  begin
    perform public.registrar_solicitacao_contrato_v7(
      '{"nome":"Empresa Ficticia 123 LTDA","cpf_cnpj":"11.222.333/0001-82",
        "rua":"Rua Ficticia","numero":"100","bairro":"Centro",
        "cidade":"Guarulhos","uf":"SP","cep":"07000-000",
        "representante":"Representante Ficticio"}'::jsonb,
      '{"nome":"Contratado Ficticio","nacionalidade":"brasileiro",
        "estado_civil":"solteiro","cpf_cnpj":"529.982.247-25",
        "rua":"Rua Ficticia","numero":"200","bairro":"Centro",
        "cidade":"Guarulhos","uf":"SP","cep":"07000000"}'::jsonb);
    raise exception 'teste: CNPJ invalido nao bloqueou';
  exception when others then
    if sqlerrm not like '%cpf_cnpj_invalido%' then raise; end if;
  end;
  begin
    perform public.registrar_solicitacao_contrato_v7(
      '{"nome":"Empresa Ficticia 123 LTDA","cpf_cnpj":"11.222.333/0001-81",
        "rua":"Rua Ficticia","numero":"100","bairro":"Centro",
        "cidade":"Guarulhos","uf":"SP","cep":"123",
        "representante":"Representante Ficticio"}'::jsonb,
      '{"nome":"Contratado Ficticio","nacionalidade":"brasileiro",
        "estado_civil":"solteiro","cpf_cnpj":"529.982.247-25",
        "rua":"Rua Ficticia","numero":"200","bairro":"Centro",
        "cidade":"Guarulhos","uf":"SP","cep":"07000000"}'::jsonb);
    raise exception 'teste: CEP invalido nao bloqueou';
  exception when others then
    if sqlerrm not like '%cep_invalido%' then raise; end if;
  end;
  v_r := public.registrar_solicitacao_contrato_v7(
    '{"nome":"Empresa Ficticia 123 LTDA","cpf_cnpj":"11.222.333/0001-81",
      "rua":"Rua Ficticia","numero":"100","bairro":"Centro",
      "cidade":"Guarulhos","uf":"SP","cep":"07000-000",
      "representante":"Representante Ficticio"}'::jsonb,
    '{"nome":"Contratado Ficticio","nacionalidade":"brasileiro",
      "estado_civil":"solteiro","cpf_cnpj":"529.982.247-25",
      "rua":"Rua Ficticia","numero":"200","bairro":"Centro",
      "cidade":"Guarulhos","uf":"SP","cep":"07000000"}'::jsonb,
    'Entregas ficticias', '10/mes');
  v_r := public.meu_contrato_solicitacao((v_r->>'solicitacao_contrato_id')::uuid);
  if v_r->'contratante'->>'representante' <> 'Representante Ficticio'
     or v_r->'contratado'->>'estado_civil' <> 'solteiro' then
    raise exception 'teste: meu_contrato_solicitacao incompleto %', v_r; end if;
  raise notice 'contrato: CNPJ/CEP invalidos bloqueados, cadastro completo ok';

  -- ===== entrega empresarial sem contrato: individual + aviso, criada =====
  v_r := public.criar_solicitacao_empresa_v7('economica','moto',
    'Empresa ficticia','Cliente ficticio',
    -23.4538,-46.5333,-23.4356,-46.4731, 10000,
    'teste-123-emp-'||txid_current()::text, 'Documento ficticio', 500);
  if v_r->>'forma_pagamento' <> 'individual'
     or v_r->>'aviso' <> 'sem_contrato_ativo_pagamento_individual'
     or v_r->>'situacao' <> 'criada'
     or (v_r->>'faturamento_contrato')::boolean then
    raise exception 'teste: empresa sem contrato errado %', v_r; end if;
  -- com contrato ativo: fatura pelo contrato
  insert into public.contrato_empresarial (empresa_id, situacao,
    modalidades_autorizadas, limite_credito_centavos, dia_fechamento,
    prazo_pagamento_dias, vencimento_regra, vigencia_inicio)
  values (v_empresa, 'ativo', array['economica','normal'], 100000, '1', 7,
    'ficticio', current_date);
  v_r := public.criar_solicitacao_empresa_v7('economica','moto',
    'Empresa ficticia','Cliente ficticio 2',
    -23.4538,-46.5333,-23.4356,-46.4731, 10000,
    'teste-123-emp2-'||txid_current()::text, 'Documento ficticio', 500,
    false,
    '[{"endereco_texto":"Cliente ficticio 2","lat":-23.4356,"lng":-46.4731},
      {"endereco_texto":"Cliente ficticio 3","lat":-23.4300,"lng":-46.4600}]'::jsonb);
  if v_r->>'forma_pagamento' <> 'contrato'
     or not (v_r->>'faturamento_contrato')::boolean
     or v_r->>'aviso' is not null or v_r->>'situacao' <> 'criada' then
    raise exception 'teste: empresa com contrato errado %', v_r; end if;
  raise notice 'empresa: sem contrato individual+aviso; com contrato fatura; criada (sem auto-concluir)';

  -- ===== resgate: idempotente, insuficiente bloqueia, aprova e paga =====
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', v_prof_auth, 'role','authenticated')::text, true);
  v_resumo := public.minha_carteira_resumo();
  if (v_resumo->>'disponivel_centavos')::bigint <> 10000 then
    raise exception 'teste: resumo inicial %', v_resumo; end if;
  v_r := public.solicitar_resgate(4000, 'teste-123-resgate');
  v_resgate := (v_r->>'resgate_id')::uuid;
  v_r := public.solicitar_resgate(4000, 'teste-123-resgate');
  if not (v_r->>'repetida')::boolean
     or (v_r->>'resgate_id')::uuid <> v_resgate then
    raise exception 'teste: resgate nao idempotente %', v_r; end if;
  begin
    perform public.solicitar_resgate(7000, 'teste-123-resgate-2');
    raise exception 'teste: resgate acima do disponivel nao bloqueou';
  exception when others then
    if sqlerrm not like '%saldo_disponivel_insuficiente%' then raise; end if;
  end;
  v_resumo := public.minha_carteira_resumo();
  if (v_resumo->>'pendente_resgate_centavos')::bigint <> 4000
     or (v_resumo->>'disponivel_centavos')::bigint <> 6000 then
    raise exception 'teste: resumo com pendente %', v_resumo; end if;
  -- nao-admin nao aprova
  begin
    perform public.aprovar_resgate(v_resgate, true);
    raise exception 'teste: nao-admin aprovou resgate';
  exception when others then
    if sqlerrm not like '%somente_admin%' then raise; end if;
  end;
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', v_admin_auth, 'role','authenticated')::text, true);
  v_r := public.aprovar_resgate(v_resgate, true, 'teste ficticio');
  v_r := public.pagar_resgate(v_resgate, 'pix');
  if (v_r->>'saldo_apos_centavos')::bigint <> 6000 then
    raise exception 'teste: pagar resgate saldo % esperado 6000', v_r; end if;
  v_r := public.pagar_resgate(v_resgate, 'pix');
  if not (v_r->>'repetida')::boolean then
    raise exception 'teste: pagar resgate nao idempotente %', v_r; end if;
  if (select saldo_centavos from public.carteira where id=v_cart_prof) <> 6000
     or (select count(*) from public.movimentacao_financeira
         where carteira_id=v_cart_prof and tipo='debito') <> 1 then
    raise exception 'teste: debito do resgate duplicado ou saldo errado'; end if;
  raise notice 'resgate: idempotente, insuficiente bloqueado, aprovado e pago 1 vez (saldo 6000)';
  raise notice 'TESTES 123 OK';
end $$;
rollback;
