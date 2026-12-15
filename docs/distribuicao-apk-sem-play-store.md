# VAI & VEM INTEGRADO v1.3.1 — Distribuição sem Google Play Store (fase inicial)

**Data:** 2026-12-15 · **Decisão:** Carlos (proprietário/administrador) · **Fase:** desenvolvimento/testes autorizados; substituição dos apps atuais ainda depende de testes completos + autorização específica posterior.

## Decisão registrada

O VAI & VEM Integrado v1.3.1 será desenvolvido e distribuído **inicialmente sem depender da Google Play Store**:

1. **APK instalável diretamente** em celulares Android — prioridade.
2. **Link seguro** para download e instalação.
3. **Atualizações futuras sem perder** cadastros, históricos ou dados.
4. **Publicação na Google Play possível no futuro** — arquitetura e identidade do app preparadas para isso.
5. **Arquitetura preparada para servidor e banco de dados reais.**
6. **PWA considerada** como canal complementar; **APK Android tem prioridade**.
7. **Não contratar hospedagem ou serviços pagos sem autorização de Carlos.**
8. Os **modos de operação são exatamente os do protótipo unificado aprovado** por Carlos em 2026-12-15 ("Essa vai ser a nossa ver"): mesmas telas, fluxos e modos — nenhuma reimplementação diferente, nenhuma tarifa/regra alterada por esta decisão.

---

## 1. Estado atual verificado (2026-12-15)

| Item | Pacote | versionCode | versionName | Assinatura | Observação |
|---|---|---|---|---|---|
| Protótipo unificado (modos aprovados) | `com.vaievem.integrado.prototipo` | 1 | `prototipo-1` | Chave **debug** (CN=Android Debug) | HTML idêntico byte a byte ao protótipo; md5 do APK `c0058bf4e607d601fa1aa90b22724c52`; SHA-256 `5096fa97f172102d0cb8303baa13b9d4a1c3968c3b431f680c4de0b7d29e6751`; instala ao lado dos demais |
| Teste v1.3.1 (reimplementação anterior) | `com.vaievem.integrado` | 131 | `1.3.1` | Mesma chave debug | Não é a forma aprovada; serve só como referência técnica. O pacote `com.vaievem.integrado` já foi usado neste teste |
| Passageiro atual | `com.vaievem.passageiro` | 13 | `1.3.0` | Mesma chave debug | Intacto; não substituir sem autorização específica |
| Profissional atual | `com.vaievem.profissional` | 4 | `1.3` | Mesma chave debug | Intacto; não substituir sem autorização específica |

- Fingerprint SHA-256 do certificado atual (todos os APKs acima): `03e10dec717c96e4ebc13a101ff395465c35e33a3b7283e17baf2a35f9b5946c`.
- A chave usada até aqui é uma **chave debug** guardada no ambiente de build (`~/workspace/apk-build/manual/debug.keystore`). Ela **não é** uma chave de lançamento sob custódia de Carlos e a senha dela é a padrão de debug. **Não distribuir amplamente com ela** (ver §5).
- minSdk 24 (Android 7+) e targetSdk 34 nos APKs atuais — compatível com a grande maioria dos celulares Android em uso.

## 2. Fluxo de distribuição direta do APK

1. Gerar o APK de lançamento assinado com a **chave definitiva** (§5), pacote final definido (§4), versionCode maior que o anterior (§6).
2. Publicar o arquivo num **link oficial único** (§3) junto com: nome da versão, data, tamanho e **SHA-256 do arquivo** para conferência.
3. Divulgar o link somente pelos canais oficiais de Carlos (WhatsApp de serviço, página/perfil oficial). Nunca por terceiros.
4. O usuário baixa, toca no arquivo e instala (§2.1). Atualizações: baixar o APK novo pelo mesmo link oficial e instalar **por cima**, sem desinstalar (§6).
5. Manter no link/histórico as versões anteriores identificadas, para retorno (rollback) se uma versão der problema — observando que Android **não instala versionCode menor por cima**; rollback real exige desinstalar (perde dados locais) ou publicar correção com versionCode maior. Por isso: testar antes, publicar correção rápida em vez de voltar versão.

### 2.1 Instruções de instalação (texto para o usuário)

