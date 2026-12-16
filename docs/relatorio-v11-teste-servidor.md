# VAI E VEM — relatório v11 (teste-servidor)

Data: 2026-12-16 · Somente ambiente de TESTE gratuito (Supabase de teste).
Sem produção, sem dinheiro real, sem custo, sem publicar na Play Store.

## 1) APK / link

- Arquivo: `vai-e-vem-teste-servidor-11.apk` (721.792 bytes)
- Link Muse (expira em 2026-12-18 11:07, horário de São Paulo; quem tiver o
  link consegue baixar): https://muse.ai/files/1553352767852198/2251507302389954/7ici59nadqyk5we2cbm0r5yr/vai-e-vem-teste-servidor-11.apk
- SHA-256 do APK: `797a364d0679ab9e7132ca5cc35095c60f839838c34da59875cbe44762a6a35e`
- Instala por cima da v10 (mesmo pacote e mesma assinatura), sem perder dados.

## 2) Versão

- `versionName teste-servidor-11`, `versionCode 11`
- Pacote: `com.vaievem.teste.servidor` (o mesmo da v10)
- Assinatura: mesmo certificado da v10
  (SHA-256 `03e10dec717c96e4ebc13a101ff395465c35e33a3b7283e17baf2a35f9b5946c`)
- Integra o contrato `api-v11.md` (migrações 126/127 já aplicadas só no teste).

## 3) Melhorias implementadas (lista autorizada em 2026-12-16)

1. **Despacho automático**: criar pedido já despacha no servidor para
   profissionais aprovados, online, livres, com preferência e veículo ativo
   compatíveis e posição fresca dentro do raio. Ofertas aparecem sozinhas
   (busca automática a cada 5 s com app aberto; serviço Android em segundo
   plano — item 6). Recusar não gera punição; quem aceita primeiro fica com o
   serviço e a oferta some para os outros. Fim do despacho manual do admin.
2. **Botão Administrador só do proprietário**: aparece somente quando o
   servidor confirma `eh_admin` na conta (`meu_estado_v11`); para cliente e
   profissional comum o botão e o painel nem aparecem, e erro de tela não
   abre mais o painel. O painel ganhou controles de: dinâmica (faixas novas
   09–11:30/11:30–13:30/13:30–15:30/20–22, pico, madrugada, chuva, teto),
   despacho/negociação (raio, validades, teto de contraproposta),
   fidelidade empresarial (faixas/percentuais, teto 8%), espera/cancelamento,
   repasses de segunda-feira (gerar/simular), Pix em homologação e fila push.
