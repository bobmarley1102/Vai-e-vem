-- 130: testes de segurança RLS e campos protegidos
-- SOMENTE no projeto de TESTE, depois de autorização expressa, com
-- dados FICTÍCIOS e rollback. NÃO executar em produção.
-- Não contém dados reais nem segredos.
--
-- O seed fictício abaixo roda como dono do teste (postgres/service_role
-- no roteiro autorizado) com row_security desligado só para montar o
-- cenário; depois cada bloco assume anon/authenticated e confere
-- permitido x negado. Erro esperado é capturado e reportado como
-- "negado (esperado)"; se uma escrita proibida passar, o aviso é FALHA
-- e o teste deve ser considerado reprovado.
--
-- UUIDs fictícios:
--   passageiro A auth: 11111111-1111-1111-1111-111111111111
--   passageiro B auth: 22222222-2222-2222-2222-222222222222
--   profissional auth: 33333333-3333-3333-3333-333333333333
--   administrador auth: 44444444-4444-4444-4444-444444444444

begin;
set local row_security = off;

insert into public.pessoa (id, auth_user_id, nome) values
  ('a1111111-1111-1111-1111-111111111111','11111111-1111-1111-1111-111111111111','Passageiro Ficticio A'),
  ('a2222222-2222-2222-2222-222222222222','22222222-2222-2222-2222-222222222222','Passageiro Ficticio B'),
  ('a3333333-3333-3333-3333-333333333333','33333333-3333-3333-3333-333333333333','Profissional Ficticio'),
  ('a4444444-4444-4444-4444-444444444444','44444444-4444-4444-4444-444444444444','Administrador Ficticio');
insert into public.perfil_passageiro (id, pessoa_id, email_login) values
  ('b1111111-1111-1111-1111-111111111111','a1111111-1111-1111-1111-111111111111','a@exemplo.invalid'),
  ('b2222222-2222-2222-2222-222222222222','a2222222-2222-2222-2222-222222222222','b@exemplo.invalid');
insert into public.perfil_profissional
  (id, pessoa_id, whatsapp_login, categoria, situacao_aprovacao) values
  ('b3333333-3333-3333-3333-333333333333','a3333333-3333-3333-3333-333333333333',
   '5500000000000','motoboy','em_analise');
insert into public.empresa
  (id, razao_social, nome_fantasia, responsavel_perfil_id) values
  ('c1111111-1111-1111-1111-111111111111','Empresa Ficticia LTDA','Empresa Ficticia',
   'b1111111-1111-1111-1111-111111111111');
insert into public.veiculo
  (id, profissional_id, tipo, placa, modelo, cor, ativo) values
  ('d3333333-3333-3333-3333-333333333333','b3333333-3333-3333-3333-333333333333',
   'moto','ABC1D23','Modelo Ficticio','preta',false);
insert into public.carteira (id, perfil_passageiro_id, tipo, saldo_centavos) values
  ('e1111111-1111-1111-1111-111111111111','b1111111-1111-1111-1111-111111111111',
   'passageiro',0);
insert into public.admin_usuario (id, auth_user_id, nome, papel) values
  ('f4444444-4444-4444-4444-444444444444','44444444-4444-4444-4444-444444444444',
   'Administrador Ficticio','administrador');

set local row_security = on;

-- 1) Anônimo não lê nada.
set local role anon;
do $$
begin
  perform count(*) from public.solicitacao;
  raise notice 'anonimo_solicitacao: LEU (FALHA)';
exception when insufficient_privilege then
  raise notice 'anonimo_solicitacao: negado (esperado)';
end $$;
do $$
begin
  perform count(*) from public.carteira;
  raise notice 'anonimo_carteira: LEU (FALHA)';
exception when insufficient_privilege then
  raise notice 'anonimo_carteira: negado (esperado)';
end $$;
reset role;

-- 2) Passageiro A: campo seguro permitido; protegidos negados.
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"11111111-1111-1111-1111-111111111111","role":"authenticated"}', true);
update public.pessoa set nome = 'Passageiro Ficticio A Editado'
 where id = 'a1111111-1111-1111-1111-111111111111';
update public.perfil_passageiro set telefone = '5500000000001'
 where id = 'b1111111-1111-1111-1111-111111111111';
update public.empresa set nome_fantasia = 'Empresa Ficticia Editada'
 where id = 'c1111111-1111-1111-1111-111111111111';
select 'campos_seguros_passageiro' as teste, 'permitido (esperado)' as resultado;

do $$
begin
  update public.pessoa set situacao = 'bloqueada'
   where id = 'a1111111-1111-1111-1111-111111111111';
  raise notice 'pessoa_situacao: ALTEROU (FALHA)';
exception when insufficient_privilege then
  raise notice 'pessoa_situacao: negado (esperado)';
end $$;
do $$
begin
  update public.pessoa
     set auth_user_id = '99999999-9999-9999-9999-999999999999'
   where id = 'a1111111-1111-1111-1111-111111111111';
  raise notice 'pessoa_auth_user_id: ALTEROU (FALHA)';
exception when insufficient_privilege then
  raise notice 'pessoa_auth_user_id: negado (esperado)';
end $$;
do $$
begin
  update public.perfil_passageiro set pedidos_concluidos = 999
   where id = 'b1111111-1111-1111-1111-111111111111';
  raise notice 'perfil_contador: ALTEROU (FALHA)';
exception when insufficient_privilege then
  raise notice 'perfil_contador: negado (esperado)';
end $$;
do $$
begin
  update public.empresa set situacao = 'bloqueada'
   where id = 'c1111111-1111-1111-1111-111111111111';
  raise notice 'empresa_situacao: ALTEROU (FALHA)';
