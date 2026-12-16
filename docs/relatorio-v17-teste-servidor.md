# VAI E VEM — relatório v17 (teste-servidor)

Data: 2026-12-16 · Somente ambiente de TESTE gratuito.
Sem produção, sem custo, sem publicar, sem dinheiro real.
Lista pós-v16 autorizada por Carlos ("Manda bala"), com backup da v16
antes (`backup-teste-servidor-v16-antes-v17/`). APKs antigos preservados
(Passageiro v1.3.0 e Profissional v1.3, md5 conferidos e intactos).
Nenhuma funcionalidade aprovada foi retirada; identidade VAI E VEM e
assinatura CJ discreta mantidas.

## Baixar
- Link (expira 2026-12-18 19:06 America/Sao_Paulo; quem tiver o link
  baixa — mandar só para quem confia):
  https://muse.ai/files/1553352767852198/2179994449389213/kszn9a433wh3tbbvf7zwnlhc/vai-e-vem-teste-servidor-17.apk
- `vai-e-vem-teste-servidor-17.apk`, 832.457 bytes, versionCode 17,
  versionName `teste-servidor-17`, pacote
  `com.vaievem.teste.servidor`, mesma assinatura (instala por cima da
  v16 sem perder sessão/dados).
- SHA-256 APK:
  `e6bad456522bec6035c716411ef7964700ad526d9786cc4a88c8d0f81f3563a0`
- Asset `assets/index.html` extraído idêntico à fonte
  (SHA-256 `d723cfeaee5ebd519bfef1bf0605b47e9f90017d38ec518b0135604f4639a245`).

## O que foi corrigido
1. **Finalizar fecha os dois lados**: ao avançar/concluir/cancelar, o
   app recarrega pedidos na hora; início, recentes, histórico,
   acompanhamento do cliente e detalhe do profissional recarregam
   sozinhos a cada 5 s enquanto a tela está aberta. Concluída aparece
   em Serviços recentes e no Histórico, o cliente sai de "Aguardando
   profissional" e o relógio para.
2. **Contrato novo aparece no painel**: a lista do administrador agora
   traz as solicitações de contrato (pendentes primeiro) e o resumo
   conta "contratos aguardando sua análise". Solicitar de novo com uma
   pendente da mesma empresa atualiza a mesma solicitação, sem duplicar.
   Hoje há 4 solicitações pendentes no teste esperando a decisão dele.
3. **Aceitar/recusar e liberar crédito**, igual à foto aprovada:
   empresa, CPF/CNPJ, endereço/sede, representante, situação
   "Aguardando sua análise", campo de limite de crédito, botão verde
   "Aceitar contrato e liberar crédito" e "Recusar solicitação".
   Aceitar cria o contrato ativo com o limite definido (Econômica,
   Normal e Urgente autorizadas) e registra evento + auditoria; empresa
   com contrato ativo tem "Liberar novo limite". Só o administrador
   (verificado no servidor) decide; não-admin é recusado. Fechamento e
   vencimento da fatura continuam a definir com a empresa — nada é
   cobrado automaticamente.
4. **Nome do cliente para o profissional**: na oferta, na ordem do
   serviço, em Serviços recentes e no Histórico (com empresa quando
   for empresarial). Nome/foto do cliente só vão para o profissional
   designado ou administrador; o cliente vê nome, placa e foto do
   profissional.
5. **Tempo de espera para ao sair para o destino**: o relógio só conta
   enquanto aguarda no local (depois do CHEGUEI); ao retomar para o
   destino final, concluir ou cancelar, congela no tempo medido
   ("Tempo de espera encerrado"). No servidor, o fechamento da espera
   nunca passa do momento da retomada — não estoura para 120 minutos
   nem cobra o trajeto.
6. **Foto de perfil**: pedida no cadastro de passageiro e de
   profissional e trocável no perfil dos dois ambientes. A foto é
   reduzida no aparelho (256 px JPEG) e guardada no servidor de teste,
   sem custo e sem link público; aparece para cliente/profissional se
   reconhecerem no serviço.

## Arquivos
- Fonte: `vai-e-vem-teste-servidor-fonte/index.html`
- Android: `vai-e-vem-teste-servidor-android/AndroidManifest.xml`
  (versionCode 17)
- Servidor de teste: migração
  `migracoes-supabase-teste/133_v17_lista_pos_v16.sql` aplicada;
  testes `migracoes-supabase-teste/testes_133.sql`
- Backup: `backup-teste-servidor-v16-antes-v17/`

## Testes
- Sintaxe dos 7 scripts do HTML conferida (`node --check`); sem
  `service_role` no app.
- Relógio testado isolado: em andamento congela em 10:00 medidos (não
  120 min), concluída congela no medido, CHEGUEI conta de verdade.
- Servidor (fictício, rollback total, nada restou): foto salva/lê e
  foto externa recusada; contrato solicitado aparece no painel sem
  duplicar; não-admin não lista nem decide; admin aceita com limite,
  libera novo limite, não recusa aprovado e recusa pendente; nome/foto
  do cliente só para o profissional designado; espera de 130 min desde
  o CHEGUEI com retomada há 120 min fecha em 10 min medidos
  (8 excedentes), sem cobrar o trajeto.
- APK assinado v2/v3 verificado, asset idêntico à fonte, versionCode 17.
- Não testado em aparelho real nesta entrega: falta o teste de Carlos
  (e da outra pessoa) — finalizar fechando os lados, aceitar um
  contrato no painel, foto de perfil e CHEGUEI/retomar com o relógio.

## Pendências / problemas restantes
- Teste em aparelho real (Carlos + outra pessoa). As 4 solicitações de
  contrato pendentes no teste só são decididas por Carlos no painel.
- Foto de perfil no teste fica reduzida no banco; no piloto/produção,
  migrar para armazenamento de arquivos privado na conta dele.
- Fechamento/vencimento da fatura empresarial: definir com a empresa.
- E-mail de verdade no piloto: SMTP próprio gratuito em conta de
  Carlos, só com autorização. Push FCM depende do Firebase gratuito
  dele; Pix segue simulação — NÃO PAGAR.
- Chuva manual continua LIGADA no teste — desligar quando parar de
  chover/testar.
- Produção não alterada.
