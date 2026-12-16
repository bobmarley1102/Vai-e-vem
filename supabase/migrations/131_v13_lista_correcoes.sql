-- 131 v13: lista de correcoes da v12 (somente Supabase de TESTE).
-- 1) Limpeza de veiculos de exemplo da conta do Carlos: moto de exemplo
--    sai, moto real fica aprovada e em uso, carro fica documentos
--    pendentes (so recebe ofertas de carro apos aprovacao no admin).
-- 2) Cadastro profissional: RG, CPF e comprovante de endereco, alem de
--    CNH e documento do veiculo -- somente verificacao, nunca cliente.
-- 3) Painel admin simplificado: resumo, profissionais, empresas e
--    tarifas (somente admin verificado no servidor).
begin;

-- ===== 1) limpeza de veiculos de exemplo =====
do $$
declare v_admin uuid; v_prof uuid; v_removidos integer;
begin
  select id into v_admin from public.admin_usuario
    where papel = 'administrador' and ativo order by criado_em limit 1;
  select pp.id into v_prof
    from public.perfil_profissional pp
    join public.pessoa p on p.id = pp.pessoa_id
    join public.admin_usuario au on au.auth_user_id = p.auth_user_id
    where au.papel = 'administrador' and au.ativo
    order by pp.criado_em limit 1;
  if v_prof is not null then
    -- placa de exemplo nao e veiculo real de ninguem nesta conta.
    -- Se pedidos de teste ja referenciam o registro, nao apagar o
    -- historico: desativa, marca documentos recusados e a lista de
    -- veiculos salvos esconde placas de exemplo (abaixo).
    begin
      delete from public.veiculo
       where profissional_id = v_prof
         and upper(replace(placa, '-', '')) = 'ABC1D23';
      get diagnostics v_removidos = row_count;
    exception when foreign_key_violation then
      update public.veiculo
         set ativo = false, documentos_situacao = 'recusado',
             atualizado_em = now()
       where profissional_id = v_prof
         and upper(replace(placa, '-', '')) = 'ABC1D23';
      v_removidos := 0;
    end;
    -- moto real do Carlos: aprovada e em uso
    update public.veiculo
       set documentos_situacao = 'aprovado', ativo = true,
           atualizado_em = now()
     where profissional_id = v_prof and tipo = 'moto'
       and upper(replace(placa, '-', '')) = 'UFI9B25';
    -- carro salvo: documentos pendentes ate aprovacao no admin
    update public.veiculo
       set documentos_situacao = 'pendente', ativo = false,
           atualizado_em = now()
     where profissional_id = v_prof and tipo = 'carro';
    -- nenhum outro veiculo ativo alem da moto real
    update public.veiculo set ativo = false, atualizado_em = now()
     where profissional_id = v_prof and ativo
       and upper(replace(placa, '-', '')) <> 'UFI9B25';
    if v_admin is not null then
      insert into public.auditoria (ator_tipo, ator_id, acao, entidade,
        entidade_id, resumo_depois, origem)
      values ('admin', v_admin, 'limpeza_veiculos_exemplo_v13',
        'perfil_profissional', v_prof,
        jsonb_build_object('removidos', v_removidos,
          'moto_real', 'UFI9B25 aprovada e em uso',
          'carro', 'documentos pendentes'),
        'migracao_131');
    end if;
  end if;
end $$;

-- veiculos salvos: placa de exemplo nunca aparece na conta
create or replace function public.listar_veiculos_v12()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_prof uuid := public.perfil_profissional_atual_id();
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  return jsonb_build_object('veiculos', (select coalesce(jsonb_agg(
      jsonb_build_object(
        'veiculo_id', id, 'tipo', tipo, 'placa', placa, 'modelo', modelo,
        'cor', cor, 'ano', ano, 'ativo', ativo,
        'documentos_situacao', documentos_situacao,
        'documentos_validade', documentos_validade,
        'documentos_em_dia', documentos_situacao = 'aprovado'
          and (documentos_validade is null
               or documentos_validade >= current_date),
        'recebe_ofertas', documentos_situacao = 'aprovado'
          and (documentos_validade is null
               or documentos_validade >= current_date))
      order by ativo desc, criado_em), '[]'::jsonb)
    from public.veiculo
    where profissional_id = v_prof
      and upper(replace(placa, '-', '')) <> 'ABC1D23'));
end $$;

-- placa de exemplo nao entra mais como veiculo de conta nenhuma
create or replace function public.cadastrar_veiculo_v12(
  p_tipo text, p_placa text, p_modelo text default null,
  p_cor text default null, p_ano integer default null,
  p_tornar_padrao boolean default true)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare v_r jsonb; v_id uuid;
