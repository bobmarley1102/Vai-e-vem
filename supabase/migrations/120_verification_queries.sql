-- 120: conferências SOMENTE LEITURA, para depois de aplicar no TESTE
-- (etapa futura autorizada). Não altera nada.
-- Esperado: 31 tabelas essenciais, RLS ligado e forçado em todas,
-- nenhuma das 10 tabelas futuras, 7 chaves de configuração versão 1.

-- spatial_ref_sys é tabela interna do PostGIS (não é do VAI E VEM e
-- não tem RLS); fica fora das contagens abaixo para o esperado ser 31
-- mesmo se a extensão tiver sido instalada no schema public.
select count(*) as tabelas_public
from information_schema.tables
where table_schema = 'public' and table_type = 'BASE TABLE'
  and table_name <> 'spatial_ref_sys';

select tablename, rowsecurity
from pg_tables
where schemaname = 'public' and tablename <> 'spatial_ref_sys'
order by tablename;

select relname, relrowsecurity, relforcerowsecurity
from pg_class
where relnamespace = 'public'::regnamespace and relkind = 'r'
  and relname <> 'spatial_ref_sys'
order by relname;

-- Tabelas futuras NÃO podem existir nesta etapa (esperado: 0 linhas).
select tablename from pg_tables
where schemaname = 'public' and tablename in (
  'endereco_favorito','configuracao_notificacao','localizacao_historico',
  'avaliacao','ocorrencia','historico_antigo_importado',
  'dados_pix_profissional','compartilhamento_viagem',
  'dispositivo_push','notificacao');

select schemaname, tablename, policyname, cmd, roles
from pg_policies
where schemaname = 'public'
order by tablename, policyname;

select chave, versao, vigente_desde, motivo
from public.configuracao_sistema
order by chave, versao;

-- Integridade financeira básica (esperado: 0 divergências).
select c.id, c.saldo_centavos
from public.carteira c
where c.saldo_centavos <> coalesce((
  select sum(case when m.tipo = 'credito' then m.valor_centavos
                  when m.tipo = 'debito' then -m.valor_centavos
                  else 0 end)
  from public.movimentacao_financeira m where m.carteira_id = c.id), 0);
-- Nota: estornos devem ser lançados com tipo/origem definidos na função
-- de servidor; ajustar esta conferência ao desenho final do estorno.

select f.id, f.valor_centavos, coalesce(sum(i.valor_centavos),0) as soma_itens
from public.fatura f
left join public.item_faturavel i on i.periodo_id = f.periodo_id
group by f.id, f.valor_centavos
having f.valor_centavos <> coalesce(sum(i.valor_centavos),0);

-- Revisão de segurança: grants por coluna do app (esperado somente
-- campos seguros) e triggers de guarda/imutabilidade instalados.
select table_name, column_name, privilege_type
from information_schema.column_privileges
where table_schema = 'public' and grantee = 'authenticated'
  and privilege_type in ('INSERT','UPDATE')
order by table_name, column_name, privilege_type;

select event_object_table, trigger_name, event_manipulation
from information_schema.triggers
where trigger_schema = 'public'
order by event_object_table, trigger_name;

-- Espera sem regra definitiva: esperado minutos_gratis nulo e
-- cobranca_ativa false até decisão de Carlos.
select chave, valor -> 'minutos_gratis' as minutos_gratis,
       valor -> 'cobranca_ativa' as cobranca_ativa,
       valor -> 'regra_definida' as regra_definida
from public.configuracao_sistema
where chave = 'espera';
