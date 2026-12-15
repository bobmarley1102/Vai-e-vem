-- 140: testes de concorrência e idempotência — SOMENTE TESTE
-- NÃO executar em produção nem no Supabase sem autorização expressa.
-- Dados 100% fictícios, transação com rollback.
--
-- Este arquivo prova, em uma sessão, as travas únicas que sustentam a
-- concorrência. A corrida de verdade exige sessões paralelas chamando
-- as funções de servidor quando elas existirem; o roteiro paralelo e
-- os resultados esperados estão em CONCORRENCIA.md. Sem função de
-- servidor, limite empresarial e aceite NÃO devem ser simulados pelo
-- app: o app não tem escrita nessas tabelas.
--
-- Pré-requisito: migrações 000–110 aplicadas no teste autorizado e
-- PostGIS disponível para as coordenadas fictícias abaixo.

begin;
set local row_security = off;

-- Cenário fictício mínimo.
insert into public.pessoa (id, auth_user_id, nome) values
  ('a1111111-1111-1111-1111-111111111111','11111111-1111-1111-1111-111111111111','Cliente Ficticio'),
  ('a3333333-3333-3333-3333-333333333333','33333333-3333-3333-3333-333333333333','Profissional Ficticio 1'),
  ('a5555555-5555-5555-5555-555555555555','55555555-5555-5555-5555-555555555555','Profissional Ficticio 2'),
  ('a4444444-4444-4444-4444-444444444444','44444444-4444-4444-4444-444444444444','Administrador Ficticio');
insert into public.perfil_passageiro (id, pessoa_id, email_login) values
  ('b1111111-1111-1111-1111-111111111111','a1111111-1111-1111-1111-111111111111','cliente@exemplo.invalid');
insert into public.perfil_profissional
  (id, pessoa_id, whatsapp_login, categoria, situacao_aprovacao) values
  ('b3333333-3333-3333-3333-333333333333','a3333333-3333-3333-3333-333333333333','5500000000003','motoboy','aprovado'),
  ('b5555555-5555-5555-5555-555555555555','a5555555-5555-5555-5555-555555555555','5500000000005','motoboy','aprovado');
insert into public.admin_usuario (id, auth_user_id, nome) values
  ('f4444444-4444-4444-4444-444444444444','44444444-4444-4444-4444-444444444444','Administrador Ficticio');
insert into public.empresa (id, razao_social, responsavel_perfil_id) values
  ('c1111111-1111-1111-1111-111111111111','Empresa Ficticia LTDA','b1111111-1111-1111-1111-111111111111');
insert into public.contrato_empresarial
  (id, empresa_id, situacao, modalidades_autorizadas,
   limite_credito_centavos, dia_fechamento, prazo_pagamento_dias,
   vencimento_regra, vigencia_inicio) values
  ('c2222222-2222-2222-2222-222222222222','c1111111-1111-1111-1111-111111111111',
   'ativo', array['normal'], 10000, 'quinzenal-teste', 7, 'teste', current_date);
insert into public.solicitacao
  (id, tipo, veiculo, modalidade_empresarial, empresa_id, solicitado_por,
   origem_texto, destino_texto, origem_posicao, destino_posicao,
   distancia_rota_m, preco_final_centavos, regra_tarifaria_versao,
   forma_pagamento, contrato_id, situacao) values
  ('d1111111-1111-1111-1111-111111111111','entrega_empresarial','moto','normal',
   'c1111111-1111-1111-1111-111111111111','a1111111-1111-1111-1111-111111111111',
   'Origem ficticia','Destino ficticio',
   st_setsrid(st_makepoint(-46.47,-23.45),4326)::geography,
   st_setsrid(st_makepoint(-46.46,-23.44),4326)::geography,
   5000, 6000, 1, 'contrato','c2222222-2222-2222-2222-222222222222','ofertada');

-- 1) Aceite: dois profissionais ofertados; primeiro aceite grava,
-- segundo aceite na mesma solicitação deve violar o índice único.
insert into public.oferta_despacho
  (id, solicitacao_id, profissional_id, distancia_retirada_m, expira_em, resposta) values
  ('d3333333-3333-3333-3333-333333333333','d1111111-1111-1111-1111-111111111111',
   'b3333333-3333-3333-3333-333333333333',1000,now()+interval '60 seconds','aceita'),
  ('d5555555-5555-5555-5555-555555555555','d1111111-1111-1111-1111-111111111111',
   'b5555555-5555-5555-5555-555555555555',1200,now()+interval '60 seconds','pendente');
do $$
begin
  update public.oferta_despacho set resposta = 'aceita'
   where id = 'd5555555-5555-5555-5555-555555555555';
  raise notice 'aceite_duplo: ACEITOU DOIS (FALHA)';
exception when unique_violation then
  raise notice 'aceite_duplo: um vencedor (esperado)';
end $$;

-- 2) Faturamento: mesma entrega não entra duas vezes, nem no
-- reprocessamento do fechamento.
insert into public.periodo_faturamento (id, contrato_id, inicio, fim) values
  ('e2222222-2222-2222-2222-222222222222','c2222222-2222-2222-2222-222222222222',
   current_date - 7, current_date + 7);
