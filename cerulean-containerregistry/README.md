# cerulean

Haskell clients for the [Azure Resource Manager](https://learn.microsoft.com/rest/api/azure/)
REST API, generated from the
[azure-rest-api-specs](https://github.com/Azure/azure-rest-api-specs) OpenAPI
descriptions with [openapi-generator](https://openapi-generator.tech)
(`haskell-http-client`). Every operation of the selected spec files is generated per service
(see `schema/refresh.sh`).

# Packages

All packages are versioned in lockstep; clients depend on `cerulean-core` at the
same version.

| Package | Module | Contents |
|---|---|---|
| `cerulean-core` | `Cerulean.Core` | Request/config types, MIME types, logging shared by all clients |
| `cerulean-compute` | `Cerulean.Compute` | Azure Compute (VMs, scale sets, images, availability sets, disks, snapshots) |
| `cerulean-containerservice` | `Cerulean.ContainerService` | Azure Kubernetes Service |
| `cerulean-sql` | `Cerulean.Sql` | Azure SQL servers |
| `cerulean-storage` | `Cerulean.Storage` | Storage accounts, blob containers, file shares, queues |
| `cerulean-containerapps` | `Cerulean.ContainerApps` | Container Apps |
| `cerulean-servicebus` | `Cerulean.ServiceBus` | Service Bus namespaces |
| `cerulean-network` | `Cerulean.Network` | Virtual networks, subnets, NSGs, public IPs, NICs, load balancers, NAT gateways, private endpoints, route tables |
| `cerulean-resources` | `Cerulean.Resources` | Resource groups, generic resources, tags, deployments |
| `cerulean-keyvault` | `Cerulean.KeyVault` | Key vaults, secrets and keys (management plane) |
| `cerulean-containerregistry` | `Cerulean.ContainerRegistry` | Container registries, replications, webhooks, tokens, scope maps |
| `cerulean-authorization` | `Cerulean.Authorization` | Role assignments and definitions |
| `cerulean-msi` | `Cerulean.Msi` | User-assigned identities, federated identity credentials |
