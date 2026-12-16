-- 127: patch v11 (teste) - vigencia de config igual a anterior com versao
-- maior nao e retroativa; sem isso duas atualizacoes do admin na mesma
-- transacao colidiam (achado nos testes_126). Ja incluido no fim da 126
-- para replay limpo; este arquivo aplica o mesmo patch no banco atual.
begin;

-- vigencia igual a anterior com versao maior nao e retroativa (duas
-- atualizacoes do admin na mesma transacao/segundo nao podem colidir)
create or replace function public.validar_nova_configuracao()
returns trigger language plpgsql security definer
set search_path = public, pg_temp as $$
declare maior_versao integer; maior_vigencia timestamptz;
begin
  if current_user not in ('postgres','service_role','supabase_admin') then
    raise exception 'configuracao somente por funcao de servidor do administrador'
      using errcode = '42501';
  end if;
  if exists (select 1 from public.configuracao_sistema
              where chave = new.chave and versao = new.versao) then
    return new;
  end if;
  select max(versao), max(vigente_desde) into maior_versao, maior_vigencia
    from public.configuracao_sistema where chave = new.chave;
  if maior_versao is not null and new.versao <= maior_versao then
    raise exception 'versao de configuracao deve ser maior que a atual'
      using errcode = '23514';
  end if;
  if maior_vigencia is not null and new.vigente_desde < maior_vigencia then
    raise exception 'vigencia de configuracao nao pode ser retroativa'
      using errcode = '23514';
  end if;
  if new.vigente_desde < now() - interval '5 minutes' then
    raise exception 'vigencia de configuracao nao pode nascer no passado'
      using errcode = '23514';
  end if;
  if maior_versao is not null and new.criado_por is null then
    raise exception 'nova versao de configuracao exige administrador'
      using errcode = '23514';
  end if;
  return new;
end $$;
revoke all on function public.validar_nova_configuracao() from public, anon, authenticated;

commit;
