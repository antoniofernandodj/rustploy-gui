---
name: "Rustploy Explorer"
description: "Crisp, high-density dark-mode desktop design system matching Rustploy's obsidian-slate palette (#0D1117 / #161B22) with electric blue, emerald green, and crimson action tokens."
---

## Overview

Rustploy Explorer ("O Explorador") brings Rustploy's native **Dark Mode** obsidian-slate visual identity (`#0D1117` canvas, `#161B22` elevated panels, `#30363D` crisp `1px` borders) to a desktop file-explorer layout. Zero drop shadows are used; hierarchy comes from tonal surface stepping and sharp structural borders.

The interface is built for infrastructure engineers and developers who manage multiple projects, staging/preview environments, and shared databases daily. Electric Blue (`#2F81F7` / `#58A6FF`) marks active selections and primary deploy actions, Emerald Green (`#238636` / `#3FB950`) signals live running services (`NO AR` / `rodando`), and Crimson (`#DA3633`) isolates destructive or stop actions.

## Colors

The palette uses Rustploy's **Obsidian Slate** dark surfaces paired with **Electric Blue** (`#2F81F7` / `#58A6FF`) for primary actions, brand title, and active selection, **Emerald Green** (`#238636` / `#3FB950`) for live status and creation, and **Crimson Red** (`#DA3633` / `#F85149`) for failures and destructive actions.

```yaml
colors:
  success: "#238636"
  on-success: "#FFFFFF"
  success-container: "#132E1E"
  on-success-container: "#3FB950"
  warning: "#D29922"
  on-warning: "#0D1117"
  warning-container: "#2D220B"
  on-warning-container: "#E3B341"
  light:
    primary: "#1F6FEB"
    on-primary: "#FFFFFF"
    primary-container: "#388BFD"
    on-primary-container: "#262626"
    secondary: "#238636"
    on-secondary: "#FFFFFF"
    secondary-container: "#DCFCE7"
    on-secondary-container: "#14532D"
    tertiary: "#D29922"
    on-tertiary: "#3A3A3A"
    tertiary-container: "#FEF3C7"
    on-tertiary-container: "#78350F"
    error: "#DA3633"
    on-error: "#FFFFFF"
    error-container: "#FFDAD6"
    on-error-container: "#93000A"
    background: "#F6F8FA"
    on-background: "#1F2328"
    surface: "#F6F8FA"
    surface-dim: "#D0D7DE"
    surface-bright: "#FFFFFF"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F6F8FA"
    surface-container: "#EAEEF2"
    surface-container-high: "#E1E6EB"
    surface-container-highest: "#D8DEE4"
    on-surface: "#1F2328"
    surface-variant: "#DDF4FF"
    on-surface-variant: "#656D76"
    outline: "#6E7781"
    outline-variant: "#D0D7DE"
    inverse-surface: "#161B22"
    inverse-on-surface: "#E6EDF3"
    inverse-primary: "#58A6FF"
  dark:
    primary: "#58A6FF"
    on-primary: "#0D1117"
    primary-container: "#1F6FEB"
    on-primary-container: "#FFFFFF"
    secondary: "#3FB950"
    on-secondary: "#0D1117"
    secondary-container: "#238636"
    on-secondary-container: "#FFFFFF"
    tertiary: "#E3B341"
    on-tertiary: "#0D1117"
    tertiary-container: "#9E6A03"
    on-tertiary-container: "#FFFFFF"
    error: "#FF7B72"
    on-error: "#0D1117"
    error-container: "#DA3633"
    on-error-container: "#FFFFFF"
    background: "#0D1117"
    on-background: "#E6EDF3"
    surface: "#0D1117"
    surface-dim: "#090C10"
    surface-bright: "#21262D"
    surface-container-lowest: "#0D1117"
    surface-container-low: "#161B22"
    surface-container: "#1C2128"
    surface-container-high: "#21262D"
    surface-container-highest: "#292E36"
    on-surface: "#E6EDF3"
    surface-variant: "#18283E"
    on-surface-variant: "#8B949E"
    outline: "#6E7681"
    outline-variant: "#30363D"
    inverse-surface: "#E6EDF3"
    inverse-on-surface: "#0D1117"
    inverse-primary: "#1F6FEB"
```

