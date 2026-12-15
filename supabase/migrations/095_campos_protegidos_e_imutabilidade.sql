-- 095: campos protegidos, escrita crítica e imutabilidade
-- Revisão de segurança pedida por Carlos. NÃO EXECUTAR sem autorização
-- expressa após nova revisão. Somente ambiente de teste.
--
-- Defesa em profundidade:
--   1) RLS (090) decide QUAIS LINHAS cada papel enxerga;
--   2) grants por coluna (090) decidem QUAIS CAMPOS o app pode gravar;
--   3) triggers deste arquivo rejeitam alteração de campo protegido
--      mesmo se um grant amplo for concedido por engano no futuro.
--
-- Contexto de servidor: Edge Function com service_role ou função
-- transacional revisada (security definer) roda como service_role/
-- postgres/supabase_admin. Isso NÃO dispensa a função de validar
-- auth.uid(), perfil, papel, propriedade, estado e idempotência
-- ANTES de usar esse poder (ver FUNCOES_SERVIDOR.md). Usuário comum
-- e administrador logado no app são 'authenticated': operações
-- críticas dele também passam pela função de servidor auditada.
begin;

-- ============ Funções de guarda (sem execução direta pelo app) ============
create or replace function public.bloquear_campos_protegidos()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  campo text;
  antes jsonb := to_jsonb(old);
  depois jsonb := to_jsonb(new);
begin
  if current_user in ('postgres', 'service_role', 'supabase_admin') then
    return new;
  end if;
  foreach campo in array tg_argv loop
    if antes -> campo is distinct from depois -> campo then
      raise exception 'campo protegido nao pode ser alterado pelo aplicativo: %.%',
        tg_table_name, campo using errcode = '42501';
    end if;
  end loop;
  return new;
end;
$$;

create or replace function public.bloquear_escrita_critica_app()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if current_user in ('postgres', 'service_role', 'supabase_admin') then
    if tg_op = 'DELETE' then return old; end if;
    return new;
  end if;
  raise exception 'operacao critica somente por funcao de servidor: %.%',
    tg_table_name, tg_op using errcode = '42501';
end;
$$;

create or replace function public.bloquear_alteracao_registro_imutavel()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  -- Livro-razão, auditoria e versões de configuração não são editados
  -- nem pelo servidor: correção é lançamento de estorno, novo registro
  -- de auditoria ou NOVA versão de configuração.
  raise exception 'registro imutavel: %.% nao permite %',
    tg_table_name, coalesce(old.id::text, ''), tg_op using errcode = '42501';
end;
$$;

create or replace function public.validar_nova_configuracao()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  maior_versao integer;
  maior_vigencia timestamptz;
begin
  if current_user not in ('postgres', 'service_role', 'supabase_admin') then
    raise exception 'configuracao somente por funcao de servidor do administrador'
      using errcode = '42501';
  end if;
  -- Sem tarifa retroativa: versão nova é maior, vigência é posterior à
  -- anterior e não nasce no passado (tolerância só para relógio/seed).
  -- Reexecução idempotente do seed: mesma chave+versão já existente é
  -- ignorada pelo ON CONFLICT do arquivo 110, sem virar nova versão.
  if exists (select 1 from public.configuracao_sistema
              where chave = new.chave and versao = new.versao) then
    return new;
  end if;
  select max(versao), max(vigente_desde)
    into maior_versao, maior_vigencia
    from public.configuracao_sistema
   where chave = new.chave;
  if maior_versao is not null and new.versao <= maior_versao then
    raise exception 'versao de configuracao deve ser maior que a atual'
      using errcode = '23514';
  end if;
  if maior_vigencia is not null and new.vigente_desde <= maior_vigencia then
    raise exception 'vigencia de configuracao nao pode ser retroativa'
      using errcode = '23514';
  end if;
  if new.vigente_desde < now() - interval '5 minutes' then
    raise exception 'vigencia de configuracao nao pode nascer no passado'
      using errcode = '23514';
  end if;
  -- Depois do seed inicial, nova versão exige administrador identificado.
  if maior_versao is not null and new.criado_por is null then
    raise exception 'nova versao de configuracao exige administrador'
      using errcode = '23514';
  end if;
  return new;
