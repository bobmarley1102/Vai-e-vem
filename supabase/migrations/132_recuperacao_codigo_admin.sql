-- 132 v15: recuperacao de acesso por codigo unico gerado pelo
-- administrador (somente Supabase de TESTE, sem custo).
-- Motivo: o e-mail embutido do Supabase sem SMTP proprio permite so
-- 2 e-mails/hora no projeto inteiro (rate_limit_email_sent=2,
-- smtp_host nulo); o pedido de recuperacao de Carlos retornou
-- 429 over_email_send_rate_limit e nenhum e-mail foi enviado.
-- O codigo nunca fica guardado em texto puro: so o resumo SHA-256
-- ligado ao e-mail. Validade curta, uso unico, tentativas limitadas.
-- Geracao do codigo: somente administrador/operador fora do app
-- (SQL direto), apos confirmar a identidade por canal confiavel.
-- O app (anon) so consegue TROCAR a senha apresentando o codigo.
begin;

create table if not exists public.codigo_recuperacao_acesso (
  id uuid primary key default gen_random_uuid(),
  auth_user_id uuid not null,
  email text not null,
  codigo_hash text not null,
  expira_em timestamptz not null,
  tentativas integer not null default 0,
  usado_em timestamptz,
  criado_em timestamptz not null default now(),
  constraint codigo_recuperacao_tentativas_ck
    check (tentativas >= 0 and tentativas <= 5)
);
create index if not exists codigo_recuperacao_email_idx
  on public.codigo_recuperacao_acesso (lower(email), criado_em desc);

alter table public.codigo_recuperacao_acesso enable row level security;
alter table public.codigo_recuperacao_acesso force row level security;
revoke all on public.codigo_recuperacao_acesso from anon, authenticated;

create or replace function public.recuperar_acesso_com_codigo(
  p_email text, p_codigo text, p_nova_senha text)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions, auth, pg_temp
as $$
declare
  v_email text := lower(trim(coalesce(p_email, '')));
  v_codigo text := upper(regexp_replace(coalesce(p_codigo, ''),
                     '[^A-Za-z0-9]', '', 'g'));
  v_reg public.codigo_recuperacao_acesso%rowtype;
  v_hash text;
begin
  if v_email = '' or length(v_codigo) < 8 then
    raise exception 'codigo_recuperacao_invalido';
  end if;
  if length(coalesce(p_nova_senha, '')) < 6 then
    raise exception 'senha_curta';
  end if;

  select * into v_reg
    from public.codigo_recuperacao_acesso
   where lower(email) = v_email
     and usado_em is null
     and expira_em > now()
     and tentativas < 5
   order by criado_em desc
   limit 1
   for update;
  if not found then
    raise exception 'codigo_recuperacao_invalido';
  end if;

  v_hash := encode(extensions.digest(
    v_email || ':' || v_codigo, 'sha256'), 'hex');
  if v_hash <> v_reg.codigo_hash then
    update public.codigo_recuperacao_acesso
       set tentativas = tentativas + 1
     where id = v_reg.id;
    raise exception 'codigo_recuperacao_invalido';
  end if;

  update auth.users
     set encrypted_password = extensions.crypt(
           p_nova_senha, extensions.gen_salt('bf', 10)),
         recovery_token = '',
         recovery_sent_at = null,
         reauthentication_token = '',
         updated_at = now()
   where id = v_reg.auth_user_id
     and lower(email) = v_email;
  if not found then
    raise exception 'codigo_recuperacao_invalido';
  end if;

  -- encerra sessoes antigas: entra de novo com a senha nova
  delete from auth.sessions where user_id = v_reg.auth_user_id;
  delete from auth.refresh_tokens
   where user_id = v_reg.auth_user_id::text;

  update public.codigo_recuperacao_acesso
     set usado_em = now()
   where id = v_reg.id;

  insert into public.auditoria
    (ator_tipo, ator_id, acao, entidade, entidade_id, origem)
  values ('sistema', null, 'recuperacao_acesso_com_codigo',
          'auth_user', v_reg.auth_user_id, 'app_v15');

  return jsonb_build_object('ok', true);
end;
$$;

revoke all on function public.recuperar_acesso_com_codigo(text, text, text)
  from public;
grant execute on function public.recuperar_acesso_com_codigo(text, text, text)
  to anon, authenticated;

commit;
