--!strict
--!nolint FunctionUnused
-- handlers/services/detail/hub.luau — a tabela `M` do detalhe do serviço: cada módulo de
-- detail/ define as suas funções nela, e `services.luau` a devolve. Uma tabela só, para
-- quem substitui uma função (os testes) valer para todos.

-- `open_service` (logo abaixo) chama estas três antes de elas serem definidas
-- (mais adiante no arquivo), e o Luau só conhece um campo de `M` depois do
-- `function M.x`. O tipo declara a forma de antemão; as definições seguem
-- conferidas contra as assinaturas daqui.
export type ServicesModule = {
    fetch_service_detail: (service_id: string) -> (),
    data_reset: () -> (),
    reset_log_executions: () -> (),
    [string]: any,
}

local M: ServicesModule = {} :: any

return M