begin
  if upper(regexp_replace(coalesce(p_placa,''), '[^A-Za-z0-9]', '', 'g'))
       in ('ABC1D23', 'ABC1234') then
    raise exception 'placa_exemplo_nao_permitida';
  end if;
  v_r := public.cadastrar_veiculo(p_tipo,p_placa,p_modelo,p_cor,p_ano,
    p_tornar_padrao);
  v_id := (v_r->>'veiculo_id')::uuid;
  return v_r || jsonb_build_object(
    'documentos_situacao', (select documentos_situacao from public.veiculo
      where id = v_id),
    'documentos_validade', (select documentos_validade from public.veiculo
      where id = v_id),
    'recebe_ofertas', (select documentos_situacao = 'aprovado'
        and (documentos_validade is null
             or documentos_validade >= current_date)
      from public.veiculo where id = v_id),
    'aviso', case when (select documentos_situacao from public.veiculo
                          where id = v_id) = 'aprovado' then null
      else 'documentos_pendentes_de_analise_admin' end);
end $$;

-- ===== 2) dados de verificacao do profissional (RG/CPF/endereco) =====
create table if not exists public.profissional_dados_verificacao (
  profissional_id uuid primary key
    references public.perfil_profissional(id) on delete restrict,
  rg text,
  cpf text,
  comprovante_endereco text,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
alter table public.profissional_dados_verificacao enable row level security;
alter table public.profissional_dados_verificacao force row level security;
-- sem policy e sem grant para o app: leitura/escrita so por funcao de
-- servidor (dono ve o proprio envio; admin ve mascarado na lista).
revoke all on public.profissional_dados_verificacao from public, anon, authenticated;

create or replace function public.registrar_documentos_profissional_v13(
  p_rg text default null, p_cpf text default null,
  p_comprovante_endereco text default null,
  p_tipos text[] default array['rg','cpf','comprovante_endereco','cnh','crlv'])
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare
  v_prof uuid := public.perfil_profissional_atual_id();
  v_cpf text := regexp_replace(coalesce(p_cpf,''), '\D', '', 'g');
  v_tipo text; v_registrados text[] := array[]::text[];
begin
  if v_prof is null then raise exception 'perfil_profissional_necessario'; end if;
  if length(trim(coalesce(p_rg,''))) < 5 then raise exception 'rg_obrigatorio'; end if;
  if length(v_cpf) <> 11 or v_cpf ~ '^(\d)\1+$' then
    raise exception 'cpf_invalido'; end if;
  if length(trim(coalesce(p_comprovante_endereco,''))) < 8 then
    raise exception 'comprovante_endereco_obrigatorio'; end if;
  insert into public.profissional_dados_verificacao
    (profissional_id, rg, cpf, comprovante_endereco)
  values (v_prof, trim(p_rg), v_cpf, trim(p_comprovante_endereco))
  on conflict (profissional_id) do update
    set rg = excluded.rg, cpf = excluded.cpf,
        comprovante_endereco = excluded.comprovante_endereco,
        atualizado_em = now();
  foreach v_tipo in array coalesce(p_tipos, array[]::text[]) loop
    if v_tipo in ('rg','cpf','comprovante_endereco','cnh','crlv',
                  'selfie','foto_veiculo') then
      if not exists (select 1 from public.documento_profissional
                      where profissional_id = v_prof and tipo = v_tipo
                        and situacao_analise in ('pendente','aprovado')) then
        insert into public.documento_profissional
          (profissional_id, tipo, arquivo_caminho, situacao_analise)
        values (v_prof, v_tipo, 'aguardando_envio_seguro', 'pendente');
      end if;
      v_registrados := v_registrados || v_tipo;
    end if;
  end loop;
  return jsonb_build_object('registrado', true,
    'documentos', to_jsonb(v_registrados),
    'situacao', 'pendente_de_analise_admin',
    'aviso', 'Documentos somente para verificacao; nunca aparecem para o cliente.');
end $$;

-- ===== 3) painel admin simplificado (somente admin) =====
create or replace function public.admin_resumo_v13()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  return jsonb_build_object(
    'pedidos_hoje', (select count(*) from public.solicitacao
      where criada_em >= date_trunc('day', now())),
    'pedidos_aguardando', (select count(*) from public.solicitacao
      where situacao in ('criada','ofertada')),
    'profissionais_online', (select count(*) from public.perfil_profissional
      where online and situacao_aprovacao = 'aprovado'),
    'profissionais_em_analise', (select count(*) from public.perfil_profissional
      where situacao_aprovacao = 'em_analise'),
    'veiculos_documentos_pendentes', (select count(*) from public.veiculo
      where documentos_situacao = 'pendente'),
    'empresas', (select count(*) from public.empresa),
    'contratos_ativos', (select count(*) from public.contrato_empresarial
      where situacao = 'ativo'),
    'faturas_abertas', (select count(*) from public.fatura
      where situacao in ('aberta','gerada','bloqueada','parcialmente_paga','atrasada')),
    'faturas_abertas_centavos', (select coalesce(sum(valor_centavos),0)
      from public.fatura
      where situacao in ('aberta','gerada','bloqueada','parcialmente_paga','atrasada')),
    'chuva_manual', coalesce((select (valor->>'chuva_manual_ativa')::boolean
      from public.configuracao_sistema where chave = 'dinamica'
      order by versao desc limit 1), false));
