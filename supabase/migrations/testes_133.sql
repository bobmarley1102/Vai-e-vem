-- Testes 133 v17: ficticios, rollback total. Somente Supabase de teste.
begin;
do $$
declare
  a_cli uuid := gen_random_uuid();
  a_prof uuid := gen_random_uuid();
  a_outro uuid := gen_random_uuid();
  v_cli_pessoa uuid; v_cli_pass uuid;
  v_prof_pessoa uuid; v_prof uuid;
  v_empresa uuid; v_sc uuid; v_sol uuid; v_r jsonb; v_n integer;
  v_admin_auth uuid; v_foto text :=
    'data:image/jpeg;base64,' || repeat('A', 200);
begin
  insert into public.pessoa(auth_user_id,nome) values(a_cli,'Cliente Ficticio 133')
    returning id into v_cli_pessoa;
  insert into public.perfil_passageiro(pessoa_id,email_login)
    values(v_cli_pessoa,'cliente133@exemplo.invalid') returning id into v_cli_pass;
  insert into public.pessoa(auth_user_id,nome) values(a_prof,'Prof Ficticio 133')
    returning id into v_prof_pessoa;
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,
    situacao_aprovacao,online,preferencia_servico)
    values(v_prof_pessoa,'5511900000133','motoboy','aprovado',true,'ambos')
    returning id into v_prof;
  insert into public.empresa(razao_social,responsavel_perfil_id)
    values('Empresa Ficticia 133',v_cli_pass) returning id into v_empresa;

  -- foto de perfil: salva, le, invalida recusada
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_cli,'role','authenticated')::text,true);
  v_r := public.salvar_minha_foto_perfil(v_foto);
  if not (v_r->>'foto_salva')::boolean then
    raise exception 'teste133: foto nao salva'; end if;
  v_r := public.minha_foto_perfil();
  if v_r->>'foto_perfil_data_url' <> v_foto then
    raise exception 'teste133: foto nao lida'; end if;
  begin
    perform public.salvar_minha_foto_perfil('https://exemplo.invalid/x.jpg');
    raise exception 'teste133: foto externa aceita';
  exception when others then
    if sqlerrm <> 'foto_perfil_invalida' then raise; end if;
  end;

  -- solicitacao de contrato aparece, repetir nao duplica pendente
  v_r := public.registrar_solicitacao_contrato_v10(jsonb_build_object(
    'nome','Empresa Ficticia 133','cpf_cnpj','529.982.247-25',
    'nacionalidade','brasileira','estado_civil','solteiro',
    'rua','Rua Ficticia','numero','100','bairro','Centro',
    'cidade','Guarulhos','uf','SP','cep','07000-000',
    'representante','Representante Ficticio'), v_empresa);
  v_sc := (v_r->>'solicitacao_contrato_id')::uuid;
  v_r := public.registrar_solicitacao_contrato_v10(jsonb_build_object(
    'nome','Empresa Ficticia 133','cpf_cnpj','529.982.247-25',
    'nacionalidade','brasileira','estado_civil','solteiro',
    'rua','Rua Ficticia','numero','100','bairro','Centro',
    'cidade','Guarulhos','uf','SP','cep','07000-000',
    'representante','Representante Ficticio'), v_empresa);
  if not (v_r->>'repetida')::boolean
     or (v_r->>'solicitacao_contrato_id')::uuid <> v_sc then
    raise exception 'teste133: contrato pendente duplicou %', v_r; end if;
  select count(*) into v_n from public.solicitacao_contrato
   where empresa_id = v_empresa and situacao in ('solicitado','em_analise');
  if v_n <> 1 then raise exception 'teste133: pendentes=%', v_n; end if;

  -- nao-admin nao decide nem lista empresas admin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_outro,'role','authenticated')::text,true);
  begin
    perform public.admin_decidir_contrato_v17(v_sc,true,50000,null);
    raise exception 'teste133: nao-admin aceitou contrato';
  exception when others then
    if sqlerrm <> 'somente_admin' then raise; end if;
  end;
  begin
    perform public.admin_listar_empresas_v17();
    raise exception 'teste133: nao-admin listou empresas';
  exception when others then
    if sqlerrm <> 'somente_admin' then raise; end if;
  end;

  -- admin ve solicitacao, aceita com limite, novo limite, resumo pendentes
  select auth_user_id into v_admin_auth from public.admin_usuario
   where papel = 'administrador' and ativo order by criado_em limit 1;
  if v_admin_auth is null then
    raise exception 'teste133: sem admin no teste'; end if;
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',v_admin_auth,'role','authenticated')::text,true);
  v_r := public.admin_listar_empresas_v17();
  if not exists (select 1
      from jsonb_array_elements(v_r->'solicitacoes_contrato') x
      where (x->>'solicitacao_contrato_id')::uuid = v_sc
        and x->'contratante'->>'nome' = 'Empresa Ficticia 133'
        and x->'contratante'->>'representante' = 'Representante Ficticio') then
    raise exception 'teste133: solicitacao nao aparece no painel'; end if;
  if (v_r->>'contratos_pendentes')::integer < 1 then
    raise exception 'teste133: pendentes nao contados'; end if;
  v_r := public.admin_decidir_contrato_v17(v_sc,true,50000,null);
  if v_r->>'situacao' <> 'aprovado'
     or (v_r->>'limite_credito_centavos')::bigint <> 50000 then
    raise exception 'teste133: aceitar/limite errado %', v_r; end if;
  if not exists (select 1 from public.contrato_empresarial
      where empresa_id = v_empresa and situacao = 'ativo'
        and limite_credito_centavos = 50000
        and modalidades_autorizadas @> array['economica','normal','urgente']) then
    raise exception 'teste133: contrato ativo nao criado'; end if;
  v_r := public.admin_definir_limite_contrato_v17(v_empresa,75000);
  if (v_r->>'limite_credito_centavos')::bigint <> 75000 then
    raise exception 'teste133: novo limite errado %', v_r; end if;
  -- recusar aprovado nao pode
  begin
    perform public.admin_decidir_contrato_v17(v_sc,false,null,null);
    raise exception 'teste133: recusou aprovado';
  exception when others then
    if sqlerrm <> 'contrato_ja_aprovado' then raise; end if;
  end;

  -- servico: cliente nome/foto p/ profissional; espera para na retomada
  insert into public.solicitacao(
    tipo,veiculo,solicitado_por,solicitante_passageiro_id,profissional_id,
    origem_texto,destino_texto,origem_posicao,destino_posicao,
    distancia_rota_m,preco_final_centavos,valor_profissional_centavos,
    situacao,espera_tipo,chegou_em,coletou_embarcou_em,chave_idempotencia,
    regra_tarifaria_versao,forma_pagamento)
  values('entrega_pf','moto',v_cli_pessoa,v_cli_pass,v_prof,
    'Origem Ficticia 133','Destino Ficticio 133',
    st_setsrid(st_makepoint(-46.5333,-23.4538),4326)::geography,
    st_setsrid(st_makepoint(-46.4731,-23.4356),4326)::geography,
    5000,2000,2000,'em_andamento','entrega',
    now() - interval '130 minutes', now() - interval '120 minutes',
    'teste133-' || txid_current()::text,17,'individual')
  returning id into v_sol;
  insert into public.medicao_espera(solicitacao_id,inicio_em,minutos_gratis,espera_tipo)
  values(v_sol, now() - interval '130 minutes', 2, 'entrega');

  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_prof,'role','authenticated')::text,true);
  v_r := public.detalhe_pedido_v12(v_sol);
  if v_r->>'cliente_nome' <> 'Cliente Ficticio 133' then
    raise exception 'teste133: nome cliente ausente %', v_r->>'cliente_nome'; end if;
  if v_r->>'cliente_foto_data_url' <> v_foto then
    raise exception 'teste133: foto cliente ausente'; end if;
  if not (v_r->>'espera_encerrada')::boolean then
    raise exception 'teste133: espera deveria estar encerrada'; end if;
  if (v_r->>'espera_segundos_medidos')::integer <> 600 then
    raise exception 'teste133: espera medida errada %',
      v_r->>'espera_segundos_medidos'; end if;
  -- fechar depois nao cobra 130 min: so 10 min medidos, 8 excedentes
  v_r := public.fechar_espera_v11(v_sol);
  if (v_r->>'segundos_medidos')::integer <> 600
     or (v_r->>'segundos_excedentes')::integer <> 480
     or (v_r->>'espera_valor_centavos')::bigint <> 400 then
    raise exception 'teste133: fechar espera estourou %', v_r; end if;
  v_r := public.minhas_solicitacoes_v17();
  if not exists (select 1 from jsonb_array_elements(v_r->'solicitacoes') x
      where (x->>'solicitacao_id')::uuid = v_sol
        and x->>'cliente_nome' = 'Cliente Ficticio 133'
        and x->>'situacao' = 'em_andamento') then
    raise exception 'teste133: lista profissional sem cliente'; end if;

  -- cliente nao recebe nome/foto dele mesmo como "cliente" no detalhe
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_cli,'role','authenticated')::text,true);
  v_r := public.detalhe_pedido_v12(v_sol);
  if v_r->>'cliente_nome' is not null then
    raise exception 'teste133: cliente_nome vazou para cliente'; end if;
  if v_r->>'profissional_nome' <> 'Prof Ficticio 133' then
    raise exception 'teste133: profissional ausente p/ cliente'; end if;

  raise notice 'testes_133 OK';
end $$;
rollback;