exception when insufficient_privilege then
  raise notice 'empresa_situacao: negado (esperado)';
end $$;
do $$
begin
  update public.carteira set saldo_centavos = 999999
   where id = 'e1111111-1111-1111-1111-111111111111';
  raise notice 'carteira_saldo: ALTEROU (FALHA)';
exception when insufficient_privilege then
  raise notice 'carteira_saldo: negado (esperado)';
end $$;
do $$
begin
  insert into public.admin_usuario (auth_user_id, nome)
  values ('11111111-1111-1111-1111-111111111111','autopromocao');
  raise notice 'autopromocao_admin: INSERIU (FALHA)';
exception when insufficient_privilege then
  raise notice 'autopromocao_admin: negado (esperado)';
end $$;
do $$
begin
  insert into public.configuracao_sistema (chave, versao, valor, motivo)
  values ('tarifas', 999, '{}'::jsonb, 'tentativa do app');
  raise notice 'configuracao_app: INSERIU (FALHA)';
exception when insufficient_privilege then
  raise notice 'configuracao_app: negado (esperado)';
end $$;
select 'passageiro_documentos' as teste, count(*) as linhas
from public.documento_profissional;
select 'passageiro_configuracao' as teste, count(*) as linhas
from public.configuracao_sistema;
select 'passageiro_admin_usuario' as teste, count(*) as linhas
from public.admin_usuario;
select 'passageiro_auditoria' as teste, count(*) as linhas
from public.auditoria;
-- Esperado: 0 em todos.

-- 3) Passageiro B não lê nem edita dados de A.
select set_config('request.jwt.claims',
  '{"sub":"22222222-2222-2222-2222-222222222222","role":"authenticated"}', true);
select 'passageiro_b_ve_perfil_a' as teste, count(*) as linhas
from public.perfil_passageiro
where id = 'b1111111-1111-1111-1111-111111111111';
select 'passageiro_b_ve_carteira_a' as teste, count(*) as linhas
from public.carteira
where id = 'e1111111-1111-1111-1111-111111111111';
-- Esperado: 0 e 0. UPDATE em linha alheia deve afetar 0 linhas.
update public.perfil_passageiro set telefone = '5500000000002'
 where id = 'b1111111-1111-1111-1111-111111111111';

-- 4) Profissional: meta/modelo permitidos; aprovação/placa/ativo negados.
select set_config('request.jwt.claims',
  '{"sub":"33333333-3333-3333-3333-333333333333","role":"authenticated"}', true);
update public.perfil_profissional set meta_diaria_centavos = 35000
 where id = 'b3333333-3333-3333-3333-333333333333';
update public.veiculo set modelo = 'Modelo Ficticio Editado', cor = 'azul'
 where id = 'd3333333-3333-3333-3333-333333333333';
select 'campos_seguros_profissional' as teste, 'permitido (esperado)' as resultado;
do $$
begin
  update public.perfil_profissional set situacao_aprovacao = 'aprovado'
   where id = 'b3333333-3333-3333-3333-333333333333';
  raise notice 'autoaprovacao_profissional: ALTEROU (FALHA)';
exception when insufficient_privilege then
  raise notice 'autoaprovacao_profissional: negado (esperado)';
end $$;
do $$
begin
  update public.veiculo set placa = 'XYZ9Z99'
   where id = 'd3333333-3333-3333-3333-333333333333';
  raise notice 'veiculo_placa: ALTEROU (FALHA)';
exception when insufficient_privilege then
  raise notice 'veiculo_placa: negado (esperado)';
end $$;
do $$
begin
  update public.veiculo set ativo = true
   where id = 'd3333333-3333-3333-3333-333333333333';
  raise notice 'veiculo_ativo: ALTEROU (FALHA)';
exception when insufficient_privilege then
  raise notice 'veiculo_ativo: negado (esperado)';
end $$;
select 'profissional_faturas' as teste, count(*) as linhas from public.fatura;
do $$
begin
  perform count(*) from public.codigo_verificacao;
  raise notice 'profissional_codigo_verificacao: LEU (FALHA)';
exception when insufficient_privilege then
  raise notice 'profissional_codigo_verificacao: negado (esperado)';
end $$;

-- 5) Administrador logado lê, mas não altera tarifa/saldo/admin direto:
-- operação crítica dele também passa pela função de servidor auditada.
select set_config('request.jwt.claims',
  '{"sub":"44444444-4444-4444-4444-444444444444","role":"authenticated"}', true);
select 'admin_eh_admin' as teste, public.eh_admin() as resultado;
do $$
begin
  update public.configuracao_sistema set valor = '{}'::jsonb
   where chave = 'tarifas' and versao = 1;
  raise notice 'admin_tarifa_retroativa: ALTEROU (FALHA)';
exception when insufficient_privilege then
  raise notice 'admin_tarifa_retroativa: negado (esperado)';
end $$;
do $$
begin
  update public.carteira set saldo_centavos = 999999
   where id = 'e1111111-1111-1111-1111-111111111111';
  raise notice 'admin_saldo_direto: ALTEROU (FALHA)';
exception when insufficient_privilege then
  raise notice 'admin_saldo_direto: negado (esperado)';
end $$;
do $$
begin
  insert into public.admin_usuario (auth_user_id, nome)
  values ('55555555-5555-5555-5555-555555555555','outro');
  raise notice 'admin_cria_admin_direto: INSERIU (FALHA)';
exception when insufficient_privilege then
  raise notice 'admin_cria_admin_direto: negado (esperado)';
end $$;

reset role;
rollback;
-- Nada deste arquivo pode ser confirmado (commit): é teste com rollback.
