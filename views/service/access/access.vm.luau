--!strict
-- access.vm.luau — os botões de acesso à infra; a lógica está nos handlers.

local function infra(): any
    return require("../../scripts/handlers/platform/infra")
end

return {
    state = {},
    commands = {
        infra_release = function(_vm, arg: any)
            infra().release(arg)
        end,
        infra_remove = function(_vm, arg: any)
            infra().remove(arg)
        end,
        infra_revoke = function(_vm, arg: any)
            infra().revoke(arg)
        end,
    },
}
