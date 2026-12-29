--!strict
-- email_templates.vm.luau — os modelos de e-mail: assunto e corpo em texto
-- com `{{variavel}}`. A prévia usa um lembrete de exemplo.

local Protocol = require("../../../scripts/types/protocol")
local Helpers = require("../../../scripts/support/helpers")
local Notifications =
    require("../../../scripts/handlers/notifications/notifications")
local Texts = require("../../../scripts/presentation/notifications")

type Vm = HomeSettingsEmailTemplatesVm

local H = {}

function H.draft(vm: Vm): Protocol.NotificationTemplate
    return {
        id = vm.template_id,
        name = Helpers.trim(vm.template_name),
        subject = Helpers.trim(vm.subject),
        body = vm.content,
    }
end

-- Cada variável própria aparece na prévia com o próprio nome.
function H.sample(
    template: Protocol.NotificationTemplate
): Protocol.ReminderInput
    local variables: { [string]: string } = {}
    local has_variables = false
    for _, name in ipairs(Texts.template_variables(template)) do
        variables[name] = "[" .. name .. "]"
        has_variables = true
    end
    local day = date.add(date.today(), { days = 30 }) or date.today()
    return {
        title = i18n.tr("Renovar a VPS"),
        description = i18n.tr("Pagar pelo painel do provedor."),
        due_at = Texts.timestamp(day, "09:00") or "",
        advances = json.array { { amount = 0, unit = "hours" } },
        variables = if has_variables then variables else nil,
    }
end

return {
    state = {
        is_editing = false,
        template_id = "",
        template_name = "",
        subject = "",
        content = "",
        preview_subject = "",
        preview_text = "",
    },
    queries = {
        templates = {
            run = function(
                _vm: Vm,
                signal: AbortController
            ): { Protocol.NotificationTemplate }
                local response, problem =
                    Notifications.fetch("NotificationTemplateList", signal)
                if not response then
                    error(problem or "", 0)
                end
                return json.array(response.NotificationTemplates or {})
            end,
        },
    },
    commands = {
        create = function(vm: Vm)
            vm.template_id = ""
            vm.template_name = ""
            vm.subject = "{{title}}: {{days_left_text}}"
            vm.content = "{{description}}"
            vm.preview_subject = ""
            vm.is_editing = true
        end,
        edit = function(vm: Vm, id: string)
            for _, row in ipairs(vm.templates.data or {}) do
                if row.id == id then
                    vm.template_id = id
                    vm.template_name = row.name
                    vm.subject = row.subject
                    vm.content = row.body
                    vm.preview_subject = ""
                    vm.is_editing = true
                end
            end
        end,
        cancel = function(vm: Vm)
            vm.is_editing = false
        end,
        preview = function(vm: Vm)
            local template = H.draft(vm)
            if template.name == "" then
                template.name = "…"
            end
            local response, problem = Notifications.fetch {
                ReminderPreview = {
                    reminder = H.sample(template),
                    template = template,
                },
            }
            local shown = response and response.ReminderPreview
            if not shown then
                toast { message = problem or "", kind = "error" }
                return
            end
            vm.preview_subject = shown.subject
            vm.preview_text = shown.text
        end,
        save = function(vm: Vm)
            if
                Notifications.change(
                    { NotificationTemplateSave = { template = H.draft(vm) } },
                    i18n.tr("Modelo salvo")
                )
            then
                vm.is_editing = false
                vm:reload("templates")
            end
        end,
        remove = function(vm: Vm, id: string, name: string)
            if
                confirm {
                    title = i18n.tr("Remover o modelo?"),
                    message = name,
                    confirm_label = i18n.tr("Remover"),
                    destructive = true,
                }
                and Notifications.change(
                    { NotificationTemplateDelete = { id = id } },
                    i18n.tr("Modelo removido")
                )
            then
                vm:reload("templates")
            end
        end,
    },
}