insert into public.item_faturavel
  (id, solicitacao_id, periodo_id, contrato_id, valor_centavos) values
  ('e3333333-3333-3333-3333-333333333333','d1111111-1111-1111-1111-111111111111',
   'e2222222-2222-2222-2222-222222222222','c2222222-2222-2222-2222-222222222222',6000);
do $$
begin
  insert into public.item_faturavel
    (solicitacao_id, periodo_id, contrato_id, valor_centavos) values
    ('d1111111-1111-1111-1111-111111111111','e2222222-2222-2222-2222-222222222222',
     'c2222222-2222-2222-2222-222222222222',6000);
  raise notice 'item_faturavel_duplicado: INSERIU (FALHA)';
exception when unique_violation then
  raise notice 'item_faturavel_duplicado: negado (esperado)';
end $$;

-- 3) Fatura: um período gera uma fatura; número não repete.
insert into public.fatura
  (id, contrato_id, periodo_id, numero, valor_centavos, vencimento, situacao) values
  ('f2222222-2222-2222-2222-222222222222','c2222222-2222-2222-2222-222222222222',
   'e2222222-2222-2222-2222-222222222222','TESTE-0001',6000,current_date+7,'gerada');
do $$
begin
  insert into public.fatura
    (contrato_id, periodo_id, numero, valor_centavos, vencimento) values
    ('c2222222-2222-2222-2222-222222222222','e2222222-2222-2222-2222-222222222222',
     'TESTE-0002',6000,current_date+7);
  raise notice 'fatura_duplicada_periodo: INSERIU (FALHA)';
exception when unique_violation then
  raise notice 'fatura_duplicada_periodo: negado (esperado)';
end $$;

-- 4) Pagamento duplicado: mesma chave de idempotência só entra uma vez.
insert into public.pagamento_fatura
  (id, fatura_id, data_pagamento, valor_centavos, forma, registrado_por,
   chave_idempotencia) values
  ('f3333333-3333-3333-3333-333333333333','f2222222-2222-2222-2222-222222222222',
   current_date,6000,'pix','f4444444-4444-4444-4444-444444444444',
   'teste-pagamento-0001');
do $$
begin
  insert into public.pagamento_fatura
    (fatura_id, data_pagamento, valor_centavos, forma, registrado_por,
     chave_idempotencia) values
    ('f2222222-2222-2222-2222-222222222222',current_date,6000,'pix',
     'f4444444-4444-4444-4444-444444444444','teste-pagamento-0001');
  raise notice 'pagamento_duplicado: INSERIU (FALHA)';
exception when unique_violation then
  raise notice 'pagamento_duplicado: negado (esperado)';
end $$;

-- 5) Livro-razão: lançamento duplicado negado; editar/apagar negado
-- até para o servidor (correção é estorno, novo lançamento).
insert into public.carteira (id, perfil_profissional_id, tipo, saldo_centavos) values
  ('e5555555-5555-5555-5555-555555555555','b3333333-3333-3333-3333-333333333333',
   'profissional',6000);
insert into public.movimentacao_financeira
  (id, carteira_id, tipo, valor_centavos, origem_tipo, origem_id,
   chave_idempotencia, saldo_apos_centavos, criado_por) values
  ('e6666666-6666-6666-6666-666666666666','e5555555-5555-5555-5555-555555555555',
   'credito',6000,'solicitacao','d1111111-1111-1111-1111-111111111111',
   'teste-movimento-0001',6000,'servidor-teste');
do $$
begin
  insert into public.movimentacao_financeira
    (carteira_id, tipo, valor_centavos, origem_tipo, chave_idempotencia,
     saldo_apos_centavos, criado_por) values
    ('e5555555-5555-5555-5555-555555555555','credito',6000,'solicitacao',
     'teste-movimento-0001',12000,'servidor-teste');
  raise notice 'movimento_duplicado: INSERIU (FALHA)';
exception when unique_violation then
  raise notice 'movimento_duplicado: negado (esperado)';
end $$;
do $$
begin
  update public.movimentacao_financeira set valor_centavos = 1
   where id = 'e6666666-6666-6666-6666-666666666666';
  raise notice 'movimento_imutavel: ALTEROU (FALHA)';
exception when insufficient_privilege then
  raise notice 'movimento_imutavel: negado (esperado)';
end $$;

-- 6) Limite empresarial: a soma faturável do cenário é 6000 de 10000.
-- A prova de NÃO estourar sob pedidos paralelos depende da função de
-- servidor travar o contrato e somar+inserir na mesma transação;
-- roteiro em CONCORRENCIA.md. Aqui conferimos a base do cálculo.
select 'limite_uso_ficticio' as teste,
       coalesce(sum(valor_centavos),0) as usado_centavos,
       10000 as limite_centavos
from public.item_faturavel
where contrato_id = 'c2222222-2222-2222-2222-222222222222';

rollback;
-- Nada deste arquivo pode ser confirmado (commit): é teste com rollback.
