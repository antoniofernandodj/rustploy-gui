# Plano: o Explorador (Rustploy como sistema de arquivos)

**Status:** etapa 1 (navegar) implementada: `views/shell/explorer/`,
`presentation/explorer_tree.luau`, `handlers/shell/explorer.luau`. Etapa 2
implementada **na lista da direita** (menu de botão direito por linha, sem mudar o
motor); o botão direito na árvore ainda depende do motor (5.1, item 1). As etapas
3 a 5 são proposta.
**Ideia em uma frase:** operar o Rustploy como se opera o Explorador de Arquivos do
Windows ou o Finder. Projetos viram pastas, serviços e jobs viram arquivos, e o que se
faz com cada um fica no botão direito.

---

## 1. Como fica na tela

Uma árvore à esquerda e o conteúdo da pasta escolhida à direita.

```
┌──────────────────────────┬─────────────────────────────────────────────────────┐
│ 📁 loja                  │  loja                                               │
│   📄 api          🟢     │                                                     │
│   📄 worker       🔴     │  Nome           Tipo     Estado      Último deploy  │
│   ↗ pg-principal  🟢     │  api            serviço  🟢 rodando  há 2 h          │
│   ⏱ limpeza      🕒     │  worker         serviço  🔴 falhou   há 10 min       │
│   📁 homologação         │  ↗ pg-principal banco    🟢 rodando  (da Infra)      │
│      📄 api       🟢     │  limpeza        job      🕒 às 03:00                 │
│      📄 worker    🟢     │  homologação    ambiente                            │
│   📁 preview-pr-91       │  preview-pr-91  ambiente                            │
│ 📁 blog                  │                                                     │
│ ──────────────           │                                                     │
│ 🗄 Infra                 │                                                     │
│   📁 Bancos              │                                                     │
│      🛢 pg-principal 🟢  │                                                     │
│   📁 Brokers e cache     │                                                     │
│   📁 Armazenamento       │                                                     │
│ ⚙ Fila de deploy (2)     │                                                     │
│ ⚙ Agendados              │                                                     │
│ ⚙ Volumes                │                                                     │
│ ⚙ Registry               │                                                     │
│ ⚙ Configurações          │                                                     │
└──────────────────────────┴─────────────────────────────────────────────────────┘
```

- **Projeto = pasta, e os serviços dele ficam direto nela.** O projeto é a
  **origem**: não existe uma subpasta "produção".
- **Ambiente = subpasta do projeto.** No Rustploy, um ambiente é uma **cópia** do
  projeto (homologação, preview…) com rede, variáveis e nomes de container próprios,
  e nome livre. Dentro da subpasta ficam as cópias dos serviços. Promover sempre vai
  do ambiente para a origem (ou o contrário, "Trazer da origem"), nunca de um
  ambiente para outro.
- **Branch não é pasta.** A branch é uma configuração do serviço (repositório e
  branch de onde ele faz build) e do job (`Job.git_source`); fica nas Propriedades,
  aba Geral.
- **Serviço, banco e job = arquivo.** O ícone muda sozinho com o estado (rodando,
  falhou, em deploy), a partir dos eventos que o app já recebe do daemon
  (`ServiceStatusChanged`, `DeployStateChanged`, `JobRunStateChanged`).
- **Infra é um projeto especial, a primeira pasta especial da árvore.** Ela guarda
  os bancos, brokers e armazenamentos que o servidor oferece aos projetos (hoje o
  item "Infra" da gaveta, `views/home/infra/`). Fica separada dos projetos comuns,
  como "Este Computador" fica separado das pastas no Windows, e já vem dividida nas
  três categorias da tela atual: Bancos, Brokers e cache, Armazenamento. No daemon
  ela já é um projeto marcado com `Project.infra_host`; a árvore só o tira da lista
  comum e o desenha com ícone e lugar próprios (ver seção 2.1).
- **Dentro de um projeto, um item da Infra aparece como atalho** (↗): `pg-principal`
  acima é o banco da Infra ao qual `loja` tem acesso. Ele não "mora" em `loja`;
  clicar leva ao original, dentro de Infra.
- **As outras telas que não são de um projeto** (fila de deploy, agendados, volumes,
  registry, runtime, ingress, configurações) ficam no fim da árvore como pastas
  especiais, como "Lixeira" e "Este Computador" no Windows. Elas já existem em
  `views/home/`; só mudam de lugar.
- **Barra de caminho no topo:** `loja › homologação › api`, com cada parte clicável.

## 2. Os menus de botão direito

Cada item corresponde a um comando que o daemon **já tem** (nome do comando entre
parênteses).

**Projeto**
- Novo serviço… / Novo job… / Novo ambiente… (`EnvironmentCreate`)
- Fazer deploy de tudo: mostra antes o que vai reiniciar (`ProjectDeployPlan` →
  `ProjectDeploy`)
