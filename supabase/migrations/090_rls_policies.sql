-- 090: RLS e permissões de TODAS as 31 tabelas essenciais
-- Padrão: NEGAR. Sem política = sem acesso pelo app.
-- Escrita financeira/crítica: nenhuma política de escrita para o app;
-- somente função de servidor (Edge Function com service_role, que
-- confere quem chamou, ou função transacional revisada).
-- NÃO EXECUTAR sem autorização expressa após revisão. Somente teste.
begin;

-- ============ Funções auxiliares de conferência ============
-- SECURITY DEFINER com search_path travado; somente leitura da sessão.
create or replace function public.pessoa_atual_id()
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select id from public.pessoa where auth_user_id = auth.uid() and situacao = 'ativa'
$$;

create or replace function public.perfil_passageiro_atual_id()
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select pp.id from public.perfil_passageiro pp
  join public.pessoa p on p.id = pp.pessoa_id
  where p.auth_user_id = auth.uid() and p.situacao = 'ativa' and pp.situacao = 'ativo'
$$;

create or replace function public.perfil_profissional_atual_id()
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select pr.id from public.perfil_profissional pr
  join public.pessoa p on p.id = pr.pessoa_id
  where p.auth_user_id = auth.uid() and p.situacao = 'ativa'
$$;

create or replace function public.empresa_atual_id()
returns uuid language sql stable security definer set search_path = public, pg_temp as $$
  select e.id from public.empresa e
  where e.responsavel_perfil_id = public.perfil_passageiro_atual_id()
    and e.situacao = 'ativa'
  limit 1
$$;

create or replace function public.eh_admin()
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.admin_usuario
    where auth_user_id = auth.uid() and papel = 'administrador' and ativo
  )
$$;

create or replace function public.eh_suporte()
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1 from public.admin_usuario
    where auth_user_id = auth.uid() and papel = 'suporte' and ativo
  )
$$;

revoke all on function public.pessoa_atual_id() from public, anon;
revoke all on function public.perfil_passageiro_atual_id() from public, anon;
revoke all on function public.perfil_profissional_atual_id() from public, anon;
revoke all on function public.empresa_atual_id() from public, anon;
revoke all on function public.eh_admin() from public, anon;
revoke all on function public.eh_suporte() from public, anon;
grant execute on function public.pessoa_atual_id() to authenticated;
grant execute on function public.perfil_passageiro_atual_id() to authenticated;
grant execute on function public.perfil_profissional_atual_id() to authenticated;
grant execute on function public.empresa_atual_id() to authenticated;
grant execute on function public.eh_admin() to authenticated;
grant execute on function public.eh_suporte() to authenticated;

