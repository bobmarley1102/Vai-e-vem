-- Testes da 122 (somente teste, sem dados reais).
-- Executados em 2026-12-15 via helper do conector Supabase (projeto de teste).
-- Parte 1: calculo simulado (instante/chuva simulados, nada gravado).
-- Base: corrida moto 10.835 m = 2.167 centavos sem dinamica.
-- Esperado: sem dinamica 2167 | pico 2384 | chuva 2492 | pico+chuva teto 25% 2709.
with base as (select (now() at time zone 'America/Sao_Paulo')::date + 1 as dia)
select caso, (r->>'preco_final_centavos')::bigint as centavos,
       (r->>'dinamica_percentual')::numeric as dinamica_pct, esperado,
       ((r->>'preco_final_centavos')::bigint = esperado) as ok
from base, lateral (values
 ('sem dinamica 12h chuva off', public.calcular_preco_em('corrida','moto',null,10835,0, ((dia+time '12:00') at time zone 'America/Sao_Paulo'), false, false), 2167),
 ('pico 19h19 chuva off', public.calcular_preco_em('corrida','moto',null,10835,0, ((dia+time '19:19') at time zone 'America/Sao_Paulo'), false, false), 2384),
 ('chuva 12h sem pico', public.calcular_preco_em('corrida','moto',null,10835,0, ((dia+time '12:00') at time zone 'America/Sao_Paulo'), true, false), 2492),
 ('pico+chuva teto 25', public.calcular_preco_em('corrida','moto',null,10835,0, ((dia+time '19:19') at time zone 'America/Sao_Paulo'), true, false), 2709),
 ('pico manha 08h', public.calcular_preco_em('corrida','moto',null,10835,0, ((dia+time '08:00') at time zone 'America/Sao_Paulo'), false, false), 2384),
 ('fidelidade 20+ pico', public.calcular_preco_em('corrida','moto',null,10835,20, ((dia+time '19:19') at time zone 'America/Sao_Paulo'), false, false), 2145),
 ('urgente tabela pico+chuva 10km', public.calcular_preco_em('entrega_empresarial','moto','urgente',10000,0, ((dia+time '19:19') at time zone 'America/Sao_Paulo'), true, false), 4375),
 ('urgente negociado sem dinamica 10km', public.calcular_preco_em('entrega_empresarial','moto','urgente',10000,0, ((dia+time '19:19') at time zone 'America/Sao_Paulo'), true, true), 3500),
 ('entrega pf minimo 1km 12h', public.calcular_preco_em('entrega_pf','moto',null,1000,0, ((dia+time '12:00') at time zone 'America/Sao_Paulo'), false, false), 800)
) as v(caso, r, esperado);

-- Parte 2: previa x confirmacao + ligar chuva como admin + nao-admin
-- barrado, tudo em transacao com ROLLBACK (nada fica gravado).
begin;
do $$
declare v_admin_auth uuid; v_prev jsonb; v_criada jsonb; v_estado jsonb;
  v_toggle jsonb; v_prev_chuva jsonb; v_esperado bigint; v_hora time;
begin
  select auth_user_id into v_admin_auth from public.admin_usuario
    where papel='administrador' and ativo order by criado_em limit 1;
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', v_admin_auth, 'role','authenticated')::text, true);
  if not public.eh_admin() then raise exception 'teste: admin nao reconhecido'; end if;

  -- previa (so final+versoes) x confirmacao: mesmo preco
  v_prev := public.prever_preco('corrida','moto',null,10835);
  if v_prev ? 'dinamica_percentual' or v_prev ? 'fidelidade_desconto_centavos' then
    raise exception 'teste: previa vazou abertura %', v_prev; end if;
  v_criada := public.criar_solicitacao('corrida','moto',null,
    'Origem teste 122','Destino teste 122',-23.4538,-46.5333,-23.4356,-46.4731,
    10835,'teste-122-'||txid_current()::text,null,null,1);
  if (v_criada->>'preco_final_centavos')::bigint
     <> (v_prev->>'preco_final_centavos')::bigint then
    raise exception 'teste: previa % <> confirmacao %', v_prev, v_criada; end if;
  raise notice 'previa=confirmacao=%', v_prev->>'preco_final_centavos';

  -- estado inicial desligado; ligar chuva (admin) + auditoria
  v_estado := public.estado_dinamica();
  if (v_estado->>'chuva_manual_ativa')::boolean then
    raise exception 'teste: chuva deveria comecar desligada %', v_estado; end if;
  v_toggle := public.definir_chuva_manual(true);
  if not (v_toggle->>'chuva_manual_ativa')::boolean
     or (v_toggle->>'repetida')::boolean then
    raise exception 'teste: ligar chuva falhou %', v_toggle; end if;
  if not exists (select 1 from public.auditoria
      where acao='definir_chuva_manual'
        and (resumo_depois->>'chuva_manual_ativa')::boolean) then
    raise exception 'teste: auditoria da chuva ausente'; end if;
  v_estado := public.estado_dinamica();
  if not (v_estado->>'chuva_manual_ativa')::boolean then
    raise exception 'teste: estado nao mostra chuva ligada %', v_estado; end if;
  -- repetida nao cria versao nova
  v_toggle := public.definir_chuva_manual(true);
  if not (v_toggle->>'repetida')::boolean then
    raise exception 'teste: segunda ligacao deveria ser repetida %', v_toggle; end if;

  -- previa com chuva: pico(10)+chuva(15)=teto25 no pico; so chuva fora
  v_hora := (now() at time zone 'America/Sao_Paulo')::time;
  v_esperado := case when (v_hora>='07:00' and v_hora<'09:00')
                          or (v_hora>='17:00' and v_hora<'20:00')
                     then 2709 else 2492 end;
  v_prev_chuva := public.prever_preco('corrida','moto',null,10835);
  if (v_prev_chuva->>'preco_final_centavos')::bigint <> v_esperado then
    raise exception 'teste: previa com chuva % esperado % (hora SP %)',
      v_prev_chuva, v_esperado, v_hora; end if;
  raise notice 'previa com chuva=% esperado=%', v_prev_chuva->>'preco_final_centavos', v_esperado;

  -- nao-admin nao liga/desliga nem ve estado
  perform set_config('request.jwt.claims',
    jsonb_build_object('sub', gen_random_uuid(), 'role','authenticated')::text, true);
  begin
    perform public.definir_chuva_manual(false);
    raise exception 'teste: nao-admin conseguiu desligar a chuva';
  exception when others then
    if sqlerrm not like '%somente_admin%' then raise; end if;
  end;
  begin
    perform public.estado_dinamica();
    raise exception 'teste: nao-admin viu estado_dinamica';
  exception when others then
    if sqlerrm not like '%somente_admin%' then raise; end if;
  end;
end $$;
rollback;

-- Parte 3 (executada separada, transacoes reais de teste): ligar a chuva
-- gerou dinamica v3 + auditoria e previa no pico de 2709; desligar gerou
-- v4 + auditoria. Estado final deixado: chuva DESLIGADA (v4), auditoria
-- preservada, previa real as 19h22 (pico, sem chuva) = 2384.