> **Como instalar o VAI & VEM (Android)**
> 1. Toque no link oficial de download e baixe o arquivo `vai-e-vem-...apk`.
> 2. Toque no arquivo baixado para instalar.
> 3. Se o Android pedir permissão ("instalar apps desconhecidos" / "permitir desta fonte"), autorize **somente para o navegador ou gerenciador de arquivos** que você usou no download. Depois pode desativar de novo.
> 4. Se aparecer aviso do **Play Protect** ("app não reconhecido" / "verificar app"), é esperado para app fora da Play Store: toque em **"Mais detalhes" → "Instalar mesmo assim"** somente se o arquivo veio do link oficial do VAI & VEM. Se veio de outra pessoa/site, **não instale**.
> 5. Para atualizar: baixe a versão nova pelo mesmo link oficial e instale por cima. **Não desinstale** o app antes — desinstalar apaga cadastros e históricos guardados no celular.

Avisos honestos: fora da Play Store não há revisão do Google nem atualização automática; a confiança vem do link oficial + assinatura do app (§5) + SHA-256 publicado. Nunca pedir ao usuário para desativar o Play Protect por completo.

## 3. Link de download — opções, gratuitas primeiro

| Opção | Custo | Vantagens | Limites/riscos | Situação |
|---|---|---|---|---|
| **Link de arquivo do Muse** (atual) | Grátis | Já funciona; rápido para teste | **Expira** (o link atual do APK do protótipo expira em **2026-12-17**); **qualquer pessoa com o link acessa**; não é endereço oficial permanente nem editável | Em uso só para teste com Carlos |
| **Página/artefato compartilhado do Muse** | Grátis | Página apresentável com instruções + botão de download | Link público só muda quando Carlos pedir para compartilhar de novo; depende da plataforma Muse; domínio não é do VAI & VEM | Possível para teste/piloto, com pedido expresso de Carlos |
| Hospedagem estática gratuita em conta de Carlos (ex.: Firebase Hosting Spark, GitHub Pages, Cloudflare Pages free) | Grátis dentro das cotas | Endereço estável, HTTPS, serve APK **e** PWA no mesmo lugar, contas em nome de Carlos | Exige criar conta/configurar (autorização de Carlos); cotas e regras do plano gratuito; domínio próprio é pago à parte | **Recomendada para o piloto**, quando Carlos autorizar criar a conta — nada contratado nesta etapa |
| Domínio próprio + hospedagem | Pago (domínio anual; hospedagem pode ser grátis) | Endereço oficial da marca, confiança, e-mail próprio | Custo e renovação; **só com autorização expressa** | Futuro, decisão de Carlos |

Regras do link: um único endereço oficial divulgado; HTTPS sempre; página de download mostra versão, data, tamanho, SHA-256 e instruções de instalação/atualização; arquivo antigo substituído no mesmo endereço a cada versão (o usuário sempre baixa a atual); nenhum link encurtado de terceiro.

## 4. Nome de pacote definitivo — decisão necessária antes de distribuir

O Android identifica o app pelo **nome de pacote + chave de assinatura**. Trocar qualquer um dos dois depois significa **outro app**: não atualiza por cima, não herda cadastros/históricos locais, exige desinstalar e reinstalar.

- Protótipo: `com.vaievem.integrado.prototipo` — deve continuar sendo só protótipo/teste.
- Teste anterior já usou `com.vaievem.integrado` (versionCode 131), instalado apenas para avaliação.
- **Recomendação:** o APK definitivo v1.3.1 (mesmos modos do protótipo aprovado) usa **`com.vaievem.integrado`** como pacote final, com a chave definitiva (§5) e versionCode acima de 131 (§6). Quem instalou o teste anterior com a chave debug precisará desinstalar uma vez para entrar na linha definitiva — aceitável enquanto é só teste interno; **inaceitável depois de distribuir para clientes/profissionais**. Por isso pacote + chave se decidem **antes** da primeira distribuição ampla.
- Passageiro (`com.vaievem.passageiro`) e Profissional (`com.vaievem.profissional`) seguem intactos até a substituição autorizada; a migração de cadastros/históricos deles para o integrado segue o plano técnico (confirmação segura, sem perda), não é automática pela instalação.

**Decisão de Carlos:** confirmar `com.vaievem.integrado` como pacote definitivo (ou indicar outro nome agora, antes de distribuir).

## 5. Chave de assinatura — custódia de Carlos (crítico)

- Hoje todos os APKs usam chave **debug** compartilhada do ambiente de build. Serve para teste; **não serve para distribuição**: qualquer pessoa com essa chave poderia assinar um APK falso que o Android aceitaria como atualização do VAI & VEM.
- Antes da primeira distribuição para clientes/profissionais: gerar **chave de lançamento própria** (keystore) do VAI & VEM, com senhas fortes definidas/guardadas por Carlos.
- **Custódia:** arquivo da chave + senhas sob controle de Carlos (cópia de segurança em dois lugares seguros dele, ex.: nuvem pessoal + pendrive). Perder a chave = nunca mais atualizar o app instalado (só lançando outro pacote, perdendo continuidade). Vazou a chave = terceiros podem assinar atualizações falsas.
- A mesma chave assina **todas** as versões futuras distribuídas por APK direto. Publicar o fingerprint SHA-256 do certificado na página oficial para conferência.
- Nenhuma senha de chave é registrada neste documento, em código ou em conversa.

