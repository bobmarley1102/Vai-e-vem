-- VAI E VEM — Migrações Supabase (SOMENTE TESTE, PARA REVISÃO)
-- NÃO EXECUTAR sem autorização expressa de Carlos após revisão.
-- 000: extensões. Sem dados reais, senhas ou chaves secretas.
begin;

create extension if not exists pgcrypto;
-- PostGIS: necessário para geography e busca por proximidade.
-- No Supabase, confirmar no painel do projeto de TESTE se está disponível
-- no plano gratuito antes de aplicar. Se não estiver, PARAR e reportar:
-- não substituir por latitude/longitude inventada sem nova revisão.
create extension if not exists postgis;

commit;