3. **Removidos os botões de ajustar ponto 10 m norte/sul/leste/oeste** e o
   aviso de GPS foi simplificado ("Sua localização foi encontrada (±X m).
   Ela vai junto do pedido para o profissional te encontrar no ponto certo.").
4. **Corrida Econômica negociável (opcional)**: na tela da corrida, escolha
   entre **Preço fechado** (continua igual) e **Econômica negociável** com
   campo de oferta (até o preço fechado). O profissional vê a oferta e a
   referência, pode aceitar, recusar sem punição ou contrapropor pelos
   valores rápidos vindos do servidor (ex.: oferta R$ 20, referência R$ 23 →
   R$ 21/R$ 22/R$ 24) ou digitando outro valor. O passageiro aceita/recusa a
   contraproposta no acompanhamento, vê o tempo restante e pode desistir de
   negociar voltando ao preço fechado. Expirada sem acordo: pedido expira sem
   cobrança, com estado claro na tela.
5. **Preferência do profissional**: na tela inicial profissional, "O que você
   quer receber?" — só entregas, só passageiros ou ambos
   (`definir_preferencia_servico`), valendo junto do veículo ativo
   cadastrado (moto/carro).
6. **Notificações em segundo plano/tela bloqueada**: serviço Android em
   primeiro plano (foreground service) enquanto o profissional está online:
   busca ofertas a cada 15 s no servidor de teste e avisa com som e vibração
   mesmo com app em segundo plano ou tela bloqueada; com permissão de
   localização, mantém a posição fresca (~20 s) para o despacho. Pede
   permissão de notificação (Android 13+) ao ficar online, mostra
   notificação fixa "você está online" com botão de parar, e desliga ao
   ficar offline/sair da conta. Tipo do serviço: `location` com permissão de
   localização, senão `dataSync`. Limite honesto: **push FCM ainda não está
   ativo** — depende do Firebase Spark gratuito do Carlos; nenhuma
   configuração falsa foi inventada. Sem permissão de notificação, o Android
   não mostra o aviso (o app avisa isso na tela). Uso de bateria um pouco
   maior enquanto online.
7. **Pix em homologação**: botão no acompanhamento gera cobrança
   **SIMULAÇÃO — NÃO PAGAR** (código simulado + ID), o administrador confirma
   ou recusa a simulação no painel (ou no próprio acompanhamento, se for
   admin). Nenhuma credencial, nenhum dinheiro real; "Adicionar via Pix" da
   carteira virou "Pix — simulação" e não credita nada.
8. **Regras comerciais novas na tela**: dinâmica por demanda com as faixas
   aprovadas (prévia do servidor, só preço final); indicação **R$ 3,00 +
   R$ 3,00** com situação e desconto disponível no perfil; carteira com
   **repasse toda segunda-feira** (próxima data) e **resgate antecipado**;
   espera exibida antes de confirmar (passageiro/entrega 2 min grátis,
   banco/cartório/presencial 5 min, depois R$ 0,50/min) com seletor de tipo
   de espera em entrega/empresa; **cancelamento** avisado antes de confirmar
   (grátis antes de o profissional sair; R$ 5,00 depois que ele já está a
   caminho), com botão de cancelar do cliente mostrando se já há taxa e
   cancelamento pelo profissional sem taxa ao cliente; fidelidade
   empresarial só no preço final (desconto já incluído, sem abrir cálculo).
9. **Fluxo do serviço**: aceitar → **Ir até a retirada** (`iniciar_deslocamento`,
   marco da taxa de cancelamento) → **CHEGUEI** (inicia a espera, mostra
   minutos grátis e até que horas) → **Retomar após espera**
   (`retomar_apos_espera`, excedente somado ao preço e ao valor do
   profissional) → **Concluir** (crédito idempotente na carteira).

Arquivos modificados: `vai-e-vem-teste-servidor-fonte/index.html` (telas +
integração v11), `vai-e-vem-teste-servidor-android/AndroidManifest.xml`
(v11, permissões e serviço), `.../src/com/vaievem/teste/servidor/MainActivity.java`
(ponte JS), novo `.../OfertasService.java` (serviço de ofertas/GPS),
`assets/index.html` regenerado pelo build. Backup prévio:
`backup-teste-servidor-v10-antes-v11/`.

## 4) Testes feitos

- Sintaxe JS dos 3 scripts inline: `node --check` OK nos três.
- Build Android completo (aapt2/javac/d8/zipalign/apksigner): OK,
  assinatura v2/v3 verificada.
- **Asset extraído do APK idêntico à fonte**: `assets/index.html` extraído
  confere byte a byte com a fonte (SHA-256
  `ec59ec6351eb1526ce836580e92582764679937d65709974e5539e8c43f77cb9`).
- Pacote/versão/permissões conferidos no APK (`aapt2 dump badging`):
  `com.vaievem.teste.servidor`, code 11, `teste-servidor-11`, permissões
  novas só as do serviço/notificação.
- Mesmo certificado de assinatura da v10 (hash acima) — atualiza por cima.
- Varredura de segredos/hosts: único host de servidor é o Supabase de teste
  (`ydsgfbxcoyswlaijspjb.supabase.co`, chave anon pública de teste, role
  `anon`); sem `service_role`, sem chave privada, sem Firebase/Google
  Services, sem credencial Pix. Demais hosts: fontes, Photon/OSRM (rota),
  wa.me e Maps, como na v10.
- Conferência de remoção: zero ocorrências de "10 m p/", `pin-nudge`,
  `despachar_oferta` (manual) e `criar_solicitacao_v10` no app.
- Não testado aqui (precisa do aparelho): instalação por cima da v10, som da
  notificação com tela bloqueada, permissões Android 13/14 e o fluxo
  completo em dois celulares — é o teste do Carlos.

## 5) Pendências / erros

- **FCM/push real**: preparado no servidor (fila), envio depende do Firebase
  Spark gratuito do Carlos. Até lá, vale a busca automática (app aberto 5 s;
  serviço Android 15 s). Se o Android matar o serviço por bateria ou a
  permissão de notificação for negada, o aviso pode atrasar/não aparecer —
  o app mostra esse estado na tela do profissional.
- **Pix real**: só homologação/simulação. Dinheiro real depende de contrato
  e credenciais do Carlos — nada foi contratado.
- GPS em segundo plano depende das permissões concedidas; sem localização,
  o profissional pode não ser elegível ao despacho (posição fresca é
  requisito do servidor) — o app mantém o envio com app aberto.
- Assumptions do servidor sinalizadas em `api-v11.md` (raio 5 km, validade
  da oferta 60 s, negociação 120 s, faixas de fidelidade empresarial
  10–19 = 5% / 20+ = 8%, taxa de cancelamento compensa o profissional)
  seguem configuráveis no painel e aguardam confirmação do Carlos.
- Faixa 05h–06h continua sem percentual definido (0% no teste), como aprovado.
- Validação em Android real (dois celulares) pendente — próximo passo.

## 6) APKs antigos preservados (hashes inalterados)

Conferidos antes (backup) e depois do build — idênticos:

- Passageiro v1.3.0: `0a1153f11e8aa6fe56176b761d09aa9831ea345d58dba8635ac249c958876e92`
- Profissional v1.3: `010b649a5007e0810a7223d5a6b3a4ca7a4747ee060bdf3e11b2ba2319a81a4c`
- Teste-servidor v10: `9dff4891d077ddc0190c99b0511ea1c1ac0d003e0961ca7c47a9c25b8397de62`

## 7) Produção inalterada

Nada de produção foi tocado: sem publicar, sem Play Store, sem serviço pago,
sem dinheiro real, sem migração definitiva e sem substituir os apps atuais.
Só o app de teste v11 e o servidor de teste gratuito. Link oficial de
download continua só quando o Carlos decidir publicar.
