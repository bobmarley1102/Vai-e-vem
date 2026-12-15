# VAI & VEM — Etapa 1 da Infraestrutura: Contas e Ambiente de Teste (Procedimento para Carlos)

**Data:** 2026-12-15
**Status:** autorizado por Carlos (proprietário). **Aguardando execução privada por Carlos.**
**Arquitetura aprovada:** Supabase (banco/plataforma principal) + Firebase Cloud Messaging (só notificações push), planos gratuitos primeiro.

> Este documento é só o procedimento. **Nenhuma conta foi criada pelo Jhon/agente**, nenhuma configuração foi feita, nenhum dado real foi inserido. A parte privada — e-mail, senha, código de confirmação — é feita **pelo próprio Carlos**, no celular ou computador dele.

---

## Regras desta etapa (condições de Carlos)

1. Todas as contas em **nome de Carlos** e sob controle dele.
2. **Somente planos gratuitos.** Não cadastrar cartão. Não contratar serviços.
3. Criar **somente o ambiente de teste**. Não criar nem ativar produção.
4. **Sem dados reais** de passageiros ou profissionais.
5. Sem migração dos APKs atuais, sem alterar os aplicativos antigos.
6. Sem publicar nem distribuir nova versão.
7. Acesso do desenvolvedor **mínimo e revogável** — nesta etapa, **não convidar ninguém ainda**, salvo decisão expressa de Carlos.
8. Credenciais administrativas e meios de recuperação ficam **com Carlos**.
9. A etapa seguinte (criação e integração do banco de dados) **aguarda autorização separada** de Carlos.

### ⛔ Pontos de parada — pare e me avise antes de continuar se:
- Qualquer tela pedir **cartão, pagamento, upgrade/Pro/Blaze** ou cobrança.
- As opções de **região ou nome** forem diferentes do previsto aqui.
- Pedir para ativar produção, inserir dados reais ou contratar algo.
- Você não tiver certeza do que um botão faz. Print da tela (sem senha/código) e me manda.

---

## Antes de começar (5 minutos)

- [ ] Use um **e-mail seu, que você controla** e vai continuar controlando (é a chave de recuperação de tudo). Evite e-mail de outra pessoa ou e-mail que você pode perder.
- [ ] Tenha onde guardar senhas com segurança: um **gerenciador de senhas** (ex.: o do próprio celular/Google) ou, no mínimo, um caderno guardado em casa. **Nunca** mande senha no chat.
- [ ] Prepare senhas **fortes e diferentes** para cada serviço (não repita a senha do e-mail/WhatsApp).
- [ ] Deixe o celular por perto: vão chegar códigos de confirmação no seu e-mail.

### O que NUNCA compartilhar (nem comigo)
- Senhas (das contas e do banco de dados).
- Códigos de confirmação (e-mail/SMS/autenticador).
- Chave `service_role` do Supabase e qualquer chave secreta.
- Chave de assinatura do aplicativo (quando existir).
- Códigos de recuperação do 2FA.

### O que você PODE me reportar com segurança
- Nomes dos projetos criados.
- URL/ref do projeto Supabase (ex.: `https://xxxx.supabase.co` — o código `xxxx` é o "ref", não é segredo).
- Região escolhida e plano exibido (Free/Spark).
- Prints de telas **sem** senha, código ou chave secreta visível.
- Mensagens de erro ou telas de cobrança que aparecerem.

---

## Parte 1 — Supabase (banco e plataforma principal) — só teste

### 1.1 Criar a conta
1. Abra **supabase.com** no navegador do celular ou computador.
2. Toque em **Start your project** / **Sign up**.
3. Cadastre com **seu e-mail** e uma **senha forte nova** (guarde no gerenciador). Se preferir entrar com conta Google/GitHub, só use se essa conta também for sua e estiver protegida — o e-mail direto é o caminho mais simples de controlar.
4. Confirme o e-mail pelo link/código que chegar **para você**. Não me mande o código.
5. Se pedir cartão ou upgrade em qualquer tela: **pare** (ponto de parada). Conta gratuita não precisa de cartão.

### 1.2 Ativar verificação em duas etapas (2FA)
1. Entre nas configurações da conta (ícone do perfil → **Account** / **Security**).
2. Ative **Two-factor authentication (2FA)** com aplicativo autenticador, se disponível.
3. Guarde os **códigos de recuperação** no gerenciador/caderno. Não compartilhe.

### 1.3 Criar a organização
1. Ao entrar, crie uma **Organization** (organização) — é a "pasta" dona dos projetos.
2. Nome sugerido: **VAI E VEM** (ou seu nome/empresa, se preferir — me reporte o nome escolhido).
3. Plano: **Free**. Se aparecer oferta de Pro: **não aceite**, siga no Free.

