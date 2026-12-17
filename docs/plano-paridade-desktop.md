# Plano: recuperar na área de trabalho o que a tela antiga fazia

**Status:** implementado (2026-12-16), todas as etapas, com as opções recomendadas
em "Decisões em aberto". As telas antigas foram removidas.
**Problema:** com a área de trabalho, os mini-apps e o Explorador no lugar da barra
lateral, dez coisas da última release ficaram sem caminho ou pioraram. O código de
quase todas continua no repositório.
Complementa o [`plano-explorador.md`](plano-explorador.md).

## Onde cada coisa deve morar

| Tipo de função | Lugar |
|---|---|
| Age sobre um item (projeto, serviço, job) | botão direito no Explorador, e botão visível se for a ação principal |
| Configura um item | Propriedades do projeto, ou a aba do serviço ou job |
| Compara ou acompanha, e se olha ao lado de outra coisa | janela própria, com pill |
| Avisa de algo | ícone na barra de tarefas e central de notificações |
| Acha qualquer coisa | menu Iniciar |
| Age sobre o servidor inteiro | o mini-app que mostra o que será afetado |

Nenhuma ação fica só no botão direito: ele é invisível para quem não o conhece.

## Resumo

| # | Função | Onde fica | Tamanho |
|---|---|---|---|
| 1 | Ambientes | Explorador e janela "Comparar" | grande |
| 2 | Novo job pela pasta | botão "Novo ▾" do Explorador | pequeno |
| 3 | Descrição do serviço | aba Geral do serviço | pequeno |
| 4 | Tempo de deploy e aquecido/frio | cabeçalho do serviço | pequeno |
| 5 | Nome e ID do container | aba Geral do serviço | pequeno |
| 6 | Aviso do git | barra de tarefas e notificações | médio |
| 7 | Aviso de atualização | menu Iniciar e notificações | pequeno, depois do 6 |
| 8 | Parar tudo | mini-app Em execução | pequeno |
| 9 | Bancos do projeto | Propriedades do projeto | pequeno |
| 10 | Ordem dos serviços no servidor | "Ordem livre" do Explorador | médio |
| 11 | Busca | menu Iniciar, Explorador e mini-apps | grande |

Nada aqui pede mudança no daemon nem, pelo que li, no glacier-ui.

---

## 1. Ambientes

**Na tela**

- **Criar:** botão direito no projeto, ou "Novo ▾" com ele aberto → "Novo ambiente…".
  Um diálogo pede o nome, como o de novo projeto. A subpasta aparece já escolhida.
- **Ambiente (subpasta):** o menu ganha "Comparar com a origem", "Abrir a origem" e
  "Destruir ambiente…". Este último **substitui** "Excluir projeto", que hoje aparece
  ali e fica bloqueado quando há serviço ou job dentro.
- **Comparar** abre uma janela com pill, "homologação ↔ loja": versões, diferenças e
  os botões Promover e Trazer por serviço. É janela, e não aba, para ficar ao lado do
  Explorador. Com um ambiente aberto, a barra de ferramentas também mostra "Comparar".
- **Serviço dentro de um ambiente:** o menu ganha "Promover para a origem" e "Trazer da
  origem", com a mesma confirmação de hoje. Se não der para levar (stack Compose, sem
  release), um aviso diz o motivo.
- **Destruir:** diálogo no Explorador, com o nome digitado e a escolha de apagar os
  volumes. Ao terminar, a aba sobe para o projeto de origem.

**O que reaproveita:** `project_environments`, `new_environment`,
`destroy_environment` e `handlers/projects/environments.luau`. Todos leem o projeto
em `selected_project_id`, então a janela só precisa nascer com ele definido.

**O que é novo**

- Mini-app `environment_compare`, cujo alvo é o id do ambiente.
- `environments.promote` hoje recebe a posição na última comparação. Passa a existir uma
  versão por id de serviço, que busca a comparação na hora, para o menu usar.
- `explorer_menu`: `environment` sai do caso de `project` e `service` passa a saber se
  está num ambiente.
- Depois de destruir, navegar pelo Explorador em vez de `open_project`.

**A confirmar:** "Renomear" num ambiente muda o nome do projeto-cópia, mas a árvore
mostra o nome do ambiente. Pelo código, parece não ter efeito visível. Não achei comando
para renomear ambiente; se for isso mesmo, a entrada sai do menu.

