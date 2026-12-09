--!strict
--!nolint FunctionUnused
-- handlers/services/detail/registry_picker.luau — select de repositório/tag do registry embutido.
-- Parte de handlers/services/services.luau (a fachada); as funções ficam em `M`
-- (detail/hub.luau), a tabela única que os consumidores e os testes enxergam.

local Common = require("common")
local State = require("../../../infra/state")
local Helpers = require("../../../support/helpers")
local format = require("../../../presentation/format")
local split_registry_image = Common.split_registry_image
local with_spec = require("spec_mutation").with_spec
local M = require("hub")

-- Imagem montada a partir da seleção; sempre pelo loopback do registry
-- embutido (o mesmo endereço que o deploy reconhece sem depender de DNS/ACME).
local function registry_image(repo: string, tag: string): string
    local trimmed_repo = Helpers.trim(repo)
    local trimmed_tag = Helpers.trim(tag)
    if trimmed_repo == "" or trimmed_tag == "" then
        return ""
    end
    local host = ctx.registry_loopback or "127.0.0.1:5100"
    return host .. "/" .. trimmed_repo .. ":" .. trimmed_tag
end

local function registry_picker_fetch_tags(repo: string): ()
    ctx.registry_picker_tags = json.array({})
    local api = State.api
    if not api or repo == "" then
        return
    end
    ctx.registry_picker_busy = true
    ctx.registry_picker_message = i18n.tr("carregando tags…")
    local ok, response = api:rpc_checked { RegistryTagList = { repo = repo } }
    ctx.registry_picker_busy = false
    if ok and response.RegistryTags then
        ctx.registry_picker_tags = format.registry_tags(response.RegistryTags)
        ctx.registry_picker_message = ""
    else
        ctx.registry_picker_message = i18n.tr("erro: ") .. tostring(response)
    end
end

-- Chamada quando o serviço abre: tags do repositório da imagem atual.
function M.registry_picker_load(image: string): ()
    local repo, tag = split_registry_image(image)
    ctx.registry_picker_message = ""
    ctx.registry_picker_image = registry_image(repo, tag)
    registry_picker_fetch_tags(repo)
end

function M.registry_repo_picked(repo: string): ()
    ctx.registry_picker_image = ""
    registry_picker_fetch_tags(repo)
end

function M.registry_tag_picked(repo: string, tag: string): ()
    ctx.registry_picker_image = registry_image(repo, tag)
end

function M.save_general(form: any): ()
    -- Formulário que não carregou ESTE serviço não grava: salvaria vazio por
    -- cima da origem dele.
    if form.loaded_id ~= ctx.selected_service then
        return
    end
    with_spec(function(spec: any): ()
        local port = tonumber(Helpers.trim(form.service_port))
        if port then
            spec.port = math.floor(port)
        end
        local function non_empty_or_default(
            raw_value: any,
            fallback: string
        ): string
            local trimmed = Helpers.trim(raw_value)
            if trimmed == "" then
                return fallback
            else
                return trimmed
            end
        end
        local function non_empty_or_nil(raw_value: any): string?
            local trimmed = Helpers.trim(raw_value)
            if trimmed == "" then
                return nil
            else
                return trimmed
            end
        end
        local repo = Helpers.trim(form.repo_url)
        local watch = json.array {}
        local watch_paths = form.watch_paths or ""
        for part in string.gmatch(watch_paths, "[^,]+") do
            local trimmed_part = Helpers.trim(part)
            if trimmed_part ~= "" then
                table.insert(watch, trimmed_part)
            end
        end
        local git = {
            Git = {
                url = repo,
                branch = non_empty_or_default(form.git_branch, "main"),
                root_path = non_empty_or_default(form.build_path, "."),
                watch_paths = watch,
                submodules = Helpers.is_true(form.submodules),
                dockerfile_path = non_empty_or_default(
                    form.dockerfile,
                    "Dockerfile"
                ),
                build_context = non_empty_or_default(form.context_path, "."),
                build_stage = non_empty_or_nil(form.build_stage),
                credentials = non_empty_or_nil(form.git_secret),
                username = non_empty_or_nil(form.git_user),
                provider_id = non_empty_or_nil(form.git_account),
            },
        }
        if spec.source.Compose then
            -- inalterado
        elseif ctx.provider_tab == "registry" then
            local image = registry_image(form.image_repo, form.image_tag)
            if image ~= "" then
                spec.source = { Registry = { image = image } }
            end
        elseif spec.source.Git or Helpers.looks_like_git_url(repo) then
            spec.source = git
        else
            spec.source = { Registry = { image = repo } }
        end
    end)
end

-- Cancela o envio do zip em andamento (botão "Cancelar" da aba Zip). O
-- controlador só existe enquanto `archive_upload` roda.
local archive_upload_abort: any = nil

function M.archive_upload_cancel(): ()
    if archive_upload_abort then
        archive_upload_abort:abort()
    end
end

function M.upload_zip(archive_path: string): ()
    local api = State.api
    local service_id = ctx.selected_service or ""
    local path = Helpers.trim(archive_path)
    if not api or service_id == "" then
        return
    end
    if path == "" then
        ctx.service_action_message = i18n.tr("informe o caminho do zip")
        return
    end

    -- O motor lê o zip do disco ao enviar (`body_file`): nada de ler o arquivo
    -- inteiro para o Lua nem de base64. O progresso alimenta a barra da aba.
    local filename = path:match("([^/\\]+)$") or "archive.zip"
    archive_upload_abort = abort_controller()
    ctx.archive_upload_percent = 0
    ctx.archive_upload_active = true
    ctx.service_action_message = i18n.tr("enviando zip…")
    local upload_archive_ok, upload_archive_response =
        api:upload_archive(service_id, filename, path, {
            signal = archive_upload_abort,
            on_progress = function(progress: any): ()
                local percent = (progress.fraction or 0) * 100
                ctx.archive_upload_percent = percent
                ctx.service_action_message =
                    `enviando zip… {math.floor(percent)}%`
            end,
        })
    archive_upload_abort = nil
    ctx.archive_upload_active = false

    if upload_archive_ok and upload_archive_response.Service then
        ctx.service_action_message = i18n.tr("zip enviado")
        toast { message = tostring(i18n.tr("Zip enviado")), kind = "success" }
        M.fetch_service_detail(service_id)
    elseif upload_archive_response == "cancelado" then
        ctx.service_action_message = i18n.tr("envio cancelado")
    else
        ctx.service_action_message = i18n.tr("erro: ")
            .. tostring(upload_archive_response)
        toast { message = tostring(upload_archive_response), kind = "error" }
    end
end

return M
