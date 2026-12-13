--!strict
--!nolint FunctionUnused
-- handlers/services/detail/copy.luau — o "Copiar" dos botões: copia e avisa.
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em
-- `M` (detail/hub.luau), a tabela única que os consumidores e os testes
-- enxergam.

-- Copiar nome/id do container do card (valor de item do ForEach: o
-- `clipboard:` da markup não o alcança, por isso `copy` + toast).

local M = {}

-- Botões "Copiar" da markup: o valor chega pronto (`copy_value(@campo)`), e o
-- toast avisa (o `clipboard:` embutido copia em silêncio).
function M.copy_value(value: any): ()
    copy(tostring(value or ""))
    toast {
        message = i18n.tr("Copiado para a área de transferência"),
        kind = "success",
    }
end

return M
