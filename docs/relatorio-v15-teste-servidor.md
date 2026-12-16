# VAI E VEM — relatório v15 (teste-servidor)

Data: 2026-12-16 · Somente ambiente de TESTE gratuito.
Sem produção, sem custo, sem publicar, sem dinheiro real.
Correção de acesso autorizada: e-mail de recuperação não chegou.

## Diagnóstico do e-mail
- Configuração de autenticação do Supabase de teste conferida:
  sem SMTP próprio (`smtp_host` nulo), limite de e-mails
  `rate_limit_email_sent = 2` por hora para o projeto inteiro,
  redirecionamento `vai-e-vem://auth-callback` liberado,
  template de recuperação padrão (inglês).
- Pedido de recuperação repetido retornou
  `429 over_email_send_rate_limit` ("email rate limit exceeded")
  e `recovery_sent_at` da conta continuou nulo: nenhum e-mail
  foi enviado — não era spam nem erro de digitação.
- A conta de Carlos está preservada: e-mail confirmado,
  passageiro ativo, profissional aprovado, administrador ativo.
- Correção definitiva do e-mail (produção/piloto): SMTP próprio
  gratuito em nome de Carlos ou provedor de e-mail; não contratado
  sem autorização. Template personalizado também depende disso.

## Alternativa segura implementada (v15)
- Migração `132_recuperacao_codigo_admin.sql` aplicada e
  reaplicada sem erro só no Supabase de teste.
- Código único gerado pelo administrador após confirmar a
  identidade por canal confiável; no servidor fica só o resumo
  SHA-256 ligado ao e-mail, validade curta, uso único,
  máximo de 5 tentativas, tabela com RLS forçado sem acesso
  do app, troca registrada em auditoria e sessões antigas
  encerradas na troca.
- App v15: em **Já tenho conta → Tenho um código de
  recuperação**, a pessoa digita e-mail, código e nova senha;
  o servidor confere e o app já entra com a senha nova.
- Mensagem de limite de e-mail corrigida: avisa o limite do
  servidor de teste e aponta para o código de recuperação.
- Código de Carlos gerado com validade de 2 horas, entregue
  fora da conversa em arquivo com link expirável (quem tiver
  o link acessa — enviar só para Carlos). Código não consta
  neste relatório nem no chat.

## APK
- `vai-e-vem-teste-servidor-15.apk`, 824.265 bytes,
  versionCode 15, versionName `teste-servidor-15`, pacote
  `com.vaievem.teste.servidor`, mesma assinatura (instala
  por cima da v14).
- SHA-256 APK:
  `cce7b580ab20114910218d3ebd9c387f481130ebc85d61053ecfda6f7281ab2c`
- Asset `assets/index.html` extraído idêntico à fonte
  (SHA-256 `1d7dec587b440e6a73e9eda2759f095442f6a23dc4de7878f2fb0db67f577d61`).
- Link Muse expira 2026-12-18 16:39 America/Sao_Paulo:
  https://muse.ai/files/1553352767852198/1487065226953390/jo3y8x887me5ex9qhet88nri/vai-e-vem-teste-servidor-15.apk
- Backup da v14 antes: `backup-teste-servidor-v14-antes-v15/`.
- APKs antigos preservados (md5 Passageiro v1.3.0
  `4f535bdff65275ef52e0aab3ad016279`, Profissional v1.3
  `3c6541e1efba7e954822e3fe076579ea`).

## Testes
- Conta fictícia confirmada criada só no teste e removida ao
  final (restantes: 0), fluxo completo pela API pública do app:
  login com senha antiga OK; código errado recusado
  (`codigo_recuperacao_invalido`); código certo trocou a senha;
  login com senha nova OK; senha antiga recusada depois;
  reuso do código recusado.
- Sintaxe dos scripts do HTML conferida; APK assinado v2/v3
  verificado; asset idêntico à fonte; sem `service_role` no app.
- Observação: em repetições do teste houve quedas de conexão
  pontuais da API de autenticação; nas execuções completas o
  fluxo aprovou.

## Como Carlos entra agora
1. Instalar a v15 por cima da v14.
2. Abrir o arquivo do código (link separado, só para ele).
3. No app: **Já tenho conta → Tenho um código de
   recuperação**, digitar o e-mail, o código e criar a nova
   senha. O app entra direto na conta dele.

## Pendências
- Carlos usar o código dentro da validade (2 horas da geração;
  se vencer, gerar outro) e confirmar que entrou.
- SMTP próprio gratuito para e-mails de verdade no piloto,
  em conta dele, só com autorização.
- Chuva manual continua ligada no teste.
- Produção não alterada.
