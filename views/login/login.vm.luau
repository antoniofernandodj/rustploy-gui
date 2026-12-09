--!strict
local Connection = require("../scripts/handlers/shell/connection")

local function language(): any
    return require("../scripts/handlers/settings/language")
end

local function settings(): any
    return require("../scripts/handlers/settings/settings")
end

return {
    state = { token = "", server_choice = "" },
    -- O app também escreve o token (servidor lembrado, "esquecer"): quando
    -- isso acontece o contador `seed` sobe e o campo é semeado de novo.
    reset_on = { "seed" },
    init = function(vm)
        vm.token = ctx.access_key or ""
        vm.server_choice = ctx.saved_server_choice or ""
    end,
    commands = {
        language_select_english = function(_vm)
            language().language_select_english()
        end,
        language_select_portuguese = function(_vm)
            language().language_select_portuguese()
        end,
        update_app_cancel = function(_vm)
            settings().update_app_cancel()
        end,
        update_app_apply = function(_vm)
            settings().update_app_apply()
        end,
        type_token = function(vm, value: string)
            vm.token = value
            Connection.set_token(value)
            vm.server_choice = ctx.saved_server_choice or ""
        end,
        forget = function(vm)
            Connection.forget()
            vm.token = ctx.access_key or ""
            vm.server_choice = ctx.saved_server_choice or ""
        end,
        submit = function(vm)
            Connection.connect_with(vm.token)
        end,
    },
}
