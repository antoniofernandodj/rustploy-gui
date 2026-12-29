# TODO: adotar o que a glacier-ui 0.196–0.199 trouxe

A dependência já é a 0.199.1 do crates.io, com as telas compiladas no release
(`compile_views` no `build.rs`, que inclui `.glacier/libs/`) e todo controle com
nome para o leitor de tela. Requer o `glacier-cli` 0.47.0.

## Tipar as telas

As props usam a forma enxuta, com união nas de valor fixo, e as listas do
`state` dos ViewModels têm tipo (`views/scripts/types/rows.luau` e `kinds.luau`
guardam os que mais de um arquivo usa).

- [ ] Listas dos `app_store` (`infra/screen_stores.luau`): anotar a lista onde
      o store é declarado (`json.array({}) :: { Linha }`), que a 0.199.1 passou
      a ler. Cobre 51 `each`; outros 8 estão em arquivos sem ViewModel próprio,
      que o `check` não confere.
- [ ] Oito listas do `state` guardadas como texto JSON (`"[]"`): passar a tabela
      e anotar.

## Consultas (`queries`)

As leituras que só mostram dado usam `queries`: destinatários, modelos de
e-mail, tags do registry, URL interna da conexão e o "Importar de outro
servidor". Os testes ficam em `tests/viewmodel/queries.test.luau`.

- [ ] Formulários de git (`general`, `gitsync_form`, `job_form`, `import_form`):
      a resposta também preenche campos, e o `run` não escreve no estado. Pedem
      separar a lista da escolha.
- [ ] Mapa de dependências: a resposta vira o desenho, em 15 campos do `state`.
      Pede passar o desenho para `computed`, que ainda não tem tipo no `check`.

## Listas longas (`virtualize`)

Seis listas usam: a árvore do Explorador, a das dependências, o catálogo de
templates, as execuções guardadas e as duas de importação. A altura declarada
na view é a mesma da classe no `.gss`: mude as duas juntas.

- [ ] As 17 dicas que sobram no `glacier check` são colunas com itens de altura
      variável, junto de formulários ou com arrastar. O motor supõe a mesma
      altura em todos os filhos: exigem redesenhar a linha.
- [ ] `tableview`: declarar `row_height` nas tabelas que crescem (imagens,
      containers, histórico de deploys). Desde a 0.199.1 só as linhas visíveis
      são montadas; o texto que não couber na altura é cortado.

## Resto da versão

- [ ] `@container` onde o layout depende da largura do painel, não da janela.
- [ ] Testes: `find({ role = "button", name = "…" })`.
- [ ] `glacier tree` e `glacier preview --size … --locale pt-BR,en` para
      conferir as telas.
