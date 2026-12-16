# VAI E VEM — relatório v12 (teste-servidor)

Data: 2026-12-16 · Somente ambiente de TESTE gratuito (Supabase de teste).
Sem produção, sem dinheiro real, sem custo, sem publicar.

## APK
- `vai-e-vem-teste-servidor-12.apk`, 738.176 bytes, versionCode 12,
  versionName `teste-servidor-12`, pacote `com.vaievem.teste.servidor`,
  mesma assinatura da v11 (atualiza por cima).
- SHA-256 APK: `065dfb77ad39322980d7245b5ba5830725c7daab5513cdf48b416a19f9d3272e`
- Asset `assets/index.html` extraído idêntico à fonte (SHA-256
  `063e850e367a4ba729b9105c7af088964863184b093f50e8e193b109b8507443`).
- Link Muse expira 2026-12-18 13:16 America/Sao_Paulo; quem tiver o link
  baixa — enviar só para pessoas de confiança:
  https://muse.ai/files/1553352767852198/1551190530178282/28ld0w2bh70i0g9sl2y0nmu4/vai-e-vem-teste-servidor-12.apk

## Causa do pedido preso
Oferta era criada, mas presença/GPS tinha 397 s (limite 180 s), oferta de
60 s já vencida, re-despacho limitado a 2 h, só veículo ativo recebia e
flags online/`em_servico` podiam divergir. Correção: despacho em níveis
(fresco ≤5 km → ampliado ≤15 km/30 min → online sem posição fresca),
validade 180 s, re-despacho 24 h e por heartbeat/polling, qualquer veículo
salvo compatível com documentos aprovados, self-order de teste permitido e
sinalizado. Defaults configuráveis pelo admin (assumptions de teste).

## Melhorias
1. Despacho automático entregando + lista de várias ofertas para escolher,
   aceite atômico, recusa sem punição.
2. Busca de endereço com sugestões enquanto digita, normalização de
   abreviações e variantes, prioridade Guarulhos, pino para confirmar,
   favoritos primeiro; nada inventado (só Photon/OSRM). Variante
   `ariovaldo teodoro b neves cumbica Guarulhos` encontra Avenida Tenente
   Aviador Ariovaldo Teodoro B. Neves, Jardim Presidente Dutra.
3. Serviço em andamento com dados reais do pedido aceito; exemplos removidos.
4. Carteira só com pedidos/movimentações reais, subsídio, resgate e repasse.
5. Perfil da empresa acessível, com crédito disponível/limite/comprometido.
6. Pedido clicável: detalhe, status, cancelar e acompanhamento.
7. Fidelidade desconto só do cliente; profissional recebe valor cheio;
   diferença registrada como subsídio da plataforma (ledger idempotente).
8. Veículos salvos com troca simples e selo de documentos.
9. Ofertas múltiplas no visual aprovado.
10. Relógio de espera rodando, regra visível, excedente estimado.
11. Alerta de proximidade (som/vibração/banner) e favoritar endereço/profissional.

## Testes
- Migração 129 aplicada só no Supabase de teste, idempotente (3×),
  testes fictícios com rollback aprovados (`testes_129.sql`).
- Sintaxe JS `node --check` OK; normalização de endereço testada;
  geocode Photon das variantes conferido.
- Build Android assinado v2/v3 verificado; asset idêntico à fonte;
  único host Supabase é o de teste; sem service_role/segredo.
- APKs antigos preservados (md5 Passageiro v1.3.0
  `4f535bdff65275ef52e0aab3ad016279`, Profissional v1.3
  `3c6541e1efba7e954822e3fe076579ea`). Backup v11 em
  `backup-teste-servidor-v11-antes-v12/`.

## Pendências
- Teste de Carlos/cliente em aparelho real (dois celulares, som, permissões).
- Push FCM remoto depende do Firebase gratuito de Carlos; Pix real depende
  de contrato/credenciais futuras (segue simulação).
- Defaults de despacho configuráveis aguardando confirmação de Carlos.
- Produção não alterada; sem publicação, migração definitiva ou dinheiro real.
