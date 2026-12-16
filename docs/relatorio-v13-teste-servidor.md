# VAI E VEM — relatório v13 (teste-servidor)

Data: 2026-12-16 · Somente ambiente de TESTE gratuito (Supabase de teste).
Sem produção, sem dinheiro real, sem custo, sem publicar.
Lista autorizada por Carlos após avaliar a v12, tudo junto de uma vez.

## APK
- `vai-e-vem-teste-servidor-13.apk`, 820.169 bytes, versionCode 13,
  versionName `teste-servidor-13`, pacote `com.vaievem.teste.servidor`,
  mesma assinatura da v12 (atualiza por cima, sem perder sessão/dados).
- SHA-256 APK: `c265b895595835e94f31c4a9f0bd365d93ee936a911d956aaf76c5801777afd2`
- Asset `assets/index.html` extraído idêntico à fonte (SHA-256
  `f77f76ab5dd85236968e877a4efe6b4cf8bd567630c61c9cacfb5edfe95cb93d`).
- Link Muse expira 2026-12-18 15:57 America/Sao_Paulo; quem tiver o link
  baixa — enviar só para pessoas de confiança:
  https://muse.ai/files/1553352767852198/2157332265143883/yer53wkl1e9p8kq4luz4zsyw/vai-e-vem-teste-servidor-13.apk
- Backup da v12 antes: `backup-teste-servidor-v12-antes-v13/`.

## O que entrou (lista do Carlos)
1. **Carteira corrigida**: o erro `movs is not defined` era a tela de
   Ganhos/Carteira usando variáveis que só existiam na outra função.
   Agora busca movimentações reais (`minha_carteira_v12`) com fallback
   para o resumo; só pedidos/movimentações reais, nenhum exemplo.
2. **Veículos de exemplo removidos**: moto de exemplo desativada,
   documentos recusados e escondida da lista (registro mantido só porque
   pedidos de teste já o referenciam — histórico não é apagado). Moto
   real do Carlos aprovada e em uso; carro salvo com documentos
   pendentes, só recebe ofertas de carro após aprovação no admin.
   Placa de exemplo não entra mais em cadastro novo.
3. **Área de veículo própria**: item **Meus veículos** no perfil
   profissional abre a área de veículo (moto/carro salvos, documentos,
   troca simples). Nada de veículo solto na página de perfil.
4. **Notificação uma vez só**: ativou, fica valendo, sem banner
   repetindo. Toque próprio do VAI E VEM (dois tons suaves) no canal
   Android novo e no aviso com o app aberto.
5. **Cadastro do profissional** com RG, CPF e comprovante de endereço,
   além de CNH e documento do veículo — somente verificação, nunca
   aparece para o cliente. Dados guardados em tabela protegida
   (RLS forçado, sem acesso do app; admin vê CPF mascarado).
6. **Espera e cancelamento sem valor da taxa**: avisos dizem só que
   será cobrada uma taxa depois do tempo grátis / após a saída do
   profissional. Regra interna inalterada.
7. **Área do perfil reservada** para patrocinadores futuros: vazia,
   nada colocado sem autorização. Favoritos foram para Meus pedidos.
8. **Tela inicial “Pra onde você vai?”**, sem selo Passageiro (nem
   Profissional) no topo; empresa como atalho pequeno — pessoa nova vê
   **Sou empresa** discreto; depois de cadastrar, **Minha empresa** com
   contrato, créditos e limite.
9. **Meus pedidos simplificado**: cartões curtos com origem/destino
   resumidos, valor e situação; endereço completo só ao clicar.
10. **Perfis simplificados**: lista direta, profissional com
    **Meus veículos** e **Indique e ganhe**, alternância como item
    simples, sem cartões gigantes.
11. **Painel do administrador simplificado** nas cores do aplicativo:
    resumo de hoje, profissionais para aprovar (com documentos e
    veículos), empresas e contratos, tarifas editáveis para pedidos
    novos, e dinâmica/chuva/despacho/fidelidade/repasses/Pix de
    simulação organizados abaixo. Só a conta administradora, verificada
    no servidor — os demais nunca veem botão nem painel.

## Testes
- Migração `131_v13_lista_correcoes.sql` aplicada só no Supabase de
  teste, reaplicada sem erro (idempotente); `testes_131.sql` fictício
  com rollback aprovado (documentos RG/CPF/comprovante sem duplicar,
  CPF inválido e placa de exemplo recusados, não-admin barrado do
  painel, admin vê resumo/listas/tarifas).
- Conferência de telas abrindo de verdade (harness Node sobre o HTML
  final): sintaxe dos 4 scripts OK, **38 telas renderizam sem falha**,
  carteira abre no caminho principal e no fallback mostrando
  movimentações reais, home/perfis/pedidos/cadastro conferidos,
  resumo/profissionais/empresas/tarifas do admin renderizam.
- Build Android assinado v2/v3 verificado; asset idêntico à fonte;
  toque próprio dentro do APK (`res/raw/vai_e_vem_toque.wav`);
  único host Supabase é o de teste; sem service_role/segredo.
- APKs antigos preservados (md5 Passageiro v1.3.0
  `4f535bdff65275ef52e0aab3ad016279`, Profissional v1.3
  `3c6541e1efba7e954822e3fe076579ea`).

## Pendências
- Teste de Carlos e do cliente em aparelho real (dois celulares):
  carteira abrindo, veículos, toque da notificação, painel admin.
- Documentos do carro salvo pendentes até aprovação no painel admin;
  moto aprovada e em uso.
- Chuva manual continua ligada no teste — desligar quando parar de
  chover/testar.
- Push FCM remoto depende do Firebase gratuito de Carlos; Pix real
  depende de contrato/credenciais futuras (segue simulação).
- Produção não alterada; sem publicação, migração definitiva ou
  dinheiro real.
