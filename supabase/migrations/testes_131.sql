-- Testes 131 v13: ficticios, rollback total. Somente Supabase de teste.
begin;
do $$
declare
  a_prof uuid := gen_random_uuid();
  a_outro uuid := gen_random_uuid();
  v_pessoa uuid; v_prof uuid; v_r jsonb; v_n integer; v_admin_auth uuid;
begin
  insert into public.pessoa(auth_user_id,nome) values(a_prof,'Prof Ficticio 131')
    returning id into v_pessoa;
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,
    situacao_aprovacao,online,preferencia_servico)
    values(v_pessoa,'5511900000131','motoboy','em_analise',false,'ambos')
    returning id into v_prof;

  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_prof,'role','authenticated')::text,true);

  -- RG/CPF/comprovante + CNH/CRLV registrados pendentes
  v_r := public.registrar_documentos_profissional_v13(
    '12.345.678-9','529.982.247-25','Rua Ficticia, 100 - Guarulhos/SP');
  if not (v_r->>'registrado')::boolean then
    raise exception 'teste131: documentos nao registrados'; end if;
  select count(*) into v_n from public.documento_profissional
   where profissional_id = v_prof and situacao_analise = 'pendente';
  if v_n <> 5 then raise exception 'teste131: esperava 5 documentos, veio %', v_n; end if;
  -- repetir nao duplica
  perform public.registrar_documentos_profissional_v13(
    '12.345.678-9','529.982.247-25','Rua Ficticia, 100 - Guarulhos/SP');
  select count(*) into v_n from public.documento_profissional
   where profissional_id = v_prof;
  if v_n <> 5 then raise exception 'teste131: duplicou documento (%)', v_n; end if;

  -- CPF invalido recusado
  begin
    perform public.registrar_documentos_profissional_v13(
      '12.345.678-9','111.111.111-11','Rua Ficticia, 100');
    raise exception 'teste131: cpf repetido aceito';
  exception when others then
    if sqlerrm <> 'cpf_invalido' then raise; end if;
  end;

  -- placa de exemplo recusada
  begin
    perform public.cadastrar_veiculo_v12('moto','ABC1D23','Honda','Azul',2026,true);
    raise exception 'teste131: placa de exemplo aceita';
  exception when others then
    if sqlerrm <> 'placa_exemplo_nao_permitida' then raise; end if;
  end;

  -- nao-admin nao ve painel admin
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_outro,'role','authenticated')::text,true);
  begin
    perform public.admin_resumo_v13();
    raise exception 'teste131: nao-admin viu resumo admin';
  exception when others then
    if sqlerrm <> 'somente_admin' then raise; end if;
  end;
  begin
    perform public.admin_listar_profissionais_v13();
    raise exception 'teste131: nao-admin listou profissionais';
  exception when others then
    if sqlerrm <> 'somente_admin' then raise; end if;
  end;

  -- admin ve resumo/listas/tarifas e atualiza tarifa (rollback no fim)
  select auth_user_id into v_admin_auth from public.admin_usuario
   where papel = 'administrador' and ativo order by criado_em limit 1;
  if v_admin_auth is not null then
    perform set_config('request.jwt.claims',
      jsonb_build_object('sub',v_admin_auth,'role','authenticated')::text,true);
    v_r := public.admin_resumo_v13();
    if v_r->>'pedidos_hoje' is null then
      raise exception 'teste131: resumo sem pedidos_hoje'; end if;
    v_r := public.admin_listar_profissionais_v13();
    if not exists (select 1 from jsonb_array_elements(v_r->'profissionais') x
                    where x->>'nome' = 'Prof Ficticio 131'
                      and x->>'cpf_mascarado' like '***%25') then
      raise exception 'teste131: profissional ficticio/cpf mascarado ausente';
    end if;
    v_r := public.admin_listar_empresas_v13();
    if v_r->'empresas' is null then raise exception 'teste131: empresas nulo'; end if;
    v_r := public.admin_estado_tarifas_v13();
    if (v_r->'tarifas'->>'corrida_moto_centavos_km')::bigint <> 200 then
      raise exception 'teste131: tarifa moto inesperada %',
        v_r->'tarifas'->>'corrida_moto_centavos_km'; end if;
    v_r := public.admin_atualizar_tarifas_v13(
      jsonb_build_object('corrida_moto_centavos_km', 200));
    if not (v_r->>'repetida')::boolean then
      raise exception 'teste131: tarifa igual deveria ser repetida'; end if;
  end if;

  raise notice 'testes_131 OK';
end $$;
rollback;