end;
$$;

create or replace function public.bloquear_autopromocao_admin()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if tg_op = 'INSERT'
     and current_user = 'authenticated'
     and new.auth_user_id = auth.uid()
     and not public.eh_admin() then
    raise exception 'autopromocao administrativa proibida'
      using errcode = '42501';
  end if;
  if current_user not in ('postgres', 'service_role', 'supabase_admin') then
    raise exception 'admin_usuario somente por procedimento controlado do proprietario'
      using errcode = '42501';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

create or replace function public.tocar_atualizado_em()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  new.atualizado_em := now();
  return new;
end;
$$;

revoke all on function public.bloquear_campos_protegidos() from public, anon, authenticated;
revoke all on function public.bloquear_escrita_critica_app() from public, anon, authenticated;
revoke all on function public.bloquear_alteracao_registro_imutavel() from public, anon, authenticated;
revoke all on function public.validar_nova_configuracao() from public, anon, authenticated;
revoke all on function public.bloquear_autopromocao_admin() from public, anon, authenticated;
revoke all on function public.tocar_atualizado_em() from public, anon, authenticated;

-- ============ Perfis e cadastros: só campos seguros pelo app ============
create trigger pessoa_campos_protegidos
  before update on public.pessoa
  for each row execute function public.bloquear_campos_protegidos(
    'id','auth_user_id','situacao','criado_em','atualizado_em');
create trigger pessoa_tocar_atualizado_em
  before update on public.pessoa
  for each row execute function public.tocar_atualizado_em();

create trigger perfil_passageiro_campos_protegidos
  before update on public.perfil_passageiro
  for each row execute function public.bloquear_campos_protegidos(
    'id','pessoa_id','email_login','situacao','pedidos_concluidos',
    'avaliacao_media','avaliacao_qtd','criado_em','atualizado_em');
create trigger perfil_passageiro_tocar_atualizado_em
  before update on public.perfil_passageiro
  for each row execute function public.tocar_atualizado_em();

create trigger perfil_profissional_campos_protegidos
  before update on public.perfil_profissional
  for each row execute function public.bloquear_campos_protegidos(
    'id','pessoa_id','whatsapp_login','categoria','situacao_aprovacao',
    'justificativa_situacao','online','avaliacao_media','avaliacao_qtd',
    'criado_em','atualizado_em');
create trigger perfil_profissional_tocar_atualizado_em
  before update on public.perfil_profissional
  for each row execute function public.tocar_atualizado_em();

create trigger veiculo_campos_protegidos
  before update on public.veiculo
  for each row execute function public.bloquear_campos_protegidos(
    'id','profissional_id','tipo','placa','ativo','criado_em','atualizado_em');
create trigger veiculo_tocar_atualizado_em
  before update on public.veiculo
  for each row execute function public.tocar_atualizado_em();

create trigger empresa_campos_protegidos
  before update on public.empresa
  for each row execute function public.bloquear_campos_protegidos(
    'id','razao_social','documento_empresa','responsavel_perfil_id',
    'situacao','pedidos_concluidos_mes','criado_em','atualizado_em');
create trigger empresa_tocar_atualizado_em
  before update on public.empresa
  for each row execute function public.tocar_atualizado_em();

-- Alerta: administrador logado só marca lido_em (grant por coluna).
create trigger alerta_admin_campos_protegidos
  before update on public.alerta_admin
  for each row execute function public.bloquear_campos_protegidos(
    'id','tipo','referencia','criado_em');

-- ============ Escrita crítica: somente função de servidor ============
-- INSERT/UPDATE/DELETE pelo app (authenticated) são rejeitados mesmo
-- que uma política/grant seja criada por engano depois.
create trigger vinculo_escrita_servidor
  before insert or update or delete on public.vinculo_perfis
  for each row execute function public.bloquear_escrita_critica_app();
create trigger codigo_escrita_servidor
  before insert or update or delete on public.codigo_verificacao
  for each row execute function public.bloquear_escrita_critica_app();