end $$;

create or replace function public.admin_listar_profissionais_v13()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  return jsonb_build_object('profissionais', coalesce((
    select jsonb_agg(x order by x->>'situacao_aprovacao', x->>'nome')
    from (
      select jsonb_build_object(
        'perfil_profissional_id', pp.id,
        'nome', p.nome,
        'whatsapp', pp.whatsapp_login,
        'categoria', pp.categoria,
        'situacao_aprovacao', pp.situacao_aprovacao,
        'online', pp.online,
        'cpf_mascarado', case when d.cpf is null then null
          else '***.***.***-' || right(d.cpf, 2) end,
        'tem_rg', d.rg is not null,
        'tem_comprovante_endereco', d.comprovante_endereco is not null,
        'documentos', coalesce((select jsonb_agg(jsonb_build_object(
            'tipo', doc.tipo, 'situacao', doc.situacao_analise)
            order by doc.tipo)
          from public.documento_profissional doc
          where doc.profissional_id = pp.id), '[]'::jsonb),
        'veiculos', coalesce((select jsonb_agg(jsonb_build_object(
            'veiculo_id', v.id, 'tipo', v.tipo, 'placa', v.placa,
            'modelo', v.modelo, 'cor', v.cor, 'ano', v.ano,
            'ativo', v.ativo, 'documentos_situacao', v.documentos_situacao)
            order by v.ativo desc, v.criado_em)
          from public.veiculo v where v.profissional_id = pp.id), '[]'::jsonb)
      ) as x
      from public.perfil_profissional pp
      join public.pessoa p on p.id = pp.pessoa_id
      left join public.profissional_dados_verificacao d
        on d.profissional_id = pp.id
    ) s), '[]'::jsonb));
end $$;

create or replace function public.admin_listar_empresas_v13()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  return jsonb_build_object('empresas', coalesce((
    select jsonb_agg(x order by x->>'razao_social')
    from (
      select jsonb_build_object(
        'empresa_id', e.id,
        'razao_social', e.razao_social,
        'nome_fantasia', e.nome_fantasia,
        'contrato_situacao', (select c.situacao
          from public.contrato_empresarial c where c.empresa_id = e.id
          order by c.criado_em desc limit 1),
        'limite_centavos', (select c.limite_credito_centavos
          from public.contrato_empresarial c where c.empresa_id = e.id
            and c.situacao = 'ativo' order by c.criado_em desc limit 1),
        'faturas_abertas', (select count(*) from public.fatura f
          join public.contrato_empresarial c on c.id = f.contrato_id
          where c.empresa_id = e.id
            and f.situacao in ('aberta','gerada','bloqueada','parcialmente_paga','atrasada')),
        'faturas_abertas_centavos', (select coalesce(sum(f.valor_centavos),0)
          from public.fatura f
          join public.contrato_empresarial c on c.id = f.contrato_id
          where c.empresa_id = e.id
            and f.situacao in ('aberta','gerada','bloqueada','parcialmente_paga','atrasada'))
      ) as x
      from public.empresa e
    ) s), '[]'::jsonb));
end $$;

create or replace function public.admin_estado_tarifas_v13()
returns jsonb language plpgsql stable security definer
set search_path = public, pg_temp as $$
declare v_valor jsonb; v_versao integer;
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  select valor, versao into v_valor, v_versao
    from public.configuracao_sistema
   where chave = 'tarifas' and vigente_desde <= now()
   order by versao desc limit 1;
  return jsonb_build_object('versao', v_versao, 'tarifas', v_valor,
    'aviso', 'Valores internos em centavos/km. Cliente e empresa veem somente o preco final.');
end $$;

