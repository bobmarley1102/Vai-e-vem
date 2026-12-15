# Push FCM — preparação (NÃO ativo)

Status em 2026-12-15: **somente preparado/documentado. Push não está funcionando.**
Falta a conta/projeto Firebase de Carlos. Nenhuma credencial foi pedida ou
registrada pelo chat; nenhum serviço pago; plano Spark (gratuito), sem cartão.

## O que Carlos faz (parte privada, na conta dele)

1. Abrir `console.firebase.google.com` com a conta Google dele.
2. Criar projeto `vai-e-vem-teste`, plano **Spark** (gratuito). Se pedir
   cartão ou upgrade para Blaze, parar e avisar — não contratar.
3. Adicionar app Android com o pacote de teste atual
   `com.vaievem.teste.servidor` (o pacote definitivo será decisão posterior;
   trocar pacote depois exige novo registro no Firebase).
4. Baixar o `google-services.json` gerado. Esse arquivo é configuração do
   app (não é senha), mas mesmo assim entregar pelo caminho seguro indicado
   pelo Jhon, não colar conteúdo no chat.
5. Não gerar nem enviar chave de service account pelo chat. A credencial de
   envio é secreta e ficará só no servidor (Supabase Edge Function secret),
   registrada pelo cofre seguro quando a etapa for autorizada.

## Desenho de envio (servidor)

- Tabela futura `dispositivo_push` (já prevista nas 10 tabelas futuras):
  profissional/passageiro, token FCM, plataforma, atualizado_em, ativo.
  Token registrado por função de servidor autenticada, só do próprio usuário;
  RLS negar por padrão; token nunca exposto a outro usuário.
- Eventos que disparam push: oferta de despacho criada (profissional),
  aceite/CHEGUEI/conclusão/cancelamento (passageiro/empresa).
- Envio por Supabase Edge Function (gratuito nos limites do free) chamando a
  API HTTP v1 do FCM com a service account guardada como secret da função.
  Payload mínimo: tipo do evento + id da solicitação, sem endereço completo,
  sem documento, sem WhatsApp. O app busca os detalhes autenticado no
  Supabase ao abrir (a oferta continua conferida no servidor, com validade).
- Som próprio e alerta com tela bloqueada: canal de notificação Android
  dedicado no app nativo; exige código Android (Firebase Messaging SDK),
  permissão de notificação (Android 13+) e teste em aparelho real.
- Fallback honesto enquanto o push não existe: app aberto consulta ofertas e
  acompanhamento por polling (5 s no painel de teste Etapa 2). Sem promessa
  de alerta com app fechado até o FCM estar ativo e testado.

## Limites honestos

- FCM em si é gratuito; o que pode custar no futuro é função de servidor em
  escala ou plano pago — só com autorização expressa de Carlos.
- Push não substitui a validade da oferta no servidor: aceite continua
  atômico e recusar continua sem punição.

## Atualização 2026-12-15 (v4)
- Tabela `dispositivo_push` e função `registrar_dispositivo_push` já criadas
  no Supabase de teste (migração 121), RLS forçado, token nunca exposto.
- App v4 só registra token se houver Firebase configurado de verdade
  (`window.__FCM_TOKEN__`); sem configuração, nenhum token falso.
- Quando Carlos criar o projeto Firebase Spark e baixar o
  `google-services.json`, o arquivo entra na pasta do app Android de teste
  (`vai-e-vem-teste-servidor-android/`) pelo caminho seguro indicado pelo
  Jhon — nunca colar conteúdo nem chave de service account no chat.
  Depois: SDK Firebase Messaging no Android, permissão de notificação,
  Edge Function de envio com secret no servidor e teste em aparelho real.
