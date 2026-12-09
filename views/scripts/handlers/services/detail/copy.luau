--!strict
--!nolint FunctionUnused
-- handlers/services/detail/copy.luau — copiar nome/id do container e valores de ctx.
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

-- Copiar nome/id do container do card (valor de item do ForEach: o
-- `clipboard:` da markup não o alcança, por isso `copy` + toast).

local M = {}
function M.copy_container_name(name: string): ()
    copy(name)
    toast { message = i18n.tr("Nome copiado"), kind = "success" }
end

function M.copy_container_id(container_id: string): ()
    copy(container_id)
    toast { message = i18n.tr("ID copiado"), kind = "success" }
end

-- Botões "Copiar" da markup: copia o valor da chave de contexto e avisa por
-- toast (o `clipboard:` embutido copia em silêncio). O sufixo é o NOME da
-- chave.
function M.copy_ctx(key: string): ()
    copy(ctx[key] or "")
    toast {
        message = i18n.tr("Copiado para a área de transferência"),
        kind = "success",
    }
end

return M