**Pronto quando:** dá para criar, comparar, promover, trazer e destruir sem sair do
Explorador e da janela Comparar.

## 2. Novo job pela pasta do projeto

**Na tela:** o botão "Novo serviço" vira **"Novo ▾"** em projetos e ambientes: Serviço,
Job e, só na origem, Ambiente. O clique direto continua criando serviço. As mesmas
entradas vão para o botão direito, o fundo da pasta e o menu Arquivo.

**Como:** a janela de novo job já aceita projeto preenchido
(`new_job_preset_project_id`). Falta uma função que abra com a pasta atual e busque os
secrets do projeto; essa busca hoje está dentro de `open_new_job_for_service` e deve
virar função comum.

**Pronto quando:** o job criado pela pasta nasce nela e aparece sem atualizar à mão.

## 3. Descrição do serviço

**Na tela:** no topo da aba **Geral**, editada no lugar e gravando sozinha, como já é no
job. Não vai no cabeçalho, para não tirar altura das outras abas.

**Como:** colocar `ServiceDescription` em `explorer_service_general`. O carregamento já
acontece ao abrir o serviço.

**Pronto quando:** editar, trocar de aba e reabrir mostra o texto novo, e um serviço nunca
mostra a descrição de outro.

## 4. Tempo de deploy e selo aquecido/frio

**Na tela:** ao lado do estado, no cabeçalho: `⏱ em deploy · 42 s` e `◐ aquecido`.

**Como:** os campos já chegam ao store; falta desenhá-los. O cronômetro, porém, só conta
deploys iniciados pela própria janela (`State.deploy_track`). Um webhook ou outra janela
não o ligaria. Ele passa a sair de `engine.active`, que traz todos os deploys.

**Pronto quando:** um deploy por webhook mostra o tempo correndo e o selo some no fim.

## 5. Nome e ID do container

**Na tela:** na aba Geral, um cartão **Containers**, com uma linha por réplica: nome, ID
curto, estado e botões de copiar. O serviço de várias réplicas ou Compose fica melhor
atendido do que no cartão antigo.

**Como:** `service_overview.luau` já recebe `record.containers`; publicar a lista e
reaproveitar o copiar do `ServiceCard`.

**Pronto quando:** o botão copia o ID completo, não o curto.

## 6. Aviso do git

**Na tela**

- O botão "Git" ganha três estados: cinza (desligado), verde (em dia) e **amarelo com um
  ponto** (problema). Com problema, passar o mouse mostra a mensagem. O clique continua
  abrindo Sincronização com Git.
- Quando o problema **começa**, entra na central e sai uma notificação do sistema.
- Clicar numa notificação passa a **levar ao assunto**: sincronização, atualizações ou a
  aba Deployments do serviço. Hoje só marca como lida.

**Como**

- `state_git_alert_message` já existe. Comparar com o valor anterior em
  `apply_snapshot`, só na janela principal.
- Guardar por servidor o último problema avisado, para não repetir ao abrir o app, e
  limpar quando ele se resolver. O id da notificação inclui a data, porque
  `desktop_notifications.add` descarta ids repetidos e o problema pode voltar.
- Notificações ganham um destino opcional. As antigas, sem destino, seguem funcionando.
- Abrir Configurações numa aba hoje depende do **título** da janela ser "Sincronização
  com Git". Trocar por um alvo explícito (`gitsync`, `updates`).

**Pronto quando:** o mesmo problema avisa uma vez, some ao ser resolvido e avisa de novo
se voltar.

## 7. Aviso de atualização

**Na tela:** um ponto no botão Iniciar e o selo "nova versão" em Configurações, no menu.
Uma notificação **por versão**, que abre Configurações → Atualizações.

**Como:** `update_is_available` já vem no snapshot; usar o mecanismo do item 6.

**Pronto quando:** a versão X avisa uma vez e o ponto fica até atualizar.

## 8. Parar tudo

**Na tela:** botão vermelho no topo do mini-app **Em execução**, com a confirmação
dizendo quantos serviços vão parar. Fica ali porque a pessoa vê o que será afetado; no
menu Iniciar, ao lado de Desconectar, um clique errado custaria caro. A busca (item 11)
também o encontra.

**Como:** mover `stop_all` de `shell.vm.luau` para um handler comum. O resultado hoje é
escrito numa linha da tela de login, que ninguém vê: passa a ser um aviso na tela.