**Decisão/ação de Carlos:** aprovar a geração da chave definitiva e dizer onde guardará as cópias. A geração em si é feita no momento do primeiro APK de lançamento, com ele presente no processo de custódia.

## 6. Atualizações sem perder cadastros, históricos ou dados

Regras obrigatórias em toda versão:

1. **Mesmo pacote** (`com.vaievem.integrado`) e **mesma chave** para sempre.
2. **versionCode sempre maior** que o da versão anterior instalada (Android recusa instalar menor ou igual por cima em atualização normal). Esquema proposto: `versionName` legível (1.3.1, 1.3.2, 1.4.0…) e `versionCode` sequencial crescente a partir de **132** (acima do teste 131), +1 a cada build distribuído, sem reutilizar número. Registrar cada build (versão, data, SHA-256, mudanças) neste histórico de distribuição.
3. **Instalar por cima, nunca desinstalar** para atualizar — dados locais (cadastro, históricos, preferências) são preservados pelo Android quando pacote + chave conferem.
4. **Compatibilidade de dados locais:** cada versão nova lê os dados gravados pela anterior (migração interna versionada, testada com dados da versão anterior antes de publicar); nunca apagar/reiniciar base local numa atualização.
5. **Backup/exportação** no app antes de atualizações importantes e, na fase de servidor, dados principais no servidor (conta) — trocar de celular ou reinstalar recupera pelo login, não depende só do aparelho.
6. Histórico financeiro antigo continua **separado** do saldo real disponível (observação vinculante), inclusive em atualizações/migração.
7. Aviso de nova versão dentro do app (na fase de servidor) apontando para o link oficial; sem atualização forçada silenciosa fora da Play Store.
8. Testar a atualização real (instalar versão anterior → usar → instalar nova por cima → conferir cadastros/históricos) em Android real antes de divulgar cada versão.

## 7. Caminho futuro para a Google Play Store

- Publicação futura continua possível: gerar **AAB** assinado a partir da mesma base, conta Play Console em nome de Carlos (taxa única US$ 25 — **adiada**, só com autorização), ficha, política de privacidade, declarações de segurança de dados, testes exigidos.
- **Atenção à assinatura:** na Play Store, o recomendado é o **Play App Signing** (Google guarda a chave final de assinatura; Carlos usa uma chave de upload). Se o app já estiver distribuído por APK direto com a chave própria de Carlos, a entrada na Play com o **mesmo pacote** exige decidir: usar a mesma chave como chave de assinatura do app (importação possível em cenários específicos) ou aceitar que a versão da Play terá assinatura diferente da do APK direto — nesse caso, quem tem o APK direto **não atualiza** pela Play por cima (precisa desinstalar/reinstalar, dados locais em risco; com conta no servidor, recupera pelo login).
- **Decisão antes de distribuir amplamente:** se a intenção é Play Store em prazo curto, pode valer começar já pensando no Play App Signing; se o APK direto é o canal principal por um bom tempo, a chave própria de Carlos é o caminho e a transição é planejada depois, com comunicação aos usuários. Registrar a escolha quando Carlos decidir o prazo da Play.
- Regras da Play (permissões, localização em segundo plano, notificações) devem ser respeitadas desde já no desenho, para não retrabalhar: pedir só permissões necessárias, explicar uso, nada de automação não oficial de WhatsApp.

## 8. PWA — canal complementar (preparada, não publicada)

Preparada nesta etapa em `vai-e-vem-pwa/` a partir do **HTML exato do protótipo aprovado** (só acréscimos de PWA: manifesto, ícones, service worker, página offline — telas/fluxos/modos/tarifas intactos). **Não está hospedada em lugar nenhum**; servir depois em hospedagem estática gratuita em conta de Carlos, com autorização dele.

