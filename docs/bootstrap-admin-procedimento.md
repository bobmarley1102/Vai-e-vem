# VAI E VEM — Bootstrap do administrador (Carlos)

Somente ambiente de teste. Nenhuma senha passa pelo chat nem pelo agente.

## A única ação de Carlos
1. Abrir o app de teste conectado (VAI E VEM) e criar conta de passageiro
   com o e-mail dele (o mesmo da conta Supabase) e uma senha forte que só
   ele conhece, guardada por ele.
2. Confirmar o e-mail se o Supabase enviar confirmação.
3. Avisar "conta criada" na conversa. Não mandar senha nem código.

## O que o agente faz depois (SQL único, com travas)
Arquivo `migracoes-supabase-teste/117_bootstrap_admin.sql`:
- só roda se ainda não existir nenhum administrador ativo;
- só promove a conta cujo e-mail confirmado é o e-mail do proprietário
  informado no parâmetro do procedimento (conferido em `auth.users`);
- grava `admin_usuario` papel administrador + auditoria;
- repetição não duplica nem promove outra conta (trava de admin único
  no bootstrap; novos admins futuros só por administrador existente).

## Segurança
- App não cria nem promove admin (sem grant/política; trigger anti-autopromoção).
- 2FA da conta Supabase e recuperação ficam com Carlos.
- Token de acesso do agente é revogável por Carlos a qualquer momento.
