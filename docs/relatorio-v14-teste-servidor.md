# VAI E VEM — relatório v14 (teste-servidor)

Data: 2026-12-16 · Somente ambiente de TESTE gratuito (Supabase de teste).
Sem produção, sem dinheiro real, sem custo, sem publicar.
Correção urgente de acesso autorizada por Carlos após não conseguir entrar
na v13, mais o espaço de parcerias pedido na tela de entrada.

## APK
- `vai-e-vem-teste-servidor-14.apk`, 824.265 bytes, versionCode 14,
  versionName `teste-servidor-14`, pacote `com.vaievem.teste.servidor`,
  mesma assinatura da v13 (atualiza por cima, sem perder sessão/dados).
- SHA-256 APK: `97c3558b979191ff79e67d8d3159df0af3a5260bfbf9fa180daf41f4d483d753`
- Asset `assets/index.html` extraído idêntico à fonte (SHA-256
  `0a9434b6d3a2e3b1e8c297ee597491c880c1bb53587a50a5a316559c172f9990`).
- Link Muse expira 2026-12-18 16:15 America/Sao_Paulo; quem tiver o link
  baixa — enviar só para pessoas de confiança:
  https://muse.ai/files/1553352767852198/1338877131713733/nm92huprhlkyaiu678eazvpg/vai-e-vem-teste-servidor-14.apk
- Backup da v13 antes: `backup-teste-servidor-v13-antes-v14/`.

## Diagnóstico do acesso
- A conta de Carlos existe no servidor de teste, e-mail confirmado,
  pessoa ativa, perfil de passageiro ativo, perfil profissional
  aprovado e administrador ativo. Nada foi apagado ou recriado.
- O erro do Supabase Auth para senha incorreta vem em `msg`/`error_code`
  (`invalid_credentials`), mas o app só lia `message`. Resultado: qualquer
  erro de acesso virava “Não deu certo agora. Confira a conexão…”, mesmo
  com a internet funcionando. Criar a conta de novo com o mesmo e-mail não
  troca a senha original, e o app não avisava isso.
- Ao abrir, qualquer falha ao confirmar a sessão apagava a sessão salva,
  inclusive falha temporária de rede/servidor.

## O que entrou
1. **Erro de acesso claro**: e-mail/senha incorretos, e-mail não
   confirmado, conta já existente, senha fraca, e-mail inválido, muitas
   tentativas e sessão vencida têm mensagens próprias. “Sem conexão” só
   aparece em falha real de rede.
2. **Conta já existente**: cadastro com e-mail que já tem conta avisa que
   criar de novo não troca a senha e direciona para entrar com a senha
   original ou recuperar a senha.
3. **Esqueci minha senha** na tela de entrada: envia link de recuperação
   do Supabase de teste; o link volta para o aplicativo
   (`vai-e-vem://auth-callback`, liberado na configuração de teste) e abre
   a tela **Criar nova senha**. Link de confirmação de e-mail também volta
   para o aplicativo.
4. **Sessão preservada**: falha temporária ao abrir não apaga mais a
   sessão salva; só sessão realmente vencida/inválida é limpa.
5. **Criação de perfil com nova tentativa** em falha de rede (função do
   servidor é idempotente, não duplica perfil/carteira).
6. **Tela de entrada**: removido o bloco de informações debaixo;
   ficou só um espaço vazio reservado para parcerias futuras, sem texto
   nem conteúdo.
7. Nenhuma funcionalidade existente foi removida; tarifas, regras,
   despacho, carteira, empresa, administrador e demais telas preservados.

## Testes
- Usuário fictício confirmado criado só no Supabase de teste e removido
  ao final (restantes: 0): senha errada retornou `invalid_credentials`;
  login correto abriu sessão; estado sem perfil; criação de perfil de
  passageiro; estado com pessoa/perfil; troca de senha pelo mesmo
  endpoint da tela nova; entrada com a senha nova; senha antiga recusada.
- Sintaxe dos 7 scripts do HTML conferida; mensagens de acesso testadas;
  telas de entrada/login/nova senha conferidas; leitura do link de
  recuperação testada (válido abre nova senha, vencido volta ao login).
- Build Android assinado v2/v3 verificado, mesma assinatura da v13;
  asset idêntico à fonte; link de retorno presente no manifesto do APK;
  sem `service_role`/segredo no app.
- APKs antigos preservados (md5 Passageiro v1.3.0
  `4f535bdff65275ef52e0aab3ad016279`, Profissional v1.3
  `3c6541e1efba7e954822e3fe076579ea`).

## Como Carlos entra agora
1. Instalar a v14 por cima da v13.
2. Em **Já tenho conta**, entrar com o e-mail e a **senha original** da
   conta (a de quando a conta foi criada, não uma senha nova de cadastro).
3. Se não lembrar a senha original: digitar o e-mail, tocar
   **Esqueci minha senha**, abrir o e-mail neste celular, tocar no link
   (ele volta para o aplicativo) e criar a nova senha na tela que abre.

## Pendências
- Teste de Carlos em aparelho real: entrar com a senha original ou
  recuperar pelo link e confirmar que abre na conta dele (passageiro,
  profissional aprovado e administrador).
- Template de e-mail personalizado com código é recurso pago no Supabase
  gratuito sem SMTP próprio — não foi contratado; vale o link que volta
  para o aplicativo.
- Chuva manual continua ligada no teste — desligar quando parar de
  chover/testar.
- Push FCM remoto depende do Firebase gratuito de Carlos; Pix real
  depende de contrato/credenciais futuras (segue simulação).
- Produção não alterada; sem publicação, migração definitiva ou
  dinheiro real.
