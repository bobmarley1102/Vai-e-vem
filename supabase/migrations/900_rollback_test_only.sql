-- 900: ROLLBACK — SOMENTE AMBIENTE DE TESTE, COM AUTORIZAÇÃO EXPRESSA
-- Apaga as 31 tabelas essenciais e funções auxiliares, na ordem inversa.
-- NUNCA executar em produção nem com dados reais. Antes: backup/exportação
-- do teste e conferência de que o projeto é o de TESTE.
begin;

drop table if exists public.configuracao_sistema cascade;
drop table if exists public.auditoria cascade;
drop table if exists public.pagamento_fatura cascade;
drop table if exists public.fatura cascade;
drop table if exists public.item_faturavel cascade;
drop table if exists public.periodo_faturamento cascade;
drop table if exists public.fidelidade_contagem cascade;
drop table if exists public.movimentacao_financeira cascade;
drop table if exists public.carteira cascade;
drop table if exists public.medicao_espera cascade;
drop table if exists public.registro_chegada cascade;
drop table if exists public.presenca_profissional cascade;
drop table if exists public.prova_entrega cascade;
drop table if exists public.evento_solicitacao cascade;
drop table if exists public.oferta_despacho cascade;
drop table if exists public.parada cascade;
drop table if exists public.solicitacao cascade;
drop table if exists public.alerta_admin cascade;
drop table if exists public.contrato_evento cascade;
drop table if exists public.contrato_empresarial cascade;
drop table if exists public.solicitacao_contrato cascade;
drop table if exists public.empresa cascade;
drop table if exists public.analise_profissional cascade;
drop table if exists public.documento_profissional cascade;
drop table if exists public.veiculo cascade;
drop table if exists public.codigo_verificacao cascade;
drop table if exists public.vinculo_perfis cascade;
drop table if exists public.perfil_profissional cascade;
drop table if exists public.perfil_passageiro cascade;
drop table if exists public.admin_usuario cascade;
drop table if exists public.pessoa cascade;

drop function if exists public.tocar_atualizado_em();
drop function if exists public.bloquear_autopromocao_admin();
drop function if exists public.validar_nova_configuracao();
drop function if exists public.bloquear_alteracao_registro_imutavel();
drop function if exists public.bloquear_escrita_critica_app();
drop function if exists public.bloquear_campos_protegidos();
drop function if exists public.eh_suporte();
drop function if exists public.eh_admin();
drop function if exists public.empresa_atual_id();
drop function if exists public.perfil_profissional_atual_id();
drop function if exists public.perfil_passageiro_atual_id();
drop function if exists public.pessoa_atual_id();

-- Extensões pgcrypto/postgis NÃO são removidas aqui: podem ser usadas
-- por outras partes do projeto de teste. Remover só com revisão própria.
commit;
