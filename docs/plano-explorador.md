# Plano: o Explorador (Rustploy como sistema de arquivos)

**Status:** proposta, nada implementado ainda.
**Ideia em uma frase:** operar o Rustploy como se opera o Explorador de Arquivos do
Windows ou o Finder. Projetos viram pastas, serviços e jobs viram arquivos, e o que se
faz com cada um fica no botão direito.

---

## 1. Como fica na tela

Uma árvore à esquerda e o conteúdo da pasta escolhida à direita.

```
┌─────────────────────────┬──────────────────────────────────────────────────┐
│ 📁 loja                 │  loja › produção                                 │
│   📁 produção           │                                                  │
│      📄 api        🟢   │  Nome        Tipo     Estado     Último deploy   │
│      📄 worker     🔴   │  api         serviço  🟢 rodando  há 2 h          │
│      🛢 postgres   🟢   │  worker      serviço  🔴 falhou   há 10 min       │
│      ⏱ limpeza    🕒   │  postgres    banco    🟢 rodando  há 3 dias       │
│   📁 staging            │  limpeza     job      🕒 às 03:00                 │
│ 📁 blog                 │                                                  │
│ ─────────────           │                                                  │
│ ⚙ Fila de deploy (2)    │                                                  │
│ ⚙ Agendados             │                                                  │
│ ⚙ Volumes               │                                                  │
│ ⚙ Registry              │                                                  │
│ ⚙ Configurações         │                                                  │
└─────────────────────────┴──────────────────────────────────────────────────┘
```

- **Projeto = pasta.** Cada ambiente (produção, staging) é uma subpasta dentro dele.
- **Serviço, banco e job = arquivo.** O ícone muda sozinho com o estado (rodando,
  falhou, em deploy), a partir dos eventos que o app já recebe do daemon
  (`ServiceStatusChanged`, `DeployStateChanged`, `JobRunStateChanged`).
- **As telas que não são de um projeto** (fila de deploy, agendados, volumes,
  registry, runtime, ingress, configurações) ficam no fim da árvore como pastas
  especiais, como "Lixeira" e "Este Computador" no Windows. Elas já existem em
  `views/home/`; só mudam de lugar.
- **Barra de caminho no topo:** `loja › produção › api`, com cada parte clicável.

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
- Comparar com… (`EnvironmentCompare`)
- Promover para… (`EnvironmentPromote`)
- Destruir ambiente (`EnvironmentDestroy`)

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

## 3. Atalhos que todo mundo já conhece

| Ação | Faz |
|---|---|
| Duplo clique / Enter | abre o serviço (a tela atual dele) |
| Alt+Enter | Propriedades |
| F2 | renomear |
| Delete | excluir, com confirmação |
| Backspace | sobe uma pasta (o `on_back` já existe) |
| Ctrl+clique em vários | menu com "Fazer deploy dos 3" (`DeployBatch`) |
| Arrastar `api` de staging para produção | pergunta "Promover api para produção?" e mostra o que muda |

## 4. Onde a analogia não encaixa

- **Coisas que pertencem a mais de um lugar:** um banco compartilhado entre projetos
  (`SharedAccessGrant`), um volume ligado a vários serviços. Elas aparecem como
  **atalho** (o ícone com setinha do Windows) dentro de cada projeto que as usa, e
  clicar leva ao original.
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
4. **Arrastar um nó para outro** (`on_drop(origem, destino)`). Pode ficar para a
   etapa 4.

### 5.2 rustploy-gui (este repositório)

1. **Tela nova, o Explorador** (`views/explorer/`): `splitter` com a árvore à
   esquerda e a lista à direita. Vira a tela inicial no lugar da gaveta lateral.
2. **Módulo que monta a árvore** (`views/scripts/presentation/explorer_tree.luau`)
   a partir de `ProjectList`, `ServiceList` e `JobList`, agrupando os ambientes pelo
   `origin_project_id`. Fica num store, e os eventos do daemon só atualizam o ícone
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

## 6. Etapas

1. **Navegar.** Árvore e lista, só leitura, com duplo clique abrindo as telas atuais.
   Não precisa mudar o motor, se der para viver sem duplo clique por enquanto
   (clicar num serviço abre a tela dele).
2. **Botão direito.** Exige o item 1 de 5.1.
3. **Propriedades em janela.**
4. **Seleção múltipla, arrastar, lixeira, duplicar.** Exige 5.1 (itens 2 a 4) e 5.3.

As telas atuais continuam funcionando até o Explorador cobrir tudo o que elas fazem;
a gaveta lateral sai só no fim da etapa 3.