### 1.4 Criar SOMENTE o projeto de teste
1. Na organização, toque em **New project**.
2. Nome sugerido: **`vai-e-vem-teste`** (deixa claro que é teste, não produção).
3. **Database password (senha do banco):** gere uma senha forte (o próprio Supabase pode gerar) e **guarde no seu gerenciador**. Essa senha **nunca** vai no chat. Sem ela, o acesso direto ao banco fica difícil — guardar é obrigatório.
4. **Região:** escolha **São Paulo (South America)** se estiver disponível no plano gratuito — é a mais perto de Guarulhos. ⚠️ **A região não muda depois** sem criar outro projeto e migrar; se São Paulo não aparecer ou só aparecer em plano pago, **pare e me reporte as opções** antes de escolher.
5. Plano: **Free**. Não cadastre cartão. Se pedir pagamento: **pare**.
6. Confirme a criação e aguarde o projeto ficar pronto (pode levar alguns minutos).
7. **Não crie um segundo projeto de produção agora.** Produção só em etapa futura, com autorização sua.

### 1.5 Conferir e anotar (para me reportar)
- [ ] Nome da organização e do projeto (`vai-e-vem-teste`).
- [ ] Região escolhida.
- [ ] Plano exibido: **Free**.
- [ ] Nenhum cartão cadastrado.
- [ ] URL do projeto (Settings → API ou na página do projeto): `https://<ref>.supabase.co`.
- [ ] **Não copie nem me mande** a chave `service_role`. A chave `anon`/public também não precisa vir agora — a integração é etapa seguinte, com autorização sua.
- [ ] Não crie tabelas, não insira dados, não convide ninguém nesta etapa.

> ⚠️ **Aviso do plano gratuito:** projeto Supabase Free **pausa após cerca de 1 semana de pouca atividade** (dá para reativar pelo painel, sem custo, mas pode levar minutos) e **não tem backup automático**. Para teste está ótimo; a estratégia de backup própria já está planejada para quando houver dado real. Limites e condições reverificar na hora de qualquer contratação futura — nada é contratado agora.

---

## Parte 2 — Firebase (somente FCM/push) — só teste

> O Firebase aqui é **exclusivamente para notificações push** (Firebase Cloud Messaging). Banco, login e arquivos **não** vão para o Firebase — isso é do Supabase.

### 2.1 Criar/acessar a conta
1. Abra **console.firebase.google.com** com **sua conta Google** (a que você controla).
2. Ative/confirme o **2FA da conta Google**, se ainda não tiver, e guarde os códigos de recuperação com você.

### 2.2 Criar o projeto de teste
1. Toque em **Criar um projeto** / **Add project**.
2. Nome sugerido: **`vai-e-vem-teste`**.
3. Google Analytics: pode **desativar** (não precisamos nesta etapa; menos dados, menos complicação). Se a tela obrigar alguma escolha que você não entender, pare e me mande print.
4. Plano: **Spark (gratuito)**. **Não** ative o Blaze, **não** cadastre cartão. Se pedir pagamento: **pare**.

### 2.3 O que NÃO fazer nesta etapa no Firebase
- ❌ Não ativar serviços pagos nem Blaze.
- ❌ Não criar banco Firestore/Realtime Database (não é a arquitetura aprovada).
- ❌ **Não registrar o aplicativo Android ainda** — recomendado adiar para a etapa de integração, quando o **pacote definitivo** (`com.vaievem.integrado`, ainda pendente de sua confirmação) e a chave de assinatura estiverem decididos. Registrar agora com pacote de teste geraria retrabalho e risco de confusão. Se você quiser registrar um app claramente de teste mesmo assim, me avise antes para registrarmos a decisão.
- ❌ Não convidar ninguém nesta etapa.

### 2.4 Conferir e anotar (para me reportar)
- [ ] Nome do projeto Firebase criado (`vai-e-vem-teste`).
- [ ] Plano exibido: **Spark**.
- [ ] Nenhum cartão cadastrado, Blaze não ativado.
- [ ] Nenhum serviço pago ativado.

---

## Parte 3 — Repositório de código (opcional nesta etapa)

Guardar o código-fonte numa conta sua protege o projeto contra depender de uma ferramenta só.

