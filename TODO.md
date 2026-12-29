# TODO: adotar o que a glacier-ui 0.196–0.199 trouxe

A dependência já é a 0.199.0 do crates.io, com as telas compiladas no release
(`compile_views` no `build.rs`, que inclui `.glacier/libs/`) e todo controle com
nome para o leitor de tela. Requer o `glacier-cli` 0.47.0.

## No agregador

- [ ] `.github/workflows/ci.yml`: `glacier-cli` 0.43.1 → 0.47.0 (versão e chave
      do cache).
- [ ] `tools/check-gui.sh`: ignorar as linhas `dica:`, que não reprovam no
      `--strict` mas entram como achado novo na lista-base.

## Tipar as telas

- [ ] `type` e `nome: T` em `props` e `state`, componente por componente.
- [ ] Reaproveitar os tipos do Luau (`type X from "….luau"`).
- [ ] Rodar `glacier check --tipos` e commitar o `ctx.d.luau`.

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