-- ============ Habilitar e forçar RLS nas 31 tabelas ============
alter table public.pessoa enable row level security;
alter table public.pessoa force row level security;
alter table public.perfil_passageiro enable row level security;
alter table public.perfil_passageiro force row level security;
alter table public.perfil_profissional enable row level security;
alter table public.perfil_profissional force row level security;
alter table public.vinculo_perfis enable row level security;
alter table public.vinculo_perfis force row level security;
alter table public.codigo_verificacao enable row level security;
alter table public.codigo_verificacao force row level security;
alter table public.veiculo enable row level security;
alter table public.veiculo force row level security;
alter table public.documento_profissional enable row level security;
alter table public.documento_profissional force row level security;
alter table public.analise_profissional enable row level security;
alter table public.analise_profissional force row level security;
alter table public.empresa enable row level security;
alter table public.empresa force row level security;
alter table public.solicitacao_contrato enable row level security;
alter table public.solicitacao_contrato force row level security;
alter table public.contrato_empresarial enable row level security;
alter table public.contrato_empresarial force row level security;
alter table public.contrato_evento enable row level security;
alter table public.contrato_evento force row level security;
alter table public.alerta_admin enable row level security;
alter table public.alerta_admin force row level security;
alter table public.solicitacao enable row level security;
alter table public.solicitacao force row level security;
alter table public.parada enable row level security;
alter table public.parada force row level security;
alter table public.oferta_despacho enable row level security;
alter table public.oferta_despacho force row level security;
alter table public.evento_solicitacao enable row level security;
alter table public.evento_solicitacao force row level security;
alter table public.prova_entrega enable row level security;
alter table public.prova_entrega force row level security;
alter table public.presenca_profissional enable row level security;
alter table public.presenca_profissional force row level security;
alter table public.registro_chegada enable row level security;
alter table public.registro_chegada force row level security;
alter table public.medicao_espera enable row level security;
alter table public.medicao_espera force row level security;
alter table public.carteira enable row level security;
alter table public.carteira force row level security;
alter table public.movimentacao_financeira enable row level security;
alter table public.movimentacao_financeira force row level security;
alter table public.fidelidade_contagem enable row level security;
alter table public.fidelidade_contagem force row level security;
alter table public.periodo_faturamento enable row level security;
alter table public.periodo_faturamento force row level security;
alter table public.item_faturavel enable row level security;
alter table public.item_faturavel force row level security;
alter table public.fatura enable row level security;
alter table public.fatura force row level security;
alter table public.pagamento_fatura enable row level security;
alter table public.pagamento_fatura force row level security;
alter table public.admin_usuario enable row level security;
alter table public.admin_usuario force row level security;
alter table public.auditoria enable row level security;
alter table public.auditoria force row level security;
alter table public.configuracao_sistema enable row level security;
alter table public.configuracao_sistema force row level security;

-- ============ Permissões mínimas (grants) ============
-- Anônimo: nada. Autenticado: somente o necessário; RLS filtra as linhas.
revoke all on all tables in schema public from anon;
revoke all on all tables in schema public from authenticated;
-- Grants de UPDATE/INSERT são POR COLUNA (defesa em profundidade com
-- os triggers de 095). Situação, aprovação, identidade, vínculos,
-- contadores, avaliações, placa/tipo/ativo do veículo e dados
-- cadastrais sensíveis da empresa NÃO têm grant para o app.
grant select on public.pessoa to authenticated;
grant update (nome) on public.pessoa to authenticated;
grant select on public.perfil_passageiro to authenticated;
grant update (telefone, foto_caminho) on public.perfil_passageiro to authenticated;
grant select on public.perfil_profissional to authenticated;
grant update (meta_diaria_centavos) on public.perfil_profissional to authenticated;
grant select on public.vinculo_perfis to authenticated;
-- codigo_verificacao: nenhum grant (só função de servidor).
grant select on public.veiculo to authenticated;
grant insert (profissional_id, tipo, placa, modelo, cor) on public.veiculo to authenticated;
grant update (modelo, cor) on public.veiculo to authenticated;
grant select on public.documento_profissional to authenticated;
grant insert (profissional_id, tipo, arquivo_caminho, validade)
  on public.documento_profissional to authenticated;
grant select on public.analise_profissional to authenticated;
grant select on public.empresa to authenticated;
grant update (nome_fantasia) on public.empresa to authenticated;
grant select on public.solicitacao_contrato to authenticated;
grant insert (empresa_id, necessidades, volume_estimado, solicitado_por)
  on public.solicitacao_contrato to authenticated;
grant select on public.contrato_empresarial to authenticated;
grant select on public.contrato_evento to authenticated;
grant select on public.alerta_admin to authenticated;
grant update (lido_em) on public.alerta_admin to authenticated;
grant select on public.solicitacao to authenticated;
grant select on public.parada to authenticated;
grant select on public.oferta_despacho to authenticated;
grant select on public.evento_solicitacao to authenticated;
grant select on public.prova_entrega to authenticated;
grant select on public.presenca_profissional to authenticated;
grant select on public.registro_chegada to authenticated;
grant select on public.medicao_espera to authenticated;
grant select on public.carteira to authenticated;
grant select on public.movimentacao_financeira to authenticated;
grant select on public.fidelidade_contagem to authenticated;
grant select on public.periodo_faturamento to authenticated;
grant select on public.item_faturavel to authenticated;
grant select on public.fatura to authenticated;
grant select on public.pagamento_fatura to authenticated;
-- admin_usuario, auditoria, configuracao_sistema: leitura só via política
-- do administrador; grant de select é filtrado pelo RLS.
grant select on public.admin_usuario to authenticated;
grant select on public.auditoria to authenticated;
grant select on public.configuracao_sistema to authenticated;

