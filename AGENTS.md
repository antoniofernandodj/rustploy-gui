# rustploy-gui — regras para agentes

## Sempre que abrir uma sessão aqui: colete contexto abrangente antes de qualquer tarefa

Toda sessão iniciada neste diretório (`rustploy-gui/`) deve começar coletando
contexto abrangente dos **dois** lugares abaixo, antes de mexer em qualquer
arquivo:

1. **Um nível acima (`../` — o agregador `rustploy/`)**, que reúne os três
   repositórios do projeto por submodules:
   - `../AGENTS.md` — a referência única do projeto (convenções, arquitetura,
     o fluxo do glacier-ui, i18n, nomes, Luau, webui). Leia-o.
   - `../docs/indice/INDEX.md` — o índice dos três repos, feito para achar
     código gastando pouco token; **comece por ele** antes de grep ou de ler
     arquivos grandes inteiros. Ele aponta os índices de área
     (ex.: `gui-handlers.md`) e o `comandos.md` (Command → handler no daemon →
     quem chama na GUI/webui).
   - Consulte também o que a tarefa pedir: `../TODO.md`, `../docs/`.

2. **O framework UI desktop, `/home/itemize/Desenvolvimento/glacier-ui/`** —
   o motor que renderiza as telas `.gv` desta GUI:
   - `README.md` — visão geral do motor.
   - `docs/LINGUAGEM.md` — a gramática de `.gv`/GSS (a fonte da verdade da
     sintaxe que `views/` usa).
   - Outros docs conforme o assunto: `PRIMITIVAS.md`, `BUILTINS.md`,
     `GSS_MODERNO.md`, `I18N.md`, `VIEWMODEL`/`PLANO_VIEWMODEL.md`,
     `TROUBLESHOOTING.md`, etc.

   **Pode adaptar o motor sempre que precisar.** Se uma feature de tela
   exigir algo que o motor não faz hoje — primitiva nova, prop nova,
   comportamento do builder, GSS, ViewModel, o que for — o caminho é **mudar
   o `glacier-ui`**, não contornar dentro do `rustploy-gui`: nada de runtime
   paralelo, shim ou gambiarra no cliente (isso já aconteceu uma vez — um
   `iced::daemon` inteiro reimplementado aqui — e o buraco certo foi fechado
   no motor). Se algo parecer faltar, o lugar de consertar é o glacier.

   **Como adaptar (fluxo completo no `../AGENTS.md`):** o `rustploy-gui`
   consome o `glacier-ui` **do crates.io, com versão fixada** no `Cargo.toml`
   — nunca `path`, nunca `[patch]`. **Toda adaptação termina nas duas coisas:
   o motor publicado no crates.io e este repo consumindo essa versão nova.**
   Em ordem:

   1. Conferir se o tree local bate com o publicado (`diff` com
      `~/.cargo/registry`, nos dois sentidos; recuperar divergência primeiro,
      em commit separado).
   2. Fazer a mudança no `glacier-ui`, bumpar a versão no `Cargo.toml` dele e
      anotar no `CHANGELOG.md`.
   3. Rodar um **exemplo de verdade** (`cargo run --example …`) — `cargo
      test` verde não basta para feature de UI.
   4. Commit completo **e push antes** do publish (o passo que evita a
      divergência do item 1).
   5. **Publicar o motor**: `cargo publish` (validar antes com
      `cargo publish --dry-run`).
   6. **Usar a versão nova aqui**: subir o `glacier-ui` para a versão
      recém-publicada no `Cargo.toml` do `rustploy-gui` e rodar `cargo check`
      para confirmar. Sem isso o `rustploy-gui` continua na versão velha e a
      adaptação não chega na tela.

O contexto desses dois lugares vem **antes** de qualquer edição: eles definem
as convenções que este repo segue e a sintaxe que o `views/` aceita.