- **Opcional agora.** Se quiser já deixar pronto: crie conta gratuita (ex.: GitHub) **em seu nome/e-mail**, com senha forte + 2FA, e um repositório **privado** chamado `vai-e-vem`. Não envie código nem convide ninguém ainda — a organização do repositório entra em etapa seguinte, com autorização sua.
- Se preferir deixar para depois, tudo bem: registre a decisão e seguimos. O código atual continua guardado nos arquivos do projeto e acessível a você.

---

## Parte 4 — Recuperação e guarda das credenciais (checklist)

- [ ] E-mail dono das contas é seu e você acessa ele hoje.
- [ ] Senhas diferentes e fortes: e-mail, Supabase, senha do banco Supabase, Google/Firebase (e repositório, se criou).
- [ ] 2FA ativo onde disponível (Google, Supabase, repositório).
- [ ] Códigos de recuperação guardados no gerenciador/caderno em casa.
- [ ] Senha do banco Supabase guardada (sem ela, acesso direto ao banco fica difícil).
- [ ] Nada disso foi mandado no chat, por foto ou para terceiros.
- [ ] Você sabe como recuperar cada conta se trocar de celular (e-mail + 2FA + códigos de recuperação).

---

## Parte 5 — Acesso do desenvolvedor (não nesta etapa)

- Nesta etapa, **ninguém é convidado** para as contas, salvo decisão expressa sua.
- Quando for necessário (etapa de integração, com sua autorização): convite com **papel mínimo** para a tarefa, **revogável** a qualquer momento por você, sem acesso a faturamento/cartão, e com registro de quem foi convidado, quando e com qual papel.
- Você continua **Owner/dono** de tudo; desenvolvedor nunca é dono das contas.

---

## Parte 6 — Verificação final da Etapa 1 (antes de me reportar)

- [ ] Supabase: conta sua, organização criada, **só** projeto `vai-e-vem-teste`, plano **Free**, sem cartão.
- [ ] Firebase: projeto `vai-e-vem-teste`, plano **Spark**, sem cartão, sem Blaze, sem serviço pago.
- [ ] **Nenhum** projeto de produção criado ou ativado.
- [ ] **Nenhum** dado real de passageiro/profissional inserido.
- [ ] Ninguém convidado; credenciais e recuperação só com você.
- [ ] **Custo total: R$ 0.** Se qualquer tela mostrou cobrança, pare e me avise antes de confirmar qualquer coisa.

### Me reporte (pode mandar no chat)
1. Nome da organização e do projeto Supabase + região + plano exibido.
2. URL/ref do projeto Supabase.
3. Nome do projeto Firebase + plano exibido (Spark).
4. Se criou repositório (opcional): nome e se é privado.
5. Qualquer tela estranha, pedido de cartão ou opção diferente do previsto (print sem segredo).

---

## O que o Jhon faz depois do seu reporte

1. Registra os identificadores **não secretos** (nomes, ref/URL, região, planos) na documentação do projeto.
2. Confere o checklist com você (free, sem cartão, só teste, sem dados reais, sem convites).
3. Prepara o pedido de autorização da **etapa seguinte** (criação do esquema do banco e integração de teste) — **sem executar** até você autorizar expressamente.
4. Nenhuma tabela, integração, migração ou publicação acontece sem essa autorização.

---

## Riscos e observações

- **Propriedade:** conta criada no e-mail de outra pessoa = projeto na mão de outra pessoa. Por isso tudo no seu e-mail, com seu 2FA.
- **Região do Supabase não muda depois** sem migrar de projeto — escolher São Paulo se disponível no free; senão, decidir com as opções na tela antes de confirmar.
- **Pausa do free:** projeto de teste pode pausar em semana fraca; reativa pelo painel, sem custo. Não é perda de dados, mas é um comportamento a conhecer antes da produção.
- **Senha do banco perdida** = dor de cabeça para acesso direto e backups; guardar no gerenciador é parte obrigatória desta etapa.
- **Pacote e chave definitiva do app** seguem pendentes de sua decisão (recomendado `com.vaievem.integrado`; chave de lançamento sob sua custódia). Por isso o registro do app Android no Firebase fica para a integração.
- **Custos:** nesta etapa, **R$ 0**. Qualquer custo futuro (Pro, Blaze, domínio, verificação por WhatsApp, Play Store) é item a item, com cotação e autorização expressa sua.
- **Dados reais:** nenhum nesta etapa. Ambiente de teste trabalha só com dados de exemplo quando a integração for autorizada.

---

## Trava da próxima etapa

Concluída a Etapa 1 e conferido o checklist, **aguardar autorização expressa de Carlos** para a etapa seguinte: criação do esquema do banco de dados e integração de teste (Supabase + FCM). Sem essa autorização: sem tabelas, sem integração, sem migração, sem produção, sem publicação.
