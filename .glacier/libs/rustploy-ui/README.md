# rustploy-ui

Componentes de interface para apps [glacier-ui](https://github.com/antoniofernandodj/glacier-ui),
extraídos do [rustploy-gui](https://github.com/antoniofernandodj/rustploy-gui).
Só `.gv`: nada de Rust, e nenhum deles lê dado do app além das props.

```bash
glacier add antoniofernandodj/rustploy-ui.git
```

```gv
resources {
  link(rel = import, href = "@rustploy-ui/stat_card.gv", as = StatCard)
}
StatCard(label = "SERVICES", value = @count)
```

## Componentes

| Arquivo | Props | O que é |
|---|---|---|
| `stat_card.gv` | `label`, `value`, `accent` | um número com o rótulo em cima |
| `badge.gv` | `color`, `label` | ponto e rótulo na cor dada |
| `state_cell.gv` | `kind`, `label` | estado numa tabela; `kind`: `ok`, `bad`, `info`, `warn`, `muted` |
| `loading_row.gv` | `note` | spinner com "Carregando dados…" ou o texto de `note` |
| `tab_button.gv` | `label`, `current`, `target`, `action` | uma aba, acesa quando `current` é `target` |
| `picker_row.gv` | `title`, `subtitle`, `button_label`, `action` | linha de escolha com um botão |
| `window_frame.gv` | (conteúdo no `slot`) | bordas que redimensionam uma janela sem decoração |

## Aparência

As cores padrão estão em `styles/colors.gss`. Para trocar uma, declare a variável no
`:root` da folha global do app; a que faltar fica no padrão:

`--surface`, `--raised`, `--border`, `--accent`, `--blue`, `--blue-hover`, `--spin`,
`--green`, `--green-a`, `--green-b`, `--muted`, `--faint`, `--ok`, `--warn`, `--error`.

Para ajustar um componente num lugar só, a folha global do app alcança as classes
dele: `.compacto .stat-card { padding: 6 12; }`.

O texto de `loading_row.gv` vem em `en` e `pt-BR`; troque-o no catálogo do app
com `{ "rustploy-ui": { "loading": "…" } }`.
