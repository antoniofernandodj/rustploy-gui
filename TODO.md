# TODO: adotar o que a glacier-ui 0.196–0.199 trouxe

A dependência já é a 0.199.0 do crates.io, com as telas compiladas no release
(`compile_views` no `build.rs`, que inclui `.glacier/libs/`) e todo controle com
nome para o leitor de tela. Requer o `glacier-cli` 0.47.0.

## Tipar as telas

As props já usam a forma enxuta, e as listas percorridas na tela têm tipo.

- [ ] Uniões de texto onde a prop só aceita alguns valores (`kind`, `scope`).
- [ ] Anotar as listas vazias do `state` dos ViewModels
      (`json.array({}) :: { Linha }`), para o `check` conferir os `each`.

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
