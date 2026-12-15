# VAI & VEM — PWA de teste (preparada, não publicada)

Versão PWA preparada em 2026-12-15 a partir do **HTML exato do protótipo unificado aprovado** por Carlos ("Essa vai ser a nossa ver"). Mesmas telas, fluxos, modos de operação e tarifas — os únicos acréscimos são de PWA:

- `index.html` — protótipo aprovado + tags de manifesto/tema/ícone e registro do service worker (diff conferido: só essas linhas).
- `manifest.webmanifest` — nome "VAI & VEM", slogan "Corridas e entregas do seu jeito", `display: standalone`, cores azul-petróleo/turquesa, ícones 192/512/maskable.
- `sw.js` — service worker: cacheia só o app shell (página, manifesto, ícones, offline); página com rede primeiro para atualização chegar rápido; **não cacheia dados** — nesta versão os dados são de demonstração e reiniciam ao reabrir, igual ao protótipo. Ao publicar versão nova, aumentar `CACHE_VERSION`.
- `offline.html` — aviso honesto sem conexão (rota/preço precisam de internet; nada inventado).
- `icons/` — ícones nas cores da marca (setas de ida e volta + VAI & VEM).

## Situação

- **Não está hospedada/publicada em lugar nenhum.** Arquivos locais apenas.
- Para funcionar como PWA instalável, precisa ser servida por **HTTPS** (service worker não roda em `file://`). Opções gratuitas futuras, em conta de Carlos e só com autorização dele: Firebase Hosting (Spark), GitHub Pages, Cloudflare Pages free — a mesma hospedagem pode servir a página de download do APK.
- Canal complementar: o **APK Android continua prioritário** (ver `../distribuicao-apk-sem-play-store.md`). PWA ajuda em iPhone e em quem prefere só abrir o link; alerta de solicitação com tela bloqueada é mais confiável no APK.

## Testes feitos (2026-12-15)

- Manifesto JSON válido; `sw.js` sintaxe válida (`node --check`).
- Diff contra o HTML do protótipo: somente tags PWA no `<head>` e registro do service worker antes de `</body>`.
- Servida localmente em teste: `index.html`, `manifest.webmanifest`, `sw.js`, `offline.html` e ícones responderam 200 com tipos corretos.
- Não testada instalada em celular real nem hospedada — depende de autorização de Carlos para hospedagem gratuita.
