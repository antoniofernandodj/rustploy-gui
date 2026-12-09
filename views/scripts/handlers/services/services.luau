--!strict
--!nolint FunctionUnused
-- handlers/services/services.luau — detalhe do serviço (service.component.gv): a fachada.
-- O código vive em detail/ (um módulo por aba/assunto); aqui só se carrega tudo, na ordem de
-- sempre, e se devolve a tabela `M` (detail/hub.luau). `fetch_service_detail` continua
-- exportada para handlers/shell/stream.luau reusar no desfecho de um deploy.

require("detail/rename")
require("detail/detail")
require("detail/shared_database")
require("detail/migration")
require("detail/links")
require("detail/registry_picker")
require("detail/data")
require("detail/environment")
require("detail/deployments")
require("detail/mounted_volumes")
require("detail/releases")
require("detail/webhook")
require("detail/lifecycle")
require("detail/gitea_picker")
require("detail/execution_logs")
require("detail/copy")

return require("detail/hub")