## Typography

**Space Grotesk** provides sharp geometric structure for folder titles and headings. **Geist** handles dense tree labels, table cells, and menus with clean legibility. **Space Mono** renders technical identifiers, timestamps, schedules, and keyboard shortcut hints with tabular alignment.

```yaml
typography:
  display-md:
    fontFamily: "Space Grotesk"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 44px
    letterSpacing: -0.5px
  display-md-mobile:
    fontFamily: "Space Grotesk"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 34px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Space Grotesk"
    fontSize: 22px
    fontWeight: 600
    lineHeight: 28px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Space Grotesk"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  title-md:
    fontFamily: "Space Grotesk"
    fontSize: 15px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  body-md:
    fontFamily: "Geist"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Geist"
    fontSize: 13px
    fontWeight: 400
    lineHeight: 18px
    letterSpacing: 0px
  label-lg:
    fontFamily: "Geist"
    fontSize: 13px
    fontWeight: 600
    lineHeight: 18px
    letterSpacing: 0px
  label-md:
    fontFamily: "Geist"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.25px
  label-sm:
    fontFamily: "Geist"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 14px
    letterSpacing: 0.25px
  mono-sm:
    fontFamily: "Space Mono"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0px
  mono-xs:
    fontFamily: "Space Mono"
    fontSize: 11px
    fontWeight: 400
    lineHeight: 14px
    letterSpacing: 0px
```

## Layout & Spacing

Desktop-first **Fluid Splitter Grid**: a fixed-minimum resizable left tree pane (`260px`–`300px`) separated by a `1px` draggable splitter from the main content pane. Compact Explorer density keeps tree rows at `32px` height and table rows at `38px` height on a strict `4px` base grid.

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 12px
  gutter-lg: 16px
  gutter-xl: 24px
  page-margin: 20px
```

## Elevation & Depth

**Crisp Borders & Tonal Layers**: zero drop shadows across the workspace. Hierarchy is established through `1px` structural `outline-variant` dividers and subtle tonal shifts (`surface-container-lowest` `#FFFFFF` for the main table canvas, `surface-container-low` `#F2F4F6` for the left explorer tree and status bar, `surface-container` `#ECEEF0` for hover states).

## Shapes

**Crisp Squared** geometry reinforces the precision of a file-system tool. Corners stay tight (`2px`–`4px`) on buttons, tree items, table rows, and badges; pills (`9999px`) are reserved strictly for live status dots.

```yaml
rounded:
  none: 0px
  sm: 2px
  DEFAULT: 4px
  md: 6px
  lg: 8px
  full: 9999px
```

## Motion & Micro-interaction

Snappy, mechanical state feedback (`100ms` ease-out) for row hover, tree expand/collapse chevrons, and selection highlights. Nothing loops or bounces.

```yaml
motion:
  state-change:
    duration: 100ms
    delay: 0ms
    timingFunction: ease-out
  tree-toggle:
    duration: 140ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
```

## Voice & Content Strategy

- **Tone**: Direct, technical, and Brazilian Portuguese (`pt-BR`), matching native desktop utilities.
- **Capitalisation**: Sentence case for all labels, table headers, and menu items (`Fazer deploy`, `Último deploy`, `Brokers e cache`).
- **Terminology**: Use exact Rustploy concepts: *projeto* (pasta), *ambiente* (subpasta), *serviço*, *job*, *banco*, *Infra*, *atalho*, *origem*.
- **Timestamps & numbers**: Relative time in Portuguese (`há 2 h`, `há 10 min`, `às 03:00`) using `tabular-nums` in `Space Mono`.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** → `@components/badge.html` — `badge-numeric`, `badge-dot`
- **Breadcrumb** → `@components/breadcrumb.html` — `breadcrumb-standard`, `breadcrumb-with-icon`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Dropdown Menu** → `@components/dropdown-menu.html` — `dropdown-menu-standard`, `dropdown-menu-with-icon`, `dropdown-menu-with-submenu`
- **Table** → `@components/table.html` — `table-standard`, `table-interactive`, `table-selectable`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
