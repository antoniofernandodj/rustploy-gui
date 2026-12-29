# TODO: adotar o que a glacier-ui 0.196–0.199 trouxe

A dependência já é a 0.199.0 do crates.io, com as telas compiladas no release
(`compile_views` no `build.rs`, que inclui `.glacier/libs/`) e todo controle com
nome para o leitor de tela. Requer o `glacier-cli` 0.47.0.

## Tipar as telas

As props usam a forma enxuta, com união nas de valor fixo, e as listas do
`state` dos ViewModels têm tipo (`views/scripts/types/rows.luau` e `kinds.luau`
guardam os que mais de um arquivo usa).

- [ ] Listas dos `app_store` (`infra/screen_stores.luau`): 61 dos 91
      `each` leem delas, e a 0.199 só entende anotação no `state`. Depende de
      mudança na `glacier-ui`.
- [ ] Oito listas do `state` guardadas como texto JSON (`"[]"`): passar a tabela
      e anotar.

## Consultas (`queries`)

- [ ] Trocar o carregando, o erro e o descarte de resposta velha feitos à mão
      por `queries` no ViewModel, com `match @x.status`.
- [ ] Testar sem rede com `vm:resolve` e `vm:reject`.

## Resto da versão

- [ ] `@container` onde o layout depende da largura do painel, não da janela.
- [ ] `virtualize` onde o `glacier check` sugerir.
- [ ] Testes: `find({ role = "button", name = "…" })`.
- [ ] `glacier tree` e `glacier preview --size … --locale pt-BR,en` para
      conferir as telas.