-- ============ Políticas: identidade e perfis ============
create policy pessoa_select_propria_ou_admin on public.pessoa
  for select to authenticated
  using (auth_user_id = auth.uid() or public.eh_admin());
create policy pessoa_update_propria_ou_admin on public.pessoa
  for update to authenticated
  using (auth_user_id = auth.uid() or public.eh_admin())
  with check (auth_user_id = auth.uid() or public.eh_admin());
-- Campos protegidos: sem grant por coluna acima e com trigger de
-- guarda em 095. auth_user_id/situacao só mudam por função de servidor.

create policy perfil_passageiro_select on public.perfil_passageiro
  for select to authenticated
  using (id = public.perfil_passageiro_atual_id() or public.eh_admin());
create policy perfil_passageiro_update on public.perfil_passageiro
  for update to authenticated
  using (id = public.perfil_passageiro_atual_id() or public.eh_admin())
  with check (id = public.perfil_passageiro_atual_id() or public.eh_admin());

create policy perfil_profissional_select on public.perfil_profissional
  for select to authenticated
  using (id = public.perfil_profissional_atual_id() or public.eh_admin());
create policy perfil_profissional_update on public.perfil_profissional
  for update to authenticated
  using (id = public.perfil_profissional_atual_id() or public.eh_admin())
  with check (id = public.perfil_profissional_atual_id() or public.eh_admin());
-- Cliente NÃO lê perfil_profissional: nome + placa vêm por função de
-- servidor do serviço designado (visão segura), nunca da tabela completa.
-- situacao_aprovacao/justificativa/online/categoria/whatsapp: sem grant
-- de UPDATE para o app e protegidos por trigger em 095; só servidor.

create policy vinculo_select_proprio_ou_admin on public.vinculo_perfis
  for select to authenticated
  using (pessoa_id = public.pessoa_atual_id() or public.eh_admin());
-- Criação de vínculo: somente função de servidor após códigos válidos.

-- codigo_verificacao: nenhuma política = negado para o app.

-- ============ Políticas: veículo, documentos, aprovação ============
create policy veiculo_select on public.veiculo
  for select to authenticated
  using (profissional_id = public.perfil_profissional_atual_id() or public.eh_admin());
create policy veiculo_insert_proprio on public.veiculo
  for insert to authenticated
  with check (profissional_id = public.perfil_profissional_atual_id() and ativo = false);
create policy veiculo_update_proprio_ou_admin on public.veiculo
  for update to authenticated
  using (profissional_id = public.perfil_profissional_atual_id() or public.eh_admin())
  with check (profissional_id = public.perfil_profissional_atual_id() or public.eh_admin());

create policy documento_select on public.documento_profissional
  for select to authenticated
  using (profissional_id = public.perfil_profissional_atual_id() or public.eh_admin());
create policy documento_insert_proprio on public.documento_profissional
  for insert to authenticated
  with check (profissional_id = public.perfil_profissional_atual_id()
              and situacao_analise = 'pendente'
              and analisado_por is null and analisado_em is null);
-- Análise (aprovar/recusar): somente função do administrador.

create policy analise_select on public.analise_profissional
  for select to authenticated
  using (profissional_id = public.perfil_profissional_atual_id() or public.eh_admin());
-- Escrita: somente função do administrador (sem autoaprovação).

-- ============ Políticas: empresas e contratos ============
create policy empresa_select on public.empresa
  for select to authenticated
  using (id = public.empresa_atual_id() or public.eh_admin() or public.eh_suporte());
