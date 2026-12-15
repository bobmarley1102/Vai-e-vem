-- 117: bootstrap UNICO do administrador (Carlos) - executar uma vez,
-- depois que Carlos criar e confirmar a conta dele no app de teste.
-- Substituir __EMAIL_PROPRIETARIO__ pelo e-mail confirmado dele no ato.
-- Travas: nenhum admin ativo existente; e-mail confirmado em auth.users.
begin;
do $$
declare v_uid uuid; v_email text := lower('__EMAIL_PROPRIETARIO__');
begin
  if exists (select 1 from public.admin_usuario where papel='administrador' and ativo) then
    raise exception 'bootstrap_ja_realizado';
  end if;
  select id into v_uid from auth.users
    where lower(email) = v_email and email_confirmed_at is not null;
  if v_uid is null then raise exception 'conta_proprietario_nao_confirmada'; end if;
  insert into public.admin_usuario (auth_user_id, nome, papel)
    values (v_uid, 'Carlos', 'administrador');
  insert into public.auditoria (ator_tipo, acao, entidade, resumo_depois, origem)
    values ('sistema','bootstrap_admin','admin_usuario',
      jsonb_build_object('auth_user_id', v_uid), 'procedimento_proprietario');
end $$;
commit;