**Pronto quando:** cancelar não para nada, e confirmar mostra quantos pararam ou o erro.

## 9. Bancos do projeto

**Na tela:** aba **Bancos** em Propriedades do projeto, ao lado de Variáveis e Secrets:
usar um banco compartilhado, ver e copiar a URL, editar e remover.

**Como:** `ProjectDatabasesTab` entra em `explorer_properties`, que já define o projeto
selecionado. Chamar `project_databases.load()` ao abrir a aba.

**Pronto quando:** criar um banco ali faz o atalho ↗ aparecer na pasta do projeto.

## 10. Ordem dos serviços no servidor

**Na tela:** nada novo. Em "Ordem livre", mover um **serviço** para cima ou para baixo
grava no servidor, e a ordem passa a valer em qualquer computador e na webui.

**Como**

- `move_row` num serviço chama `ProjectServicesReorder` com todos os serviços da pasta.
  No daemon essa ordem é só de exibição: não muda a ordem de deploy.
- Jobs, atalhos e subpastas não têm ordem no daemon e continuam locais. Por isso, na ordem
  livre, os serviços ficam juntos, antes deles.
- Se a gravação falhar, a linha volta ao lugar e aparece o erro.
- Ordens locais já salvas para serviços deixam de valer; a do servidor manda.
- A janela "Reordenar serviços" deixa de ser necessária. Arrastar na pasta fica para
  depois.

**Pronto quando:** mover num computador muda a ordem livre em outro.

## 11. Busca

A busca antiga filtrava a tela aberta. Com várias janelas, viram três coisas:

1. **Achar e abrir: menu Iniciar.** Um campo no topo, já com o foco. Mostra projetos,
   ambientes, serviços, jobs, itens da Infra, mini-apps e ações (Parar tudo). Enter abre
   o primeiro. `Ctrl+K` abre o menu na área de trabalho.
2. **Filtrar a pasta: Explorador.** `Ctrl+F` mostra um campo na barra de ferramentas, que
   filtra a pasta e as subpastas. Esc limpa.
3. **Filtrar a lista: mini-apps.** O campo antigo (`TopSearch`) volta ao topo de Em
   execução, Deployments, Runtime e Infra. O termo já é próprio de cada janela.

**Como**

- A parte 3 é reaproveitar o componente, e sai primeiro.
- As partes 1 e 2 usam uma função pura nova, `presentation/explorer_search.luau`, sobre o
  índice de `explorer_tree`: nome que começa com o termo vem antes de nome que contém, sem
  diferenciar maiúsculas nem acentos.
- A Infra não vem no snapshot: buscar ao abrir o menu, sem travar os outros resultados.

**A confirmar:** foco automático e setas do teclado dentro do popover do menu Iniciar. Se
as setas exigirem mudança no motor, a primeira versão fica com Enter e mouse.

**Pronto quando:** digitar parte do nome de um serviço e apertar Enter abre o serviço no
Explorador.

---

## Etapas

Cada etapa é entregue e testada sozinha.

1. **Tela do serviço** (3, 4, 5): pequena e usada todo dia.
2. **Ambientes e "Novo ▾"** (1, 2): a maior perda; os dois mexem nos mesmos menus.
3. **Avisos** (6, 7).
4. **Parar tudo, bancos e ordem** (8, 9, 10).
5. **Busca** (11): a parte 3 antes, depois Explorador e menu Iniciar.
6. **Limpeza:** com tudo conferido no app, remover a barra lateral, o topo e as telas
   antigas de projeto, serviço e job. Só depois das outras.

## Em todas as etapas

- Textos em `locales/en.json` e `pt-BR.json`.
- Teste Luau da regra nova e conferência no app, com duas janelas abertas quando a ação
  muda o servidor.
- Uma ação que muda o servidor avisa as outras janelas (`server_changed`).
- **webui:** ela é o segundo cliente e não tem área de trabalho. Antes de cada etapa,
  conferir se ela ainda oferece a função; não verifiquei isso neste plano.

## Decisões em aberto

1. **Comparar ambiente em janela própria** (recomendado) ou numa aba do Explorador?
2. **Parar tudo só em Em execução** (recomendado) ou também no menu Iniciar?
3. **A tela antiga sai na etapa 6** (recomendado) ou fica como alternativa?
