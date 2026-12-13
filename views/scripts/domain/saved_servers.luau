--!strict
-- domain/saved_servers.luau — Model dos servidores lembrados no login: a lista
-- de `{url, token}` guardada no `storage` do glacier
-- (`~/.local/share/rustploy/.glacier-storage/app.json`). Não toca em store:
-- quem mostra é o ViewModel do login.
--
-- O login é UM campo, o token de conexão (endereço + token, ver
-- access_key.luau). O armazenamento continua `{url, token}` (o token de
-- conexão é montado na hora de mostrar), então servidores salvos antes do
-- login por token não se perdem. A igualdade é por `host:porta`, não pela URL:
-- o token de conexão não tem esquema, então `http://h:1` e `https://h:1` são o
-- mesmo servidor.

local AccessKey = require("./access_key")

export type Saved = { url: string, token: string }

local M = {}

local function stored(): { Saved }
    local list = storage.get("saved_servers")
    return if type(list) == "table" then list :: { Saved } else {}
end

--- O token de conexão de um item salvo.
local function key_of(item: Saved): string
    return AccessKey.encode(item.url, item.token)
end

--- O mais usado por último (topo da lista): o que o login pré-preenche.
function M.latest_key(): string
    local list = stored()
    return if list[1] then key_of(list[1]) else ""
end

--- `{label, value}` para o `<select>`: o rótulo é o `host:porta` (para ver
--- aonde vai conectar) e o valor é o token de conexão, que vai para o campo ao
--- escolher. Texto JSON, que é o que o `select(::options = …)` lê.
function M.options_json(): string
    local options = json.array {}
    for _, item in ipairs(stored()) do
        table.insert(
            options,
            { label = AccessKey.address_of(item.url), value = key_of(item) }
        )
    end
    return json.encode(options)
end

--- O item do select que corresponde ao token digitado ("" se não é nenhum).
function M.choice_for(access_key: string): string
    for _, item in ipairs(stored()) do
        if key_of(item) == access_key then
            return access_key
        end
    end
    return ""
end

--- O esquema (`https`/`http`) com que um `host:porta` já foi salvo, ou nil.
function M.scheme_for(address: string): string?
    for _, item in ipairs(stored()) do
        if AccessKey.address_of(item.url) == address then
            return string.lower(
                string.match(item.url, "^(%a[%w+.-]*)://") or "https"
            )
        end
    end
    return nil
end

--- Salva/atualiza um par e o move para o topo.
function M.remember(url: string, token: string): ()
    local address = AccessKey.address_of(url)
    local list = stored()
    for index = #list, 1, -1 do
        if AccessKey.address_of(list[index].url) == address then
            table.remove(list, index)
        end
    end
    table.insert(list, 1, { url = url, token = token })
    storage.set("saved_servers", list)
end

--- Remove o servidor do token dado. Casa pelo token inteiro e, se ele
--- decodificar, também pelo `host:porta` — um par salvo sem token (daemon sem
--- `[api].token`) gera `host:porta::`, que antes não decodificava e por isso
--- nunca era esquecido.
function M.forget(access_key: string): ()
    local decoded = AccessKey.decode(access_key)
    local address = if decoded then decoded.address else nil
    local list = stored()
    for index = #list, 1, -1 do
        local item = list[index]
        if
            key_of(item) == access_key
            or AccessKey.address_of(item.url) == address
        then
            table.remove(list, index)
        end
    end
    storage.set("saved_servers", list)
end

return M