create or replace function public.admin_atualizar_tarifas_v13(p_config jsonb)
returns jsonb language plpgsql security definer
set search_path = public, pg_temp as $$
declare
  v_admin uuid := public.admin_atual_id_v11();
  v_atual public.configuracao_sistema%rowtype;
  v_valor jsonb; v_nova integer; v_chave text; v_num numeric;
  v_permitidas text[] := array[
    'corrida_moto_centavos_km','corrida_carro_centavos_km',
    'corrida_moto_minimo_centavos',
    'entrega_pf_moto_centavos_km','entrega_pf_carro_centavos_km',
    'entrega_pf_moto_minimo_centavos','entrega_pf_carro_minimo_centavos'];
begin
  if not public.eh_admin() then raise exception 'somente_admin'; end if;
  if p_config is null or jsonb_typeof(p_config) <> 'object' then
    raise exception 'config_tarifas_invalida'; end if;
  perform pg_advisory_xact_lock(hashtext('vai_e_vem:config:tarifas'));
  select * into v_atual from public.configuracao_sistema
   where chave = 'tarifas' and vigente_desde <= now()
   order by versao desc limit 1;
  if v_atual.id is null then raise exception 'tarifas_nao_encontradas'; end if;
  v_valor := v_atual.valor;
  foreach v_chave in array v_permitidas loop
    if p_config ? v_chave then
      v_num := (p_config->>v_chave)::numeric;
      if v_num is null or v_num < 0 or v_num > 100000
         or v_num <> floor(v_num) then
        raise exception 'tarifa_invalida: %', v_chave; end if;
      v_valor := jsonb_set(v_valor, array[v_chave], to_jsonb(v_num::bigint));
    end if;
  end loop;
  if p_config ? 'empresarial' then
    declare v_mod text; v_campo text;
    begin
      foreach v_mod in array array['economica','normal','urgente'] loop
        foreach v_campo in array array['moto_centavos_km','carro_centavos_km'] loop
          if p_config->'empresarial'->v_mod ? v_campo then
            v_num := (p_config->'empresarial'->v_mod->>v_campo)::numeric;
            if v_num is null or v_num < 0 or v_num > 100000
               or v_num <> floor(v_num) then
              raise exception 'tarifa_invalida: empresarial.%.%', v_mod, v_campo;
            end if;
            v_valor := jsonb_set(v_valor,
              array['empresarial', v_mod, v_campo], to_jsonb(v_num::bigint));
          end if;
        end loop;
      end loop;
      if p_config->'empresarial' ? 'minimo_centavos' then
        v_num := (p_config->'empresarial'->>'minimo_centavos')::numeric;
        if v_num is null or v_num < 0 or v_num > 100000
           or v_num <> floor(v_num) then
          raise exception 'tarifa_invalida: empresarial.minimo_centavos';
        end if;
        v_valor := jsonb_set(v_valor,
          array['empresarial','minimo_centavos'], to_jsonb(v_num::bigint));
      end if;
    end;
  end if;
  if v_valor = v_atual.valor then
    return jsonb_build_object('versao', v_atual.versao, 'repetida', true,
      'tarifas', v_valor);
  end if;
  select coalesce(max(versao),0)+1 into v_nova
    from public.configuracao_sistema where chave = 'tarifas';
  insert into public.configuracao_sistema
    (chave, versao, valor, vigente_desde, criado_por, motivo)
  values ('tarifas', v_nova, v_valor, now(), v_admin,
    '131 v13: tarifas atualizadas pelo painel admin (teste)');
  insert into public.auditoria (ator_tipo, ator_id, acao, entidade,
    entidade_id, resumo_antes, resumo_depois, origem)
  values ('admin', v_admin, 'atualizar_tarifas', 'configuracao_sistema',
    null, jsonb_build_object('versao', v_atual.versao),
    jsonb_build_object('versao', v_nova), 'funcao_servidor');
  return jsonb_build_object('versao', v_nova, 'repetida', false,
    'tarifas', v_valor);
end $$;

revoke all on function public.registrar_documentos_profissional_v13(text,text,text,text[])
  from public, anon;
revoke all on function public.admin_resumo_v13() from public, anon;
revoke all on function public.admin_listar_profissionais_v13() from public, anon;
revoke all on function public.admin_listar_empresas_v13() from public, anon;
revoke all on function public.admin_estado_tarifas_v13() from public, anon;
revoke all on function public.admin_atualizar_tarifas_v13(jsonb) from public, anon;
grant execute on function public.registrar_documentos_profissional_v13(text,text,text,text[])
  to authenticated;
grant execute on function public.admin_resumo_v13() to authenticated;
grant execute on function public.admin_listar_profissionais_v13() to authenticated;
grant execute on function public.admin_listar_empresas_v13() to authenticated;
grant execute on function public.admin_estado_tarifas_v13() to authenticated;
grant execute on function public.admin_atualizar_tarifas_v13(jsonb) to authenticated;

commit;