- Variáveis do projeto (`ProjectEnvSet`) / Segredos (`SecretList`…)
- Baixar infra (.zip)
- Renomear (`ProjectUpdate`) / Excluir (`ProjectDelete`)
- Propriedades

**Ambiente (subpasta)**
- Comparar com a origem (`EnvironmentCompare`)
- Abrir a origem (vai para a pasta do projeto)
- Destruir ambiente (`EnvironmentDestroy`, pedindo o nome e se apaga os volumes)

**Serviço dentro de um ambiente** (além dos itens de serviço abaixo)
- Promover para a origem (`EnvironmentPromote`, deste serviço para o original)
- Trazer da origem (`EnvironmentPromote` no sentido contrário)

**Serviço**
- Fazer deploy (`DeployStart`) / Reiniciar (`ServiceReload`) / Parar (`ServiceStop`)
- Ver logs: abre a janela de log que já existe (`log_window`)
- Deploys ▸ submenu com os últimos 5 (`DeployHistory`):
  - `#482 há 2 h ✓` ▸ Ver log · Voltar para esta versão (`ReleaseRollback`)
  - `#481 ontem ✗` ▸ Ver log
  - Ver todos…
- Backup agora (`ServiceBackupNow`)
- Exportar… (`ServiceExportPlan` → `ServiceExport`)
- Excluir (`ServiceDelete`)
- Propriedades

**Job**
- Rodar agora (`JobRunNow`) / Cancelar (`JobRunCancel`)
- Execuções anteriores ▸ (`JobRunHistory`)
- Ativar/Desativar (`JobUpdate`)
- Renomear (`JobRename`) / Excluir (`JobDelete`)
- Propriedades

**Propriedades** abre uma janela com abas, como Propriedades do Windows: Geral,
Variáveis, Domínios, Volumes, Backups, Saúde, Acesso. Essas abas **já existem** como
componentes em `views/service/` (`general`, `environment`, `domains`,
`volume_attach`, `backup_policy`, `healthcheck`, `access`…). Elas só deixam de ser
uma tela e passam a abrir numa janela própria (`open_window`).

### 2.1 A pasta especial Infra

Como a Lixeira do Windows, ela tem regras próprias: não dá para renomear, excluir
nem criar ambiente nela, e os menus são outros.

**Pasta Infra (ou uma das categorias)**
- Novo banco / broker / armazenamento… (`InfraCreate`, o wizard de serviço em modo
  infra que já existe)
