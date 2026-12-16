-- Testes da 124 (somente teste, matematica pura, ROLLBACK).
-- 11379 m moto sem ida e volta: Econ 2162, Normal 3186, Urgente 3983.
-- Com ida e volta (ida modalidade + volta 180/km): 4210 / 5234 / 6031.
begin;
do $$
declare
  v_dia date := (now() at time zone 'America/Sao_Paulo')::date + 1;
  v_12 timestamptz; v_19 timestamptz; v_r jsonb;
  procedure_dummy int;
begin
  v_12 := (v_dia + time '16:00') at time zone 'America/Sao_Paulo';
  v_19 := (v_dia + time '19:00') at time zone 'America/Sao_Paulo';

  -- moto 11379 m, sem ida e volta, sem dinamica
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','economica',11379,0,v_12,false,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 2162 then raise exception 'econ moto % esperado 2162', v_r; end if;
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','normal',11379,0,v_12,false,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 3186 then raise exception 'normal moto % esperado 3186', v_r; end if;
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','urgente',11379,0,v_12,false,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 3983 then raise exception 'urgente moto % esperado 3983', v_r; end if;

  -- moto 11379 m COM ida e volta: modalidades diferentes
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','economica',11379,0,v_12,true,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 4210 then raise exception 'econ iv % esperado 4210', v_r; end if;
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','normal',11379,0,v_12,true,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 5234 then raise exception 'normal iv % esperado 5234', v_r; end if;
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','urgente',11379,0,v_12,true,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 6031 then raise exception 'urgente iv % esperado 6031', v_r; end if;

  -- carro 10000 m sem/com ida e volta
  v_r := public.calcular_preco_v7_em('entrega_empresarial','carro','economica',10000,0,v_12,false,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 2500 then raise exception 'econ carro % esperado 2500', v_r; end if;
  v_r := public.calcular_preco_v7_em('entrega_empresarial','carro','normal',10000,0,v_12,false,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 3500 then raise exception 'normal carro % esperado 3500', v_r; end if;
  v_r := public.calcular_preco_v7_em('entrega_empresarial','carro','urgente',10000,0,v_12,true,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 6000 then raise exception 'urgente carro iv % esperado 6000', v_r; end if;

  -- pico +10% na Normal; pico+chuva teto 25% na Economica
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','normal',11379,0,v_19,false,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 3505 then raise exception 'normal pico % esperado 3505', v_r; end if;
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','economica',11379,0,v_19,false,true,false);
  if (v_r->>'preco_final_centavos')::bigint <> 2703 then raise exception 'econ teto % esperado 2703', v_r; end if;
  if (v_r->>'dinamica_percentual')::numeric <> 25 then raise exception 'teto % esperado 25', v_r; end if;

  -- Urgente negociado: sem dinamica mesmo pico+chuva
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','urgente',11379,0,v_19,false,true,true);
  if (v_r->>'preco_final_centavos')::bigint <> 3983 then raise exception 'urgente negociado % esperado 3983', v_r; end if;

  -- v11: fidelidade empresarial aplicada 0/5/8 teto 8 (100 pedidos = 8%)
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','normal',11379,100,v_12,false,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 2931 then raise exception 'fidelidade empresarial v11 % esperado 2931', v_r; end if;
  if (v_r->>'fidelidade_desconto_centavos')::bigint <> 255 then raise exception 'desconto empresarial v11 % esperado 255', v_r; end if;

  -- minimo empresarial 800 sem/com ida e volta
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','economica',1000,0,v_12,false,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 800 then raise exception 'minimo % esperado 800', v_r; end if;
  v_r := public.calcular_preco_v7_em('entrega_empresarial','moto','economica',1000,0,v_12,true,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 800 then raise exception 'minimo iv % esperado 800', v_r; end if;

  -- PF ida e volta inalterada: 10 km = 3600
  v_r := public.calcular_preco_v7_em('entrega_pf','moto',null,10000,0,v_12,true,false,false);
  if (v_r->>'preco_final_centavos')::bigint <> 3600 then raise exception 'pf iv % esperado 3600', v_r; end if;

  raise notice '124 ok: modalidades diferem sem/com ida e volta, teto, negociado, minimo, fidelidade empresarial v11';
end $$;
rollback;
