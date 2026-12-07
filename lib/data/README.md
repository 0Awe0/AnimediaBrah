# Data layer

Implementations of the domain contracts: local database, HTTP clients, file
storage, and repository adapters.

- `local/` — Drift tables, DAOs, and migrations (phase 2)
- `remote/` — Dio clients, page fetching, stream probing
- `repositories/` — concrete implementations of `domain/repositories`
- `extractors/` — adapter that runs the extractor plugins in `packages/extractors`

Rules: no Flutter widget imports, no UI state here. The data layer may depend on
the domain layer, never the other way around.
