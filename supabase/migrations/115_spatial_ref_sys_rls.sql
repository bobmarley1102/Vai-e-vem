-- 115: alerta spatial_ref_sys (tabela interna PostGIS) - BLOQUEADO
-- Provado 2026-12-15 no teste: dono supabase_admin; ENABLE RLS retorna
-- 42501 must be owner; REVOKE por postgres (nao e o grantor) nao tem
-- efeito no ACL. Nenhuma alteracao aplicada por este arquivo.
-- Risco: tabela de referencia de coordenadas, sem dado de usuario, mas
-- anon/authenticated tem grants de escrita sem RLS (alerta critico real).
-- Correcao definitiva a decidir: mover extensao PostGIS para schema
-- extensions (impacto em search_path/tipos) ou suporte Supabase.
-- Nao executar alteracao de extensao sem teste dedicado e autorizacao.
select 'spatial_ref_sys: correcao bloqueada por propriedade supabase_admin' as aviso;
