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

## Guia de estilo dos `.gv`, `.gss` e `.luau`

### Largura

**Nenhuma linha passa de 79 colunas**, comentários inclusive. Trava:
`cargo test --test columns`. Ficam de fora só os arquivos gerados
(`ctx.d.luau`, `glacier.d.luau`, `types/protocol.luau`) e a linha que é só o
`href = "…"` de um import, que a linguagem não deixa quebrar.

- `.luau`: rode `stylua views`. Ele não quebra comentário nem texto: um texto
  longo vira `"…" .. "…"`.
- `.gv`: um atributo por linha, com vírgula no fim, e o `)` sozinho.
- `.gss`: uma propriedade por linha quando a regra não couber em uma.
- Se a linha só cabe com muito recuo, o bloco está fundo demais: extraia uma
  função ou um componente.

### Tipos no Luau

- Todo arquivo começa com `--!strict` (testes: `--!nonstrict`).
- Toda função declara o tipo dos parâmetros e do retorno, inclusive `(): ()`.
- **`any` não entra em código novo.** Dado cru (prop, JSON, resposta) é
  `unknown` e passa por `Helpers.fields`/`Helpers.text_field` ou por um
  `type(x) == "table"`. A contagem por pasta só pode descer.
- Tipo de outro módulo se usa pelo `require` dele (`Protocol.ServiceSpec`).
  Não copie a definição.
- Todo ViewModel anota `vm: <Caminho>Vm`. O tipo é **gerado** e global, não se
  importa: se o editor não o acha, rode `glacier check --tipos` e faça o
  commit do `ctx.d.luau`.
- `require` circular vira `any` sem avisar. Peça o módulo dentro da função
  (`local function actions() return require("…") end`).

### `.gv`

- Componente importa tudo o que usa. Não conte com o import da janela.
- Texto visível sempre por `t("…")`, com a chave em `locales/en.json` e
  `locales/pt-BR.json`. No Luau, `i18n.t`/`i18n.tr`.
- Toda prop tem tipo, na forma enxuta: `nome: string = ""`.
  Conta ou condição repetida vira campo do ViewModel.
- Comentário de uma linha. O porquê vai no `README.md`.

### `.gss`

- Classes em BEM, em inglês e por extenso: `bloco__parte--variante`.
- Cor só por variável (`var(--border)`), nunca o hexadecimal no componente.
- Classe usada por mais de uma janela mora em `views/styles/`.
- `text` ignora `padding`: ponha o texto numa `row` com o espaçamento.

### Luau

- Nomes por extenso, em inglês. Um único argumento tabela vai sem parênteses:
  `f{ … }` (o `stylua` escreve `f { … }`).
- Store só se grava por `Stores.<store>.set`. Removeu um campo? Procure todas
  as gravações: gravar em campo não declarado só falha ao rodar.
- **Cada janela tem memória própria**: quem mostra um dado o busca (README,
  6.3b).

### Antes de dar por pronto

```bash
stylua views && glacier check --tipos
glacier test && cargo test --no-fail-fast
../tools/check-gui.sh
```

E abra a tela: um campo removido ou uma janela sem dados passa nos testes.
