# VAI E VEM — relatório v16 (teste-servidor)

Data: 2026-12-16 · Somente ambiente de TESTE gratuito.
Sem produção, sem custo, sem publicar, sem dinheiro real.
Plano consolidado autorizado por Carlos, com backup da v15 antes
(`backup-teste-servidor-v15-antes-v16/`). APKs antigos preservados.

## Baixar
- Link (expira 2026-12-18 18:00 America/Sao_Paulo; quem tiver o
  link baixa — mandar só para quem confia):
  https://muse.ai/files/1553352767852198/1162048653211705/4o5snzm7a5m0uxe2i1f5jdww/vai-e-vem-teste-servidor-16.apk
- `vai-e-vem-teste-servidor-16.apk`, 828.361 bytes, versionCode 16,
  versionName `teste-servidor-16`, pacote
  `com.vaievem.teste.servidor`, mesma assinatura (instala por cima
  da v15 sem perder sessão/dados).
- SHA-256 APK:
  `d8bc5c251efebf64ff69d5a9c34041e4ce37934ac8eb53c333648dfaf1973bac`
- Asset `assets/index.html` extraído idêntico à fonte
  (SHA-256 `562e6426cfefd471260eb16941673897050b282d47bf28a8472834fac7d23a28`).

## O que foi corrigido
1. **Telas separadas**: acompanhamento do cliente não entra mais no
   ambiente profissional nem ocupa a tela inicial (o temporizador
   injetava o cartão do cliente em qualquer tela). Detalhe do pedido
   no profissional mostra o serviço do motoboy e termina em
   **Problema no serviço / cancelar com justificativa**, com
   justificativa obrigatória registrada no servidor.
2. **Cadastro sem travar no e-mail**: no Supabase de teste,
   `mailer_autoconfirm` ligado (confirmado por leitura após a
   alteração). Pessoa nova cria conta e já entra, sem esperar
   e-mail — o servidor de teste só envia 2 e-mails/hora. Mensagem
   do app ajustada. **Para o piloto/produção**, confirmação de
   e-mail de verdade depende de SMTP próprio gratuito em conta de
   Carlos, só com autorização; não contratar sem ele pedir.
3. **Relógio de espera real**: a causa era o nome do campo — o
   servidor manda `espera_inicio_em` e a tela lia `espera_inicio`.
   Agora conta segundo a segundo desde o CHEGUEI, mostra tempo
   grátis restante/excedente e a regra sem valor da taxa. Antes do
   CHEGUEI mostra 00:00 com a regra.
4. **Cancelado/concluído**: sem botão de navegar (trava no destino
   de navegação e remoção na tela) e botão **Continuar** bem claro.
5. **Profissional nunca vê “Aguardando profissional”**: essa tela é
   só do cliente (item 1).
6. **Cliente vê o andamento**: tela de confirmação já abre com o
   acompanhamento e linha de progresso (Pedido feito → Procurando
   → Aceito → A caminho → Chegou → Em andamento → Concluído),
   status, preço final, profissional nome+placa, proximidade,
   espera com relógio e cancelar.
7. **Perfil simplificado**: lista mais curta/compacta, **Minha
   empresa** logo abaixo do nome (não mais perdida no final),
   Indique e ganhe compacto com código e compartilhar.
8. **Cartão “Você também é profissional” menor**: virou atalho
   discreto “Alternar para profissional” na tela inicial.
9. **Início sem espaço grande de pedido aguardando**: cartão de
   acompanhamento removido do início; pedidos recentes resumidos,
   detalhe só ao clicar.
10. **Assinatura CJ de volta**, discreta no canto da marca/tela
    inicial (Grupo Empresarial CJ).
11. **Pendências anteriores mantidas**: carteira só com dados
    reais, veículos salvos/documentos e troca simples, notificações
    uma vez só com toque próprio, cadastro profissional com
    RG/CPF/comprovante, espera/cancelamento sem valor da taxa,
    área de patrocinadores vazia, “Pra onde você vai?” sem selo
    Passageiro, Meus pedidos simplificado, painel admin
    simplificado só para Carlos. Nenhuma funcionalidade aprovada
    foi retirada.

## Testes
- Sintaxe dos 6 scripts do HTML conferida (`node --check`).
- Conferências automáticas dos itens 1–11 no código (CJ, relógio,
  trava de navegação terminal, Continuar, separação de telas,
  progresso, justificativa, carteira, veículos, notificações,
  sem `service_role` no app).
- **Cadastro novo real no servidor de teste**: conta fictícia
  criada e entrou direto com sessão (sem e-mail), perfil de
  passageiro criado; conta fictícia removida ao final
  (restantes: 0). Houve uma queda de conexão pontual numa leitura
  seguinte da API, sem afetar o cadastro.
- APK assinado v2/v3 verificado, asset idêntico à fonte,
  versionCode 16.
- Não testado em aparelho real nesta entrega: falta o teste de
  Carlos e da outra pessoa nos dois celulares (cadastro novo,
  pedido cliente→motoboy, CHEGUEI com relógio, cancelamentos).

## Pendências / problemas restantes
- Teste em aparelho real (Carlos + outra pessoa).
- E-mail de verdade (confirmação/recuperação) no piloto: SMTP
  próprio gratuito em conta de Carlos, só com autorização.
  Recuperação por código do administrador continua valendo.
- Push FCM remoto depende do Firebase gratuito de Carlos;
  Pix segue simulação — NÃO PAGAR.
- Chuva manual continua ligada no teste — desligar quando parar
  de chover/testar.
- Produção não alterada.
