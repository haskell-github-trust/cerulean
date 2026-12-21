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
