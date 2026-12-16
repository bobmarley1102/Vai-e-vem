-- Testes 129 v12: ficticios, rollback total. Somente Supabase de teste.
begin;
do $$
declare
  a_c uuid := gen_random_uuid(); a_p1 uuid := gen_random_uuid();
  a_p2 uuid := gen_random_uuid(); a_p3 uuid := gen_random_uuid();
  a_p4 uuid := gen_random_uuid(); a_s uuid := gen_random_uuid();
  c_pessoa uuid; c_perfil uuid; p1_pessoa uuid; p1 uuid;
  p2_pessoa uuid; p2 uuid; p3_pessoa uuid; p3 uuid; p4_pessoa uuid; p4 uuid;
  s_pessoa uuid; s_pass uuid; s_prof uuid;
  v_r jsonb; v_sol uuid; v_oferta1 uuid; v_oferta2 uuid; v_vei_carro uuid;
  v_preco bigint; v_valor_prof bigint; v_subsidio bigint; v_saldo bigint;
  v_n integer;
begin
  -- cliente com fidelidade PF maxima (20+ concluidos = 10%)
  insert into public.pessoa(auth_user_id,nome) values(a_c,'Cliente Ficticio 129')
    returning id into c_pessoa;
  insert into public.perfil_passageiro(pessoa_id,email_login,pedidos_concluidos)
    values(c_pessoa,'c129@teste.local',25) returning id into c_perfil;
  insert into public.carteira(perfil_passageiro_id,tipo) values(c_perfil,'passageiro');

  -- p1: online, GPS velho (10 min), moto aprovada ativa + carro aprovado salvo
  insert into public.pessoa(auth_user_id,nome) values(a_p1,'Prof Stale 129')
    returning id into p1_pessoa;
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,
    situacao_aprovacao,online,preferencia_servico)
    values(p1_pessoa,'5511900000129','motoboy','aprovado',true,'ambos')
    returning id into p1;
  insert into public.carteira(perfil_profissional_id,tipo) values(p1,'profissional');
  insert into public.veiculo(profissional_id,tipo,placa,ativo,documentos_situacao)
    values(p1,'moto','BBB1B11',true,'aprovado');
  insert into public.veiculo(profissional_id,tipo,placa,ativo,documentos_situacao)
    values(p1,'carro','BBB2B22',false,'aprovado') returning id into v_vei_carro;
  insert into public.presenca_profissional(profissional_id,posicao,online,atualizado_em)
    values(p1, st_setsrid(st_makepoint(-46.5333,-23.4538),4326)::geography,
      true, now() - interval '10 minutes');

  -- p2: online sem posicao nenhuma
  insert into public.pessoa(auth_user_id,nome) values(a_p2,'Prof Sem GPS 129')
    returning id into p2_pessoa;
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,
    situacao_aprovacao,online,preferencia_servico)
    values(p2_pessoa,'5511900000130','motoboy','aprovado',true,'ambos')
    returning id into p2;
  insert into public.carteira(perfil_profissional_id,tipo) values(p2,'profissional');
  insert into public.veiculo(profissional_id,tipo,placa,ativo,documentos_situacao)
    values(p2,'moto','CCC1C11',true,'aprovado');
  insert into public.presenca_profissional(profissional_id,online,atualizado_em)
    values(p2,true,now() - interval '2 hours');

  -- p3: preferencia so entregas (incompativel com corrida)
  insert into public.pessoa(auth_user_id,nome) values(a_p3,'Prof Entregas 129')
    returning id into p3_pessoa;
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,
    situacao_aprovacao,online,preferencia_servico)
    values(p3_pessoa,'5511900000131','motoboy','aprovado',true,'entregas')
    returning id into p3;
  insert into public.carteira(perfil_profissional_id,tipo) values(p3,'profissional');
  insert into public.veiculo(profissional_id,tipo,placa,ativo,documentos_situacao)
    values(p3,'moto','DDD1D11',true,'aprovado');
  insert into public.presenca_profissional(profissional_id,posicao,online,atualizado_em)
    values(p3, st_setsrid(st_makepoint(-46.5333,-23.4538),4326)::geography,true,now());

  -- p4: documentos recusados (nao recebe)
  insert into public.pessoa(auth_user_id,nome) values(a_p4,'Prof Docs 129')
    returning id into p4_pessoa;
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,
    situacao_aprovacao,online,preferencia_servico)
    values(p4_pessoa,'5511900000132','motoboy','aprovado',true,'ambos')
    returning id into p4;
  insert into public.carteira(perfil_profissional_id,tipo) values(p4,'profissional');
  insert into public.veiculo(profissional_id,tipo,placa,ativo,documentos_situacao)
    values(p4,'moto','EEE1E11',true,'recusado');
  insert into public.presenca_profissional(profissional_id,posicao,online,atualizado_em)
    values(p4, st_setsrid(st_makepoint(-46.5333,-23.4538),4326)::geography,true,now());

  -- ===== criar corrida: despacho em niveis + fidelidade so do cliente =====
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.criar_solicitacao_v12('corrida','moto',null,
    'Origem Real 129','Destino Real 129',
    -23.4538,-46.5333,-23.5505,-46.6333,10000,'teste129-corrida-1');
  v_sol := (v_r->>'solicitacao_id')::uuid;
  v_preco := (v_r->>'preco_final_centavos')::bigint;
  v_valor_prof := (v_r->>'valor_profissional_centavos')::bigint;
  v_subsidio := (v_r->>'fidelidade_subsidio_centavos')::bigint;
  if v_subsidio <= 0 or v_valor_prof - v_preco <> v_subsidio then
    raise exception 'fidelidade subsidio %', v_r; end if;
  select id into v_oferta1 from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p1 and resposta='pendente';
  select id into v_oferta2 from public.oferta_despacho
   where solicitacao_id=v_sol and profissional_id=p2 and resposta='pendente';
  if v_oferta1 is null then raise exception 'p1 stale nao recebeu oferta'; end if;
  if v_oferta2 is null then raise exception 'p2 sem gps nao recebeu oferta'; end if;
  if exists (select 1 from public.oferta_despacho
              where solicitacao_id=v_sol and profissional_id in (p3,p4)) then
    raise exception 'incompativel recebeu oferta'; end if;
  if (select nivel_despacho from public.oferta_despacho where id=v_oferta1)
       <> 'ampliado' then raise exception 'nivel p1 errado'; end if;
  if (select nivel_despacho from public.oferta_despacho where id=v_oferta2)
       <> 'online_sem_posicao_fresca' then raise exception 'nivel p2 errado'; end if;
  raise notice '1 despacho niveis + fidelidade ok %', v_r;

  -- diagnostico do dono: resumo sem detalhe de terceiros
  v_r := public.diagnostico_despacho_v12(v_sol);
  if not (v_r->'resumo_motivos' ? 'oferta_pendente')
     or (v_r->>'detalhe_somente_admin')::boolean is not true then
    raise exception 'diagnostico %', v_r; end if;

  -- detalhe/tracking/cancelar info + favoritos
  v_r := public.detalhe_pedido_v12(v_sol);
  if v_r->>'origem_texto' <> 'Origem Real 129'
     or not (v_r->>'procurando_profissional')::boolean
     or not (v_r->>'pode_cancelar')::boolean
     or (v_r->>'taxa_se_cancelar_agora_centavos')::bigint <> 0 then
    raise exception 'detalhe %', v_r; end if;
  perform public.salvar_favorito_endereco_v12('Casa 129','Rua Ficticia, 129',
    -23.4538,-46.5333);
  perform public.definir_favorito_profissional_v12(p1,null,true);
  v_r := public.listar_favoritos_v12();
  if jsonb_array_length(v_r->'enderecos') <> 1
     or jsonb_array_length(v_r->'profissionais') <> 1 then
    raise exception 'favoritos %', v_r; end if;
  raise notice '2 diagnostico/detalhe/favoritos ok';

  -- ===== aceite atomico: p1 vence, p2 some =====
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  v_r := public.listar_ofertas_profissional();
  if not exists (select 1 from jsonb_array_elements(v_r->'ofertas') o
                  where (o->>'oferta_id')::uuid = v_oferta1
                    and (o->>'valor_profissional_centavos')::bigint = v_valor_prof) then
    raise exception 'oferta p1 valor cheio %', v_r; end if;
  perform public.responder_oferta(v_oferta1,true);
  if (select resposta from public.oferta_despacho where id=v_oferta2)
       <> 'substituida' then raise exception 'oferta p2 nao sumiu'; end if;
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_p2,'role','authenticated')::text,true);
  begin
    perform public.responder_oferta(v_oferta2,true);
    raise exception 'segundo aceite deveria falhar';
  exception when others then
    if sqlerrm not in ('oferta_nao_pendente','solicitacao_indisponivel') then
      raise; end if;
  end;
  raise notice '3 aceite atomico ok';

  -- servico atual com dados reais + veiculos/troca simples
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_p1,'role','authenticated')::text,true);
  v_r := public.meu_servico_atual_v12();
  if not (v_r->>'tem_servico')::boolean
     or v_r->'servico'->>'origem_texto' <> 'Origem Real 129'
     or v_r->'servico'->'espera_relogio'->>'regra_texto'
          <> '2 min gratis, depois R$ 0,50/min' then
    raise exception 'servico atual %', v_r; end if;
  v_r := public.listar_veiculos_v12();
  if jsonb_array_length(v_r->'veiculos') <> 2 then
    raise exception 'veiculos %', v_r; end if;
  perform public.ativar_veiculo_v12(v_vei_carro);
  if not (select ativo from public.veiculo where id=v_vei_carro) then
    raise exception 'troca veiculo falhou'; end if;
  raise notice '4 servico real + veiculos ok';

  -- ===== concluir: credito cheio + ledger subsidio idempotente =====
  v_r := public.transicao_solicitacao(v_sol,'concluir');
  if (v_r->>'valor_profissional_centavos')::bigint <> v_valor_prof
     or (v_r->>'subsidio_plataforma_centavos')::bigint <> v_subsidio then
    raise exception 'concluir %', v_r; end if;
  select saldo_centavos into v_saldo from public.carteira
   where perfil_profissional_id=p1;
  if v_saldo <> v_valor_prof then
    raise exception 'saldo prof % esperado %', v_saldo, v_valor_prof; end if;
  select count(*) into v_n from public.subsidio_plataforma_ledger
   where solicitacao_id=v_sol and tipo='fidelidade'
     and valor_centavos=v_subsidio;
  if v_n <> 1 then raise exception 'ledger fidelidade %', v_n; end if;
  perform public.transicao_solicitacao(v_sol,'concluir');
  select saldo_centavos into v_saldo from public.carteira
   where perfil_profissional_id=p1;
  if v_saldo <> v_valor_prof then raise exception 'credito duplicado'; end if;
  v_r := public.minha_carteira_v12();
  if jsonb_array_length(v_r->'movimentacoes') <> 1
     or jsonb_array_length(v_r->'subsidios_plataforma') <> 1 then
    raise exception 'carteira real %', v_r; end if;
  raise notice '5 conclusao/ledger/carteira ok';

  -- ===== self-order: mesmo dono cliente+profissional recebe oferta =====
  insert into public.pessoa(auth_user_id,nome) values(a_s,'Self Ficticio 129')
    returning id into s_pessoa;
  insert into public.perfil_passageiro(pessoa_id,email_login)
    values(s_pessoa,'s129@teste.local') returning id into s_pass;
  insert into public.carteira(perfil_passageiro_id,tipo) values(s_pass,'passageiro');
  insert into public.perfil_profissional(pessoa_id,whatsapp_login,categoria,
    situacao_aprovacao,online,preferencia_servico)
    values(s_pessoa,'5511900000133','motoboy','aprovado',true,'ambos')
    returning id into s_prof;
  insert into public.carteira(perfil_profissional_id,tipo) values(s_prof,'profissional');
  insert into public.veiculo(profissional_id,tipo,placa,ativo,documentos_situacao)
    values(s_prof,'moto','FFF1F11',true,'aprovado');
  insert into public.presenca_profissional(profissional_id,online,atualizado_em)
    values(s_prof,true,now() - interval '30 minutes');
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_s,'role','authenticated')::text,true);
  v_r := public.criar_solicitacao_v12('corrida','moto',null,
    'Origem Self 129','Destino Self 129',
    -23.4538,-46.5333,-23.5505,-46.6333,5000,'teste129-self-1');
  v_sol := (v_r->>'solicitacao_id')::uuid;
  if not exists (select 1 from public.oferta_despacho
                  where solicitacao_id=v_sol and profissional_id=s_prof
                    and resposta='pendente') then
    raise exception 'self-order sem oferta %', v_r; end if;
  v_r := public.listar_ofertas_profissional();
  if not exists (select 1 from jsonb_array_elements(v_r->'ofertas') o
                  where (o->>'solicitacao_id')::uuid = v_sol
                    and (o->>'mesmo_dono_teste')::boolean) then
    raise exception 'self oferta nao listada %', v_r; end if;
  -- cancelar gratis antes do aceite/deslocamento
  v_r := public.cancelar_solicitacao_v12(v_sol,'teste 129');
  if (v_r->>'taxa_cancelamento_centavos')::bigint <> 0 then
    raise exception 'cancelar %', v_r; end if;
  raise notice '6 self-order + cancelar ok';

  -- ===== empresa: perfil acessivel apos cadastro, sem contrato =====
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',a_c,'role','authenticated')::text,true);
  v_r := public.minha_empresa_v12();
  if (v_r->>'tem_empresa')::boolean then
    raise exception 'empresa nao deveria existir %', v_r; end if;
  perform public.criar_empresa_teste('Empresa Ficticia 129 LTDA','Ficticia 129',null);
  v_r := public.minha_empresa_v12();
  if not (v_r->>'tem_empresa')::boolean
     or v_r->'empresa'->>'razao_social' <> 'Empresa Ficticia 129 LTDA'
     or (v_r->'credito'->>'tem_contrato_ativo')::boolean
     or v_r->'credito'->'disponivel_centavos' <> 'null'::jsonb then
    raise exception 'minha empresa %', v_r; end if;
  v_r := public.atualizar_minha_empresa_v12(null,'Ficticia 129 Nova',null);
  if v_r->'empresa'->>'nome_fantasia' <> 'Ficticia 129 Nova' then
    raise exception 'atualizar empresa %', v_r; end if;
  raise notice '7 empresa ok';

  -- fidelidade empresarial no calculo: sem_fidelidade > final, teto 8%
  v_r := public.calcular_preco_v10_em('entrega_empresarial','moto','normal',
    10000,25,now(),false,false,false,-23.4538,-46.5333,10,0);
  if (v_r->>'fidelidade_percentual')::numeric <> 8
     or (v_r->>'preco_sem_fidelidade_centavos')::bigint
          <= (v_r->>'preco_final_centavos')::bigint
     or (v_r->>'fidelidade_subsidio_centavos')::bigint
          <> (v_r->>'preco_sem_fidelidade_centavos')::bigint
             - (v_r->>'preco_final_centavos')::bigint then
    raise exception 'fidelidade empresarial calculo %', v_r; end if;
  raise notice '8 fidelidade empresarial calculo ok';
end $$;
rollback;
