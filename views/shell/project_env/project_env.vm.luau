--!strict
-- project_env.vm.luau — os botões da tela; a lógica está nos handlers.

local Protocol = require("../../scripts/types/protocol")
local Stores = require("../../scripts/infra/screen_stores")
local H = {}

local function secrets()
    return require("../../scripts/handlers/projects/secrets")
end

local Mod = require("../../scripts/handlers/projects/secrets")
local Projects = require("../../scripts/handlers/projects/projects")
local Revision = require("../../scripts/infra/revision")
local Helpers = require("../../scripts/support/helpers")
local State = require("../../scripts/infra/state")

function H.project_env_to_secret(key: string): ()
    local confirmed = confirm {
        title = i18n.tr("Mover para secret?"),
        message = i18n.tr('O valor de "') .. key .. i18n.tr(
            '" passa a ser guardado cifrado.'
        ),
        confirm_label = i18n.tr("Mover para secret"),
    }
    if not confirmed then
        return
    end
    Mod.project_move(
        "EnvToSecret",
        key,
        nil,
        i18n.tr("Variável movida para secret: ")
    )
end

function H.project_env_to_service(key: string): ()
    local service_id = Mod.target_service()
    if service_id == nil then
        return
    end
    local confirmed = confirm {
        title = i18n.tr("Mover para o serviço?"),
        message = i18n.tr('A variável "')
            .. key
            .. i18n.tr(
                '" vai para o serviço escolhido; os outros serviços e jobs '
                    .. "deixam de herdá-la."
            ),
        confirm_label = i18n.tr("Mover para o serviço"),
    }
    if not confirmed then
        return
    end
    Mod.project_move(
        "EnvProjectToService",
        key,
        service_id,
        i18n.tr("Variável movida para o serviço: ")
    )
end

-- Reordena vars/comments a partir de uma ordem de keys (vars + linhas
-- `__c<idx>`): cada comentário reancora na primeira var real que o segue.
function H.reorder_project_env(
    vars: { Protocol.EnvVar },
    comments: { Protocol.EnvComment },
    keys: { string }
): ({ Protocol.EnvVar }, { Protocol.EnvComment })
    local var_keys = {}
    local by_key = {}
    for _, variable in ipairs(vars) do
        var_keys[variable.key] = true
        by_key[variable.key] = variable
    end
    local seen = {}
    local new_vars = json.array {}
    local new_comments = json.array {}
    for key_position, key in ipairs(keys) do
        local comment_index_text = key:match("^__c(%d+)$")
        if comment_index_text then
            -- __c é 0-based
            local comment_index = (tonumber(comment_index_text) or 0) + 1
            local comment = comments[comment_index]
            if comment then
                seen[comment_index] = true
                local anchor = nil
                for key_index = key_position + 1, #keys do
                    if var_keys[keys[key_index]] then
                        anchor = keys[key_index]
                        break
                    end
                end
                table.insert(
                    new_comments,
                    { text = comment.text, before_key = anchor }
                )
            end
        elseif by_key[key] then
            table.insert(new_vars, by_key[key])
            by_key[key] = nil
        end
    end
    for _, variable in ipairs(vars) do
        if by_key[variable.key] then
            table.insert(new_vars, variable)
        end
    end
    for index, comment in ipairs(comments) do
        if not seen[index] then
            table.insert(new_comments, comment)
        end
    end
    return new_vars, new_comments
end

function H.project_env_delete(key: string): ()
    local confirmed = confirm {
        title = i18n.tr("Remover variável?"),
        message = i18n.tr('A variável "')
            .. key
            .. i18n.tr(
                '" será removida do projeto; os serviços e jobs deixam de '
                    .. "herdá-la."
            ),
        confirm_label = i18n.tr("Remover"),
        destructive = true,
    }
    if not confirmed then
        return
    end
    Projects.with_project_env(
        function(project_env_record: Projects.ProjectEnvRecord): ()
            local kept = json.array {}
            for _, env_var in ipairs(project_env_record.env_vars) do
                if env_var.key ~= key then
                    table.insert(kept, env_var)
                end
            end
            project_env_record.env_vars = kept
            local new_env_comments = json.array {}
            for _, env_comment in ipairs(project_env_record.env_comments) do
                if env_comment.before_key ~= key then
                    table.insert(new_env_comments, env_comment)
                end
            end
            project_env_record.env_comments = new_env_comments
        end
    )
end

function H.project_env_reorder(reorder_json: string?): ()
    if not reorder_json then
        return
    end
    local json_decode_ok, keys = pcall(json.decode, reorder_json)
    if not json_decode_ok or type(keys) ~= "table" then
        return
    end
    Projects.with_project_env(
        function(project_env_record: Projects.ProjectEnvRecord): ()
            local reordered_vars, reordered_comments = H.reorder_project_env(
                project_env_record.env_vars,
                project_env_record.env_comments,
                keys
            )
            project_env_record.env_vars = reordered_vars
            project_env_record.env_comments = reordered_comments
        end
    )
end

function H.project_env_text_toggle(): ()
    Revision.bump()
    Stores.project_env.set {
        project_env_text_open = not (Helpers.is_true(
            Stores.project_env.project_env_text_open
        )),
    }
end

function H.save_dotenv(): ()
    local project_id = Stores.selection_project.selected_project_id or ""
    local name = "projeto"
    for _, project in ipairs(State.snap and State.snap.projects or {}) do
        if project.id == project_id then
            name = project.name
        end
    end
    require("../../scripts/infra/download").save_dotenv(
        name,
        Stores.project_env.project_env_text or ""
    )
end

function H.project_env_export(): ()
    -- Abre o editor .env já preenchido (o texto vem do snapshot em
    -- project_env_text).
    Revision.bump()
    Stores.project_env.set { project_env_text_open = true }
end

return {
    store = Stores.of(
        Stores.job_env_panel_shared,
        Stores.project_env,
        Stores.project_env_shared,
        Stores.selection_project
    ),
    state = {},
    commands = {
        project_env_delete = function(_vm: ShellProjectEnvVm, arg: string)
            H.project_env_delete(arg)
        end,
        project_env_reorder = function(
            _vm: ShellProjectEnvVm,
            keys_json: string?
        )
            H.project_env_reorder(keys_json)
        end,
        project_env_text_toggle = function(_vm: ShellProjectEnvVm)
            H.project_env_text_toggle()
        end,
        save_dotenv = function(_vm: ShellProjectEnvVm)
            H.save_dotenv()
        end,
        project_env_export = function(_vm: ShellProjectEnvVm)
            H.project_env_export()
        end,
        project_env_to_secret = function(_vm: ShellProjectEnvVm, arg: string)
            H.project_env_to_secret(arg)
        end,
        project_secret_to_env = function(_vm: ShellProjectEnvVm, arg: string)
            secrets().project_secret_to_env(arg)
        end,
        project_env_to_service = function(_vm: ShellProjectEnvVm, arg: string)
            H.project_env_to_service(arg)
        end,
    },
}