- Mover um serviço para a Infra… (`InfraAdopt`, com o "o que muda / o que fica
  igual" de hoje)
- Auditoria (`InfraAudit`) / Baixar (`InfraDownload`)

**Item da Infra (ex.: `pg-principal`)**
- Os mesmos itens de um serviço (deploy, reiniciar, logs, backup, Propriedades)
- Copiar (Ctrl+C), para depois "Colar atalho" num projeto
- Acessos ▸ submenu com os projetos que usam o item (`SharedAccessList`):
  - `loja` ▸ Abrir projeto · Revogar acesso (`SharedAccessRevoke`)
  - Dar acesso a um projeto… (`SharedAccessGrant`)
- Bancos, vhosts ou buckets dentro dele (`ManagedDatabaseList`)
- Tirar da Infra (`InfraRelease`)

**Atalho da Infra dentro de um projeto (↗)**
- Abrir original (vai para o item dentro de Infra)
- Variáveis que este projeto recebe (`InfraProjectEnv`)
- Revogar acesso deste projeto (`SharedAccessRevoke`)

**Dar acesso: três caminhos para a mesma ação** (`SharedAccessGrant`). Todos
terminam na mesma confirmação, que mostra a variável que os serviços do projeto vão
receber no próximo deploy.

1. **Botão direito no item da Infra → "Dar acesso a um projeto…"**: abre a lista de
   projetos; escolhe e confirma. É o caminho principal e não depende de nada novo no
   motor além do botão direito.
2. **Copiar e "Colar atalho"**, como no Windows: Ctrl+C em `pg-principal`, depois
   botão direito em `loja` → **Colar atalho** (ou Ctrl+V com `loja` selecionado). O
   atalho ↗ aparece dentro de `loja`. Funciona só com teclado e não exige que origem
   e destino estejam visíveis ao mesmo tempo. A área de transferência aqui é interna
   do app (guarda qual item foi copiado), não a do sistema.
3. **Arrastar**, como um extra para quem usa mouse. Só existe no Explorador, porque
   é a única tela em que a Infra e os projetos aparecem juntos: a árvore da esquerda
   mostra os dois. Dá para arrastar de um nó da árvore para outro, ou de um item da
   lista da direita (com a pasta Infra aberta) até um projeto na árvore:

   ```
   │ 📁 loja        ◀───────┐   solta aqui
   │   📁 homologação       │
   │ 📁 blog                │
   │ ──────────────         │
   │ 🗄 Infra               │
   │   📁 Bancos            │
   │      🛢 pg-principal ──┘   pega aqui
   ```

   Para funcionar com muitos projetos, a árvore **rola sozinha** quando o arraste
   chega perto da borda de cima ou de baixo, e uma pasta fechada **se abre** se o
   mouse parar sobre ela por um instante (como no Windows), para dar para soltar
   em `loja › homologação`.

Arrastar nunca é o único caminho para nenhuma ação: tudo o que se faz arrastando
também está no botão direito.

**Mover para a Infra**, no sentido contrário: botão direito no serviço → "Mover para
a Infra…", ou arrastar o serviço até a pasta Infra na árvore. Os dois abrem o mesmo
"o que muda / o que fica igual" de `InfraAdopt`.

## 3. Atalhos que todo mundo já conhece

| Ação | Faz |
|---|---|
| Duplo clique / Enter | abre o serviço (a tela atual dele) |
| Alt+Enter | Propriedades |
| F2 | renomear |
| Delete | excluir, com confirmação |
| Backspace | sobe uma pasta (o `on_back` já existe) |
| Ctrl+clique em vários | menu com "Fazer deploy dos 3" (`DeployBatch`) |
| Ctrl+C num item da Infra, Ctrl+V num projeto | Colar atalho = dar acesso (seção 2.1) |
| Arrastar `api` de `homologação` para a pasta `loja` (na árvore) | pergunta "Promover api para a origem?" e mostra o que muda; o mesmo está no botão direito, "Promover para a origem". Soltar em outro ambiente não faz nada |

## 4. Onde a analogia não encaixa

- **Coisas que pertencem a mais de um lugar:** um item da Infra usado por vários
  projetos (`SharedAccessGrant`), um volume ligado a vários serviços. O original fica
  num lugar só (a pasta Infra, a pasta Volumes) e aparece como **atalho** (↗, o ícone
  com setinha do Windows) dentro de cada projeto que o usa; clicar leva ao original.
- **Botão direito é invisível para quem não sabe que ele existe.** A ação principal
  (Deploy) continua como botão visível no topo da lista. O menu é para o resto.
- **No daemon, um ambiente é um projeto** que aponta para o original
  (`Project.environment.origin_project_id`). A árvore agrupa os ambientes debaixo
  do projeto de origem; isso é só apresentação, o modelo de dados não muda.

## 5. O que precisa mudar

### 5.1 glacier-ui (o motor)

Já existem na 0.185: `treeview` (árvore que abre e fecha), `columnview` (colunas do
Finder), `contextmenu` (menu de botão direito, com `items` montado pelo script) e
`splitter` (divisória arrastável).

Falta:
1. **Botão direito por nó do `treeview`.** Hoje o `contextmenu` envolve um elemento
   inteiro, e o `treeview` só tem "escolher" e "abrir/fechar". Proposta: uma prop
   `on_context(caminho)` que devolve a lista de itens, ou `context_items` por nó.
2. **Duplo clique** (`on_activate`), **ícone e marcador de estado por nó**,
   **seleção múltipla** e teclas (F2, Delete, Enter, Alt+Enter) no `treeview`.
3. **Botão direito por linha** na tabela da direita (`tableview`). A verificar se
   já existe.
4. **Arrastar um nó para outro** (`on_drop(origem, destino)`), dentro do `treeview`
   e da linha da `tableview` até um nó do `treeview`. Junto, duas coisas sem as quais
   arrastar não serve com muitos itens: **rolagem automática** perto das bordas
   durante o arraste e **abrir a pasta** quando o mouse para sobre ela. Pode ficar
   para a etapa 4: tudo o que se faz arrastando também está no botão direito.

### 5.2 rustploy-gui (este repositório)

1. **Tela nova, o Explorador** (`views/explorer/`): `splitter` com a árvore à
   esquerda e a lista à direita. Vira a tela inicial no lugar da gaveta lateral.
2. **Módulo que monta a árvore** (`views/scripts/presentation/explorer_tree.luau`)
   a partir de `ProjectList`, `ServiceList` e `JobList`, agrupando os ambientes pelo
   `origin_project_id`. O projeto com `infra_host` sai da lista comum e vira a pasta
   especial Infra, montada a partir de `InfraList` (categoria e acessos por
   projeto); os acessos (`InfraItem.project_ids`) geram os atalhos dentro de cada
   projeto. O `domain/infra_store.luau` atual já separa esse projeto e pode ser a
   fonte. Fica num store, e os eventos do daemon só atualizam o ícone
   do nó afetado.
3. **Um módulo de menu por tipo** (`views/scripts/presentation/menus/`: `project`,
   `environment`, `service`, `job`) que devolve a lista de itens. Cada item chama
   funções que já existem nos handlers; nenhuma regra nova de negócio mora aqui.
4. **Janela de Propriedades** (`views/properties_window/`) reaproveitando as abas
   de `views/service/`.
5. **Testes:** `tests/explorer/*.test.luau` com a árvore montada a partir de um
   snapshot fixo (ambientes agrupados, ícones por estado) e os itens de menu de cada
   tipo.

### 5.3 Daemon

Para começar, nada. Depois, ajudariam:
- **Eventos de mudança de estrutura** (projeto/serviço/job criado, renomeado,
  excluído). Hoje só há eventos de estado e de log, então a árvore teria de
  recarregar a lista depois de cada ação que muda a estrutura, ou periodicamente,
  para ver mudanças feitas por outra pessoa.
- **Lixeira:** excluir e poder recuperar por alguns dias.
- **Duplicar serviço** (copiar e colar).
- **Mover serviço entre projetos.** Não achei comando para isso
  (`move_target` é sobre variáveis, não serviços).

## 6. A pipeline que já existe: jobs de pré-deploy

O Rustploy já tem uma pipeline simples, só não com esse nome:

- **Fila de pré-deploy do serviço** (`ServiceSpec.pre_deploy_job_ids`, configurada
  na aba Advanced): jobs que rodam em ordem antes do deploy. Durante essa fase o
  deploy fica no estado `PreDeployCheck`.
- **O deploy em etapas** (`DeployState`): checks de pré-deploy, clonar,
  gerar imagem, healthcheck, troca do container, no ar.
- **Ordem entre serviços** (`ServiceSpec.depends_on`, `DeployWithDependencies`).

Juntando:

```
push → [testes] → [migração do banco] → build → healthcheck → no ar
        job 1       job 2                (o deploy do serviço)
```

### 6.1 A confirmar no daemon

O código do daemon não está neste repositório.

1. **Um job que falha bloqueia o deploy?** O nome "check" e o estado
   `PreDeployCheck` indicam que sim, mas a regra não foi vista.
2. **Que commit o job testa?** O job tem repositório e branch próprios
   (`Job.git_source`). Se ele clona o HEAD da branch, pode testar um commit
   diferente do que está sendo publicado (dois pushes seguidos: o deploy é do commit
   A, o teste roda no B). Numa pipeline, o teste roda no mesmo commit que sobe.
3. **O "serviço gatilho" (`Job.trigger_service_id`) não dispara o job:** pelo texto
   da tela, ele só empresta variáveis e segredos do serviço. Então não há etapa
   depois do deploy.

### 6.2 O que falta para ser uma pipeline completa

| Falta | Exemplo prático |
|---|---|
| Rodar o job no mesmo commit do deploy | o problema do item 2 acima |
| Etapas depois do deploy | testar `/health` no ar; reverter sozinho se falhar |
| Re-rodar só a etapa que falhou | a migração falhou, você corrige o banco e roda só ela, sem rodar os testes de novo |
| Etapas em paralelo | lint e testes ao mesmo tempo (menos importante) |
| Passar arquivos de uma etapa para outra | o build gera um arquivo e o passo seguinte usa (hoje, só por volume compartilhado, se der) |

### 6.3 Como aparece no Explorador

- **Na árvore:** o serviço vira uma pastinha, com os jobs de pré-deploy dentro, na
  ordem em que rodam.
- **Propriedades do serviço → aba "Etapas do deploy":** a fila desenhada em
  sequência, com arrastar para reordenar, no lugar da lista da aba Advanced.
- **Deploy em andamento:** cada etapa com o estado dela (✓ ✗ girando); clicar abre
  o log daquela etapa; botão direito numa etapa que falhou oferece "Ver log" e
  "Rodar de novo".

## 7. Etapas

1. **Navegar.** Árvore e lista, só leitura, com duplo clique abrindo as telas atuais.
   Não precisa mudar o motor, se der para viver sem duplo clique por enquanto
   (clicar num serviço abre a tela dele).
2. **Botão direito.** Exige o item 1 de 5.1.
3. **Propriedades em janela.**
4. **Seleção múltipla, arrastar, lixeira, duplicar.** Exige 5.1 (itens 2 a 4) e 5.3.
5. **Pipeline visível.** A aba "Etapas do deploy" e o andamento por etapa (6.3) só
   dependem da GUI; o que está em 6.2 depende das respostas de 6.1 e do daemon.

As telas atuais continuam funcionando até o Explorador cobrir tudo o que elas fazem;
a gaveta lateral sai só no fim da etapa 3.
