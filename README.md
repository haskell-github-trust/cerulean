# cerulean

Haskell clients for the [Azure Resource Manager](https://learn.microsoft.com/rest/api/azure/)
REST API, generated from the
[azure-rest-api-specs](https://github.com/Azure/azure-rest-api-specs) OpenAPI
descriptions with [openapi-generator](https://openapi-generator.tech)
(`haskell-http-client`). Only a subset of operations is generated per service
(see `schema/refresh.sh`).

# Packages

All packages are versioned in lockstep; clients depend on `cerulean-core` at the
same version.

| Package | Module | Contents |
|---|---|---|
| `cerulean-core` | `Cerulean.Core` | Request/config types, MIME types, logging shared by all clients |
| `cerulean-compute` | `Cerulean.Compute` | Azure Compute (virtual machines) |
| `cerulean-containerservice` | `Cerulean.ContainerService` | Azure Kubernetes Service |
| `cerulean-sql` | `Cerulean.Sql` | Azure SQL servers |
| `cerulean-storage` | `Cerulean.Storage` | Storage accounts |
| `cerulean-containerapps` | `Cerulean.ContainerApps` | Container Apps |
| `cerulean-servicebus` | `Cerulean.ServiceBus` | Service Bus namespaces |

# Regenerating

Sources under `cerulean-*/lib` and `schema/*.json` are generated, do not edit
them. Requires `java`, `jq` and `curl`.

```sh
just gen                      # all services
schema/refresh.sh compute     # one service
```

The generator version and the specs commit are pinned in `schema/refresh.sh`;
the `schema-refresh` workflow bumps the specs commit and opens a pull request.
To add a service, add a row to the `services` table in that script and the
package to the `stack*.yaml` files.

# Running tests

Make sure your build passes using [Stack](https://docs.haskellstack.org/en/stable/),
`stack build` (also with `--stack-yaml stack-lts-22.yaml` / `stack-lts-23.yaml`).

# Contributing

This repository uses [Conventional
Commits](https://www.conventionalcommits.org/en/v1.0.0/) to generate versions
with [Semantic Release](https://github.com/semantic-release/semantic-release),
so make sure your commits are compliant. Pull requests are rebased, not
squashed, so make sure your commits make sense as well. Releases bump every
package to the same version (`scripts/bump-version.sh`); `just candidate` and
`just release` upload them to Hackage.

It is preferable that you format hand-written code using
[fourmolu](https://github.com/fourmolu/fourmolu), a configuration is available
at the root of the repository.