create policy empresa_update_propria_ou_admin on public.empresa
  for update to authenticated
  using (id = public.empresa_atual_id() or public.eh_admin())
  with check (id = public.empresa_atual_id() or public.eh_admin());

create policy solicitacao_contrato_select on public.solicitacao_contrato
  for select to authenticated
  using (empresa_id = public.empresa_atual_id() or public.eh_admin() or public.eh_suporte());
create policy solicitacao_contrato_insert_propria on public.solicitacao_contrato
  for insert to authenticated
  with check (empresa_id = public.empresa_atual_id()
              and solicitado_por = public.pessoa_atual_id()
              and situacao = 'solicitado' and analise_admin is null);
-- Decisão: somente função do administrador.

create policy contrato_select on public.contrato_empresarial
  for select to authenticated
  using (empresa_id = public.empresa_atual_id() or public.eh_admin() or public.eh_suporte());
-- Empresa nunca edita limite/condições/situação. Escrita só do administrador.

create policy contrato_evento_select on public.contrato_evento
  for select to authenticated
  using (public.eh_admin() or exists (
    select 1 from public.contrato_empresarial c
    where c.id = contrato_id and c.empresa_id = public.empresa_atual_id()));

create policy alerta_admin_select on public.alerta_admin
  for select to authenticated using (public.eh_admin());
create policy alerta_admin_update_lido on public.alerta_admin
  for update to authenticated
  using (public.eh_admin()) with check (public.eh_admin());

-- ============ Políticas: solicitações ============
create policy solicitacao_select on public.solicitacao
  for select to authenticated
  using (
    solicitante_passageiro_id = public.perfil_passageiro_atual_id()
    or empresa_id = public.empresa_atual_id()
    or profissional_id = public.perfil_profissional_atual_id()
    or exists (
      select 1 from public.oferta_despacho o
      where o.solicitacao_id = solicitacao.id
        and o.profissional_id = public.perfil_profissional_atual_id()
        and o.resposta = 'pendente' and o.expira_em > now())
    or public.eh_admin() or public.eh_suporte()
  );
-- Criação/cancelamento/transições: somente função de servidor.

create policy parada_select on public.parada
  for select to authenticated
  using (public.eh_admin() or exists (
    select 1 from public.solicitacao s where s.id = solicitacao_id and (
      s.solicitante_passageiro_id = public.perfil_passageiro_atual_id()
      or s.empresa_id = public.empresa_atual_id()
      or s.profissional_id = public.perfil_profissional_atual_id())));

create policy oferta_select_propria_ou_admin on public.oferta_despacho
  for select to authenticated
  using (profissional_id = public.perfil_profissional_atual_id() or public.eh_admin());
-- Aceitar/recusar: somente função de servidor (aceite atômico).

create policy evento_select on public.evento_solicitacao
  for select to authenticated
  using (public.eh_admin() or public.eh_suporte() or exists (
    select 1 from public.solicitacao s where s.id = solicitacao_id and (
      s.solicitante_passageiro_id = public.perfil_passageiro_atual_id()
      or s.empresa_id = public.empresa_atual_id()
      or s.profissional_id = public.perfil_profissional_atual_id())));

create policy prova_select on public.prova_entrega
  for select to authenticated
  using (public.eh_admin() or exists (
    select 1 from public.solicitacao s where s.id = solicitacao_id and (
      s.solicitante_passageiro_id = public.perfil_passageiro_atual_id()
      or s.empresa_id = public.empresa_atual_id()
      or s.profissional_id = public.perfil_profissional_atual_id())));
-- Registro da prova: somente função de servidor.

-- ============ Políticas: GPS, chegada, espera ============
create policy presenca_select on public.presenca_profissional
  for select to authenticated
  using (
    profissional_id = public.perfil_profissional_atual_id()
    or public.eh_admin()
    or exists (
      select 1 from public.solicitacao s
      where s.id = solicitacao_atual_id
        and s.profissional_id = presenca_profissional.profissional_id
        and s.situacao in ('aceita','a_caminho_retirada','chegou_retirada','em_andamento')
        and (s.solicitante_passageiro_id = public.perfil_passageiro_atual_id()
             or s.empresa_id = public.empresa_atual_id()))
  );
