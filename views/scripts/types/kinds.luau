--!strict
-- types/kinds.luau — os valores fixos que as telas e os scripts dividem. Só
-- tipos.

-- De quem é uma variável ou um secret.
export type EnvScope = "project" | "service" | "job"
export type Frequency = "interval" | "daily" | "weekly"
export type GitSyncMode = "off" | "commit" | "sync"
-- "—": o serviço ainda não tem origem.
export type SourceKind = "Registry" | "Git" | "Zip" | "Compose" | "—"

return nil
