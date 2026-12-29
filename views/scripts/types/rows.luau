--!strict
-- types/rows.luau — as linhas de lista que mais de uma tela mostra: opções de
-- select e o histórico de execuções. Só tipos.

export type Option = { id: string, label: string }
export type NamedOption = { id: string, name: string }
export type ValueOption = { value: string, label: string }

export type LogExecutionRow = {
    key: string,
    range: string,
    summary: string,
    outcome_label: string,
    outcome_color: string,
    partial: string,
    bytes: number,
    mark: string,
    selected: boolean,
}

return nil