| Aspecto | APK direto (prioritário) | PWA |
|---|---|---|
| Instalação | Baixar arquivo + autorizar fonte + Play Protect | Abrir link HTTPS → "Adicionar à tela inicial"/Instalar; sem aviso de fonte desconhecida |
| Atualização | Manual, baixar APK novo por cima | Automática ao abrir (service worker troca o cache); sem perder dados da origem |
| Android | Completo: ícone, notificações, segundo plano conforme permissões | Bom; push web possível com servidor (FCM/Web Push) e permissão; limites de segundo plano maiores |
| iPhone/iOS | Não roda | Roda no Safari, instala na tela inicial; push limitado a iOS recentes e com restrições |
| Alerta sonoro de solicitação / tela bloqueada | Mais confiável (app nativo/WebView + notificações) | Limitado; profissional não deve depender só da PWA para receber solicitação urgente |
| Confiança/presença | Arquivo assinado, SHA-256, link oficial | Endereço HTTPS oficial; sem loja |
| Dados | Locais do app + servidor na fase real | Locais da origem do site + servidor na fase real; limpar dados do navegador apaga o local |

Uso recomendado: **APK para profissionais e clientes Android** (canal principal); **PWA como alternativa rápida** (link sem instalar arquivo, iPhone, quem não quer APK). Mesma base visual/fluxos e, na fase de servidor, mesma conta/dados.

## 9. Arquitetura pronta para servidor e banco reais

- O app (APK e PWA) nasce como cliente de uma API/servidor: contas/perfis separados, aprovação profissional real, solicitações em tempo real, carteiras/financeiro auditáveis, Contrato Empresarial transacional — conforme Documento Principal e plano técnico.
- **Gratuito primeiro:** Firebase Spark ou Supabase free para começar (limites e ressalvas no plano técnico); pago só item a item com autorização expressa. Contas de servidor, domínio, PIX e WhatsApp **em nome de Carlos**, com acesso total dele a código-fonte, banco, servidor e painel administrativo.
- Distribuição por APK direto não impede servidor real: o APK só precisa apontar para o endereço oficial da API (HTTPS). Trocar de provedor depois é troca de endereço/configuração, sem trocar pacote/chave.
- Nada de dado real simulado: enquanto não há servidor, demonstração é marcada como demonstração (protótipo/PWA de teste reiniciam dados de exemplo ao reabrir).

## 10. Riscos e proteções

| Risco | Proteção |
|---|---|
| Link repassado / cópias não oficiais | Um link oficial divulgado só por Carlos; SHA-256 e fingerprint publicados; app mostra versão; assinatura impede atualização falsa sobre o app legítimo |
| APK falso com mesmo nome visual | Chave definitiva sob custódia de Carlos; orientar baixar só do link oficial; nunca instalar arquivo recebido de terceiros |
| Perda da chave de assinatura | Cópias de segurança sob custódia de Carlos antes de distribuir; sem chave não há atualização — tratar como documento da empresa |
| Usuário desinstala e perde dados locais | Instrução clara de atualizar por cima; backup/exportação; na fase de servidor, conta recupera dados pelo login |
| Versão nova com defeito | Teste em Android real + atualização por cima testada antes de divulgar; correção com versionCode maior; histórico de versões com SHA-256 |
| Link gratuito expira / cota estoura | Migrar para hospedagem estática gratuita em conta de Carlos antes do piloto amplo; domínio próprio só com autorização |
| Play Protect assusta o usuário | Instruções honestas na página e no atendimento; nunca pedir desativar proteção por completo |
| Confundir protótipo/teste com app oficial | Pacotes e nomes separados ("Protótipo"), selo de teste nas versões de teste, divulgação só do pacote definitivo |

## 11. Decisões de Carlos pendentes nesta frente

1. Confirmar pacote definitivo `com.vaievem.integrado`.
2. Aprovar geração da chave de lançamento e definir custódia/cópias.
3. Escolher o link oficial do piloto (página Muse compartilhada × hospedagem estática gratuita em conta dele) e se haverá domínio próprio depois (pago, autorização específica).
4. Prazo/intenção de Play Store, para decidir a estratégia de assinatura (§7) antes de distribuir amplamente.
5. Autorizar (ou não) servir a PWA em hospedagem gratuita e em qual conta.
6. Ajustes que ele anunciou no protótipo aprovado — aplicar mantendo os modos de operação, antes do primeiro APK definitivo.

## 12. Histórico de builds distribuíveis

| Data | Versão | Pacote | versionCode | SHA-256 do APK | Canal | Situação |
|---|---|---|---|---|---|---|
| 2026-12-15 | Protótipo unificado | `com.vaievem.integrado.prototipo` | 1 | `5096fa97f172102d0cb8303baa13b9d4a1c3968c3b431f680c4de0b7d29e6751` | Link de arquivo Muse (expira 2026-12-17) | Só teste de Carlos; chave debug; não é distribuição oficial |

*Nenhum serviço pago contratado, nenhuma publicação na Play Store, nenhum app atual substituído por esta decisão.*