create trigger documento_analise_servidor
  before update or delete on public.documento_profissional
  for each row execute function public.bloquear_escrita_critica_app();
create trigger analise_escrita_servidor
  before insert or update or delete on public.analise_profissional
  for each row execute function public.bloquear_escrita_critica_app();
create trigger solicitacao_contrato_decisao_servidor
  before update or delete on public.solicitacao_contrato
  for each row execute function public.bloquear_escrita_critica_app();
create trigger contrato_escrita_servidor
  before insert or update or delete on public.contrato_empresarial
  for each row execute function public.bloquear_escrita_critica_app();
create trigger contrato_evento_escrita_servidor
  before insert or update or delete on public.contrato_evento
  for each row execute function public.bloquear_escrita_critica_app();
create trigger alerta_criacao_servidor
  before insert or delete on public.alerta_admin
  for each row execute function public.bloquear_escrita_critica_app();
create trigger solicitacao_escrita_servidor
  before insert or update or delete on public.solicitacao
  for each row execute function public.bloquear_escrita_critica_app();
create trigger parada_escrita_servidor
  before insert or update or delete on public.parada
  for each row execute function public.bloquear_escrita_critica_app();
create trigger oferta_escrita_servidor
  before insert or update or delete on public.oferta_despacho
  for each row execute function public.bloquear_escrita_critica_app();
create trigger evento_escrita_servidor
  before insert or update or delete on public.evento_solicitacao
  for each row execute function public.bloquear_escrita_critica_app();
create trigger prova_escrita_servidor
  before insert or update or delete on public.prova_entrega
  for each row execute function public.bloquear_escrita_critica_app();
create trigger presenca_escrita_servidor
  before insert or update or delete on public.presenca_profissional
  for each row execute function public.bloquear_escrita_critica_app();
create trigger chegada_escrita_servidor
  before insert or update or delete on public.registro_chegada
  for each row execute function public.bloquear_escrita_critica_app();
create trigger espera_escrita_servidor
  before insert or update or delete on public.medicao_espera
  for each row execute function public.bloquear_escrita_critica_app();
create trigger carteira_escrita_servidor
  before insert or update or delete on public.carteira
  for each row execute function public.bloquear_escrita_critica_app();
create trigger movimentacao_criacao_servidor
  before insert on public.movimentacao_financeira
  for each row execute function public.bloquear_escrita_critica_app();
create trigger fidelidade_escrita_servidor
  before insert or update or delete on public.fidelidade_contagem
  for each row execute function public.bloquear_escrita_critica_app();
create trigger periodo_escrita_servidor
  before insert or update or delete on public.periodo_faturamento
  for each row execute function public.bloquear_escrita_critica_app();
create trigger item_faturavel_escrita_servidor
  before insert or update or delete on public.item_faturavel
  for each row execute function public.bloquear_escrita_critica_app();
create trigger fatura_escrita_servidor
  before insert or update or delete on public.fatura
  for each row execute function public.bloquear_escrita_critica_app();
create trigger pagamento_escrita_servidor
  before insert or update or delete on public.pagamento_fatura
  for each row execute function public.bloquear_escrita_critica_app();
create trigger auditoria_criacao_servidor
  before insert on public.auditoria
  for each row execute function public.bloquear_escrita_critica_app();

-- ============ Imutabilidade e anti-autopromoção / anti-retroativo ============
create trigger movimentacao_imutavel
  before update or delete on public.movimentacao_financeira
  for each row execute function public.bloquear_alteracao_registro_imutavel();
create trigger auditoria_imutavel
  before update or delete on public.auditoria
  for each row execute function public.bloquear_alteracao_registro_imutavel();
create trigger configuracao_imutavel
  before update or delete on public.configuracao_sistema
  for each row execute function public.bloquear_alteracao_registro_imutavel();
create trigger configuracao_nova_versao
  before insert on public.configuracao_sistema
  for each row execute function public.validar_nova_configuracao();
create trigger admin_sem_autopromocao
  before insert or update or delete on public.admin_usuario
  for each row execute function public.bloquear_autopromocao_admin();

commit;