-- Escrita da presença: somente função que confere online/em serviço.

create policy chegada_select on public.registro_chegada
  for select to authenticated
  using (public.eh_admin() or profissional_id = public.perfil_profissional_atual_id()
    or exists (
      select 1 from public.solicitacao s where s.id = solicitacao_id and (
        s.solicitante_passageiro_id = public.perfil_passageiro_atual_id()
        or s.empresa_id = public.empresa_atual_id())));

create policy espera_select on public.medicao_espera
  for select to authenticated
  using (public.eh_admin() or exists (
    select 1 from public.solicitacao s where s.id = solicitacao_id and (
      s.solicitante_passageiro_id = public.perfil_passageiro_atual_id()
      or s.empresa_id = public.empresa_atual_id()
      or s.profissional_id = public.perfil_profissional_atual_id())));

-- ============ Políticas: carteiras e fidelidade ============
create policy carteira_select_propria_ou_admin on public.carteira
  for select to authenticated
  using (perfil_passageiro_id = public.perfil_passageiro_atual_id()
         or perfil_profissional_id = public.perfil_profissional_atual_id()
         or public.eh_admin());
-- Saldo: nenhuma escrita pelo app.

create policy movimentacao_select on public.movimentacao_financeira
  for select to authenticated
  using (public.eh_admin() or exists (
    select 1 from public.carteira c where c.id = carteira_id and (
      c.perfil_passageiro_id = public.perfil_passageiro_atual_id()
      or c.perfil_profissional_id = public.perfil_profissional_atual_id())));
-- Livro-razão imutável: insert/update/delete negados para o app.

create policy fidelidade_select on public.fidelidade_contagem
  for select to authenticated
  using (perfil_passageiro_id = public.perfil_passageiro_atual_id()
         or empresa_id = public.empresa_atual_id()
         or public.eh_admin());

-- ============ Políticas: faturamento ============
create policy periodo_select on public.periodo_faturamento
  for select to authenticated
  using (public.eh_admin() or public.eh_suporte() or exists (
    select 1 from public.contrato_empresarial c
    where c.id = contrato_id and c.empresa_id = public.empresa_atual_id()));

create policy item_faturavel_select on public.item_faturavel
  for select to authenticated
  using (public.eh_admin() or public.eh_suporte() or exists (
    select 1 from public.contrato_empresarial c
    where c.id = contrato_id and c.empresa_id = public.empresa_atual_id()));

create policy fatura_select on public.fatura
  for select to authenticated
  using (public.eh_admin() or public.eh_suporte() or exists (
    select 1 from public.contrato_empresarial c
    where c.id = contrato_id and c.empresa_id = public.empresa_atual_id()));

create policy pagamento_select on public.pagamento_fatura
  for select to authenticated
  using (public.eh_admin() or exists (
    select 1 from public.fatura f
    join public.contrato_empresarial c on c.id = f.contrato_id
    where f.id = fatura_id and c.empresa_id = public.empresa_atual_id()));
-- Fechamento/fatura/pagamento: somente função do administrador.
-- Envio de comprovante pela empresa: restritivo por padrão (decisão pendente).

-- ============ Políticas: admin, auditoria, configuração ============
create policy admin_usuario_select_admin on public.admin_usuario
  for select to authenticated using (public.eh_admin());
-- Sem insert/update/delete pelo app: sem autopromoção. Bootstrap e
-- alterações só pelo procedimento controlado de Carlos (ver README).

create policy auditoria_select_admin on public.auditoria
  for select to authenticated using (public.eh_admin());

create policy configuracao_select_admin on public.configuracao_sistema
  for select to authenticated using (public.eh_admin());
-- App comum não lê regra interna: vê preço final / valor a receber.
-- Nova versão de tarifa: somente função do administrador, auditada.

commit;
