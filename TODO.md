# TODO: adotar a glacier-ui 0.196.0

O que esta branch já fez: apontou `glacier-ui` e `glacier-build` para a branch
de mesmo nome do motor, ligou `compile_views` no `build.rs` e
`.compiled_views(…)` no daemon. **Nada foi compilado nem testado até o fim.**

## Antes do merge

- [ ] `cargo build` (o build foi interrompido).
- [ ] `glacier check --strict` e `../tools/check-gui.sh`. Controle sem nome para
      o leitor de tela agora reprova: pôr `aria_label = t("…")`, com a chave em
      `locales/en.json` e `locales/pt-BR.json`.
- [ ] `glacier test --aot`, `glacier test` e os testes em Rust relacionados.
- [ ] Rodar com `GLACIER_AOT=1` e conferir as telas na janela.
- [ ] Publicada a 0.196.0, trocar as dependências `git` pela versão do
      crates.io (regra do `AGENTS.md`).

## Compilar as telas

- [ ] `cargo build --release -vv` e ver o que ficou interpretado, e por quê.
- [ ] Ver se as bibliotecas de `.glacier/libs/` entram no `compile_views`.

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
