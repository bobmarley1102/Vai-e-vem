# VAI E VEM

Corridas e entregas do seu jeito.

Repositorio oficial do VAI E VEM (proprietario: Carlos). Ambiente de teste.

## Versao importada
- Prototipo aprovado com GPS Etapa 1 (modos de operacao aprovados pelo proprietario)
- Pacote Android de teste: `com.vaievem.integrado.prototipo`
- versionCode 2 / versionName `prototipo-2-gps-etapa1`
- HTML principal md5: `e79eba28bf4e40da44672bc3ca34e1bb`

## Estrutura
- `app/` codigo aprovado (HTML/JS) e PWA complementar
- `android/` fonte Android (WebView), manifesto, recursos e script de build de teste
- `docs/` documento principal, plano tecnico e consolidacao
- `supabase/migrations/` pacote de migracoes aprovado para revisao (31 tabelas essenciais); aplicacao no Supabase de teste e etapa separada autorizada pelo proprietario
- `tests/` reservado

## Regras
- Nao versionar senhas, chaves secretas, service_role ou keystore.
- Tarifas, funcionalidades e regras aprovadas nao devem ser alteradas sem autorizacao do proprietario.
- Integracao Supabase/FCM e publicacao dependem de autorizacao expressa por etapa.
- Icones PNG binarios nao entraram neste snapshot (limite UTF-8 do conector); permanecem no backup local.
