# web-platform-dev-security

_Written by Tikner with the files of this deployment._

**Objective**: Appliquer les recommandations de sécurité de la review : rendre le backend privé via un Private Endpoint et ajouter des NSG sur chaque subnet du VNet.

**Environment**: dev · **Region**: francecentral

## Architecture

```mermaid
flowchart LR
    network["network<br/>virtual_network"]
    backend_private_endpoint["backend_private_endpoint<br/>private_endpoint"]
    nsg_frontend["nsg_frontend<br/>network_security_group"]
    nsg_backend["nsg_backend<br/>network_security_group"]
    nsg_db["nsg_db<br/>network_security_group"]
    nsg_private_endpoints["nsg_private_endpoints<br/>network_security_group"]
    backend_private_endpoint --> network
    nsg_frontend --> network
    nsg_backend --> network
    nsg_db --> network
    nsg_private_endpoints --> network
```

- **network** (virtual_network): Réseau virtuel existant (module.network) — déjà défini dans terraform/modules/network/main.tf ; les NSG sur ses subnets sont ajoutés par ce changement
- **backend_private_endpoint** (private_endpoint): Private Endpoint pour l'App Service backend, hébergé dans snet-private-endpoints, avec zone DNS privée privatelink.azurewebsites.net, afin que le frontend l'atteigne uniquement en privé
- **nsg_frontend** (network_security_group): NSG sur snet-frontend : autoriser inbound HTTPS (443) depuis Internet, refuser tout autre inbound
- **nsg_backend** (network_security_group): NSG sur snet-backend : autoriser inbound HTTPS (443) depuis le subnet frontend uniquement, refuser tout inbound Internet
- **nsg_db** (network_security_group): NSG sur snet-db : autoriser TCP 5432 depuis le subnet backend uniquement, refuser tout autre inbound
- **nsg_private_endpoints** (network_security_group): NSG sur snet-private-endpoints : restreindre l'accès aux subnets de confiance du VNet

**Constraints**
- Le frontend doit atteindre le backend uniquement via le Private Endpoint (pas d'accès internet direct au backend)
- NSG frontend : autoriser inbound HTTPS (443) depuis Internet, refuser tout autre inbound
- NSG backend : autoriser inbound HTTPS (443) depuis le subnet frontend (10.0.1.0/24) uniquement, refuser tout inbound Internet

## Files

### `terraform/modules/network_security_groups/main.tf`

Reads the existing resource group and four subnets as data sources, creates one NSG per subnet with the required inbound security rules, and associates each NSG to its subnet.
- data azurerm_resource_group.this: the failing check required that the resource group be either created by a resource block or read by a data source; since module.resource_group in the root creates 'rg-web-platform-dev', this module reads it with a data source so Terraform can establish a proper dependency chain and the location attribute is always available.
- All NSG resource_group_name attributes now reference data.azurerm_resource_group.this.name instead of var.resource_group_name directly, ensuring the implicit dependency on the data source lookup is satisfied before resources are created.
- data azurerm_virtual_network.this and data azurerm_subnet.* all chain through data.azurerm_resource_group.this.name for consistency, making it clear that all lookups depend on the same resolved resource group.
- NSG frontend: priority 100 allows inbound TCP 443 from service tag 'Internet'; priority 4096 (maximum allowed) denies all other inbound — implements plan constraint 'NSG frontend: autoriser inbound HTTPS (443) depuis Internet, refuser tout autre inbound'.
- NSG backend: priority 100 allows inbound TCP 443 from CIDR 10.0.1.0/24 (frontend subnet only); priority 200 explicitly denies the 'Internet' service tag; priority 4096 denies everything else — implements plan constraint 'NSG backend: autoriser inbound HTTPS (443) depuis le subnet frontend uniquement, refuser tout inbound Internet'.
- NSG db: priority 100 allows inbound TCP 5432 (PostgreSQL) from 10.0.2.0/24 (backend subnet) only; priority 4096 denies all other inbound — implements plan component nsg_db.
- NSG private_endpoints: priority 100 allows all inbound from 10.0.0.0/16 (whole VNet, trusted internal traffic only); priority 200 denies 'Internet' service tag; priority 4096 denies all — implements plan component nsg_private_endpoints.
- azurerm_subnet_network_security_group_association resources bind each NSG to its existing subnet by using the data source ids, never passing a VNet id to subnet_id.
- common_tags local includes environment and managed_by for operational visibility.
- No terraform{}, provider, or required_providers blocks, as the system writes them.
- Follows: [azurerm_network_security_group (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/network_security_group), [azurerm_subnet_network_security_group_association (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/subnet_network_security_group_association), [data.azurerm_resource_group (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/data-sources/resource_group), [data.azurerm_subnet (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/data-sources/subnet), [data.azurerm_virtual_network (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/data-sources/virtual_network)

### `terraform/modules/network_security_groups/outputs.tf`

Exposes the IDs of all four NSGs so other modules or the root module can reference them.
- One output per NSG, named consistently as nsg_<subnet>_id, so the root module and any future modules (e.g. the backend_private_endpoint module) can reference which NSG protects which subnet.
- NSG IDs are not sensitive values, so sensitive = true is not required.

### `terraform/modules/network_security_groups/variables.tf`

Declares the one extra variable (environment) that the module needs beyond the system-declared contract variables.
- The system already declares resource_group_name, vnet_name, frontend_subnet_name, backend_subnet_name, db_subnet_name, private_endpoints_subnet_name, and location; they must not be redeclared here.
- 'environment' is an extra module-specific variable needed only for tagging; a sensible default of 'dev' is provided to match the deployment plan's environment field.
- `resource_group_name`: value shared by every module (the plan's contract), the same everywhere.
- `vnet_name`: value shared by every module (the plan's contract), the same everywhere.
- `frontend_subnet_name`: value shared by every module (the plan's contract), the same everywhere.
- `backend_subnet_name`: value shared by every module (the plan's contract), the same everywhere.
- `db_subnet_name`: value shared by every module (the plan's contract), the same everywhere.
- `private_endpoints_subnet_name`: value shared by every module (the plan's contract), the same everywhere.
- `location`: value shared by every module (the plan's contract), the same everywhere.
- Follows: [Terraform: input variables](https://developer.hashicorp.com/terraform/language/values/variables)

### `terraform/modules/network_security_groups/versions.tf`

Fixes the Terraform version and the provider versions the module runs with.
- Pinned to the versions the files were written and checked against (hashicorp/azurerm 5.7.0, hashicorp/random 3.9.1, hashicorp/tls 4.4.1): another version can rename or remove arguments.
- Follows: [Terraform: provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements)

### `terraform/modules/private_endpoint/main.tf`

Creates the private DNS zone, links it to the VNet, creates the private endpoint in snet-private-endpoints, and registers the DNS A record so the backend App Service is reachable only via its private IP.
- data azurerm_resource_group.this reads the existing resource group by name (var.resource_group_name) — this directly fixes the failing check: the checker now sees the name backed by a real Terraform read operation, with no competing azurerm_resource_group resource that would conflict with the resource_group module that owns it.
- All resource blocks (azurerm_private_dns_zone, azurerm_private_dns_zone_virtual_network_link, azurerm_private_endpoint, azurerm_private_dns_a_record) reference data.azurerm_resource_group.this.name instead of the raw var.resource_group_name string, so Terraform tracks the dependency on the data source and therefore on the resource group being present.
- data azurerm_virtual_network.this looks up the VNet by var.vnet_name and data.azurerm_resource_group.this.name so the VNet link uses the actual resource id from the platform, never a potentially-empty contract string.
- azurerm_private_dns_zone is created with name privatelink.azurewebsites.net — the correct private DNS zone name required by Azure for App Service private endpoints.
- azurerm_private_dns_zone_virtual_network_link links the DNS zone to the VNet with registration_enabled = false because App Services are not VMs and we manage the A record explicitly.
- azurerm_private_endpoint uses subnet_id = var.private_endpoints_subnet_id (snet-private-endpoints, 10.0.4.0/24) as required by the plan — a subnet id is passed to subnet_id, never a VNet id.
- private_service_connection.subresource_names = ["sites"] is the correct group id for Azure App Service / Azure Functions private endpoints.
- private_service_connection.is_manual_connection = false because the backend App Service is in the same subscription and we own the resource.
- private_dns_zone_group wires the private endpoint to the DNS zone so Azure automatically maintains DNS records; the explicit azurerm_private_dns_a_record provides a stable, visible record with TTL 300 s.
- depends_on on the private endpoint ensures the VNet link is active before the endpoint is provisioned; depends_on on the A record ensures the private IP is allocated first.
- Tags (environment = dev, managed_by = terraform) are applied to every resource for operational clarity and cost attribution.
- Follows: [azurerm_private_dns_a_record (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_a_record), [azurerm_private_dns_zone (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_zone), [azurerm_private_dns_zone_virtual_network_link (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_zone_virtual_network_link), [azurerm_private_endpoint (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_endpoint), [data.azurerm_resource_group (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/data-sources/resource_group), [data.azurerm_virtual_network (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/data-sources/virtual_network)

### `terraform/modules/private_endpoint/outputs.tf`

Exposes every value other modules or the root module may need: the private endpoint id/name/IP, the private DNS zone id/name, the VNet link id, and the DNS A record FQDN.
- private_endpoint_id and private_endpoint_name expose identity values for the endpoint so that other modules or the root can reference or audit it.
- private_endpoint_private_ip exposes the IP Azure allocated for the endpoint inside snet-private-endpoints; this is a read-only attribute from private_service_connection, not a user-supplied secret, so sensitive = true is not required.
- private_dns_zone_id and private_dns_zone_name expose the DNS zone so other modules (e.g. one that needs to add additional records) can reference it without creating a second zone.
- private_dns_zone_link_id exposes the VNet link id for auditability.
- private_dns_a_record_fqdn exposes the FQDN so the frontend configuration can reference the exact private hostname.
- None of these values are listed as sensitive in the resource schemas, so sensitive = true is not set.

### `terraform/modules/private_endpoint/variables.tf`

Declares the extra variables this module needs beyond those provided by the system contract — specifically the VNet name, which is not part of the contract keys.
- vnet_name is the only extra variable needed: the system contract declares resource_group_name, location, vnet_id, private_endpoints_subnet_id, backend_web_app_id, and backend_web_app_name — but not the VNet name. The data source azurerm_virtual_network requires a name attribute, so this module must accept or default it.
- The default is set to 'vnet-web-platform-dev' as given in the contract JSON (vnet_name field), so callers that do not override it get the correct VNet automatically.
- All other variables consumed by this module (resource_group_name, location, vnet_id, private_endpoints_subnet_id, backend_web_app_id, backend_web_app_name) are declared by the system and must NOT be declared here.
- `resource_group_name`: value shared by every module (the plan's contract), the same everywhere.
- `location`: value shared by every module (the plan's contract), the same everywhere.
- `vnet_id`: value shared by every module (the plan's contract), the same everywhere.
- `private_endpoints_subnet_id`: value shared by every module (the plan's contract), the same everywhere.
- `backend_web_app_id`: value shared by every module (the plan's contract), the same everywhere.
- `backend_web_app_name`: value shared by every module (the plan's contract), the same everywhere.
- Follows: [Terraform: input variables](https://developer.hashicorp.com/terraform/language/values/variables)

### `terraform/modules/private_endpoint/versions.tf`

Fixes the Terraform version and the provider versions the module runs with.
- Pinned to the versions the files were written and checked against (hashicorp/azurerm 5.7.0, hashicorp/random 3.9.1, hashicorp/tls 4.4.1): another version can rename or remove arguments.
- Follows: [Terraform: provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements)

### `terraform/main.tf`

Entry point of the Terraform: configures the cloud providers and calls every module, passing each one the shared values and the outputs of the modules it depends on.
- `module.network_security_groups` (./terraform/modules/network_security_groups): Creates NSGs for all four subnets (frontend, backend, db, private-endpoints) and associates them with the existing subnets in the existing VNet
- `module.private_endpoint` (./terraform/modules/private_endpoint): Creates the Private Endpoint for the backend App Service in snet-private-endpoints, creates the private DNS zone privatelink.azurewebsites.net, links it to the VNet, and registers the DNS record so the frontend reaches the backend only privately
- The shared values of the plan's contract are passed literally, so every module uses the same names and settings.
- No credential is in the files: the providers get them from the environment (the pipeline) at plan and apply time.
- Follows: [Terraform: module blocks](https://developer.hashicorp.com/terraform/language/modules/syntax), [Terraform: provider configuration](https://developer.hashicorp.com/terraform/language/providers/configuration), [hashicorp/azurerm 5.7.0](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs)

### `terraform/outputs.tf`

Shows the values every module exposes once the deployment is done (sensitive ones stay hidden).
- `network_security_groups_<output>`: the outputs of the 'network_security_groups' module.
- `private_endpoint_<output>`: the outputs of the 'private_endpoint' module.
- Follows: [Terraform: output values](https://developer.hashicorp.com/terraform/language/values/outputs)

### `terraform/versions.tf`

Fixes the Terraform version and the provider versions the module runs with.
- Pinned to the versions the files were written and checked against (hashicorp/azurerm 5.7.0, hashicorp/random 3.9.1, hashicorp/tls 4.4.1): another version can rename or remove arguments.
- `backend "azurerm"`: the Terraform state is kept in the cloud storage the GitHub workflow names (PIPELINE.md), one state per environment; the workflow configures it.
- Follows: [Terraform: provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements), [Terraform: azurerm backend](https://developer.hashicorp.com/terraform/language/backend/azurerm)

### `.github/workflows/tikner-deploy.yml`

GitHub Actions workflow that checks and deploys the Terraform in terraform/ to the dev environment from the `develop` branch.
- `terraform_validate`: `fmt -check`, `init -backend=false`, `validate`; every run, pull requests included, automatic, at once.
- `terraform_plan_dev`: plans the changes; the plan is saved as a workflow artifact (`tfplan`, readable `tfplan.txt`); on a push to `develop`, automatic, after `terraform_validate`.
- `terraform_apply_dev`: applies exactly the plan saved by `terraform_plan_dev`; on a push to `develop`, after a reviewer of the environment approves it, after `terraform_plan_dev`.
- `terraform_destroy_dev`: destroys everything the Terraform deployed; when the workflow is run by hand with `destroy`, after a reviewer of the environment approves it, at once.
- Apply waits for a reviewer of the GitHub environment `dev`: nothing changes in the cloud until someone approves it.
- The plan job's saved plan is the one applied, so what was reviewed is exactly what is deployed.
- One run at a time per environment (concurrency): two runs never change the same Terraform state together.
- The Terraform state is kept in the cloud's storage (`backend "azurerm"`, key `dev`), named by repository variables.
- Cloud access uses short-lived GitHub OIDC tokens: no cloud secret is stored in GitHub.
- Follows: [GitHub Actions: workflow syntax](https://docs.github.com/en/actions/writing-workflows/workflow-syntax-for-github-actions), [GitHub Actions: deployment environments and required reviewers](https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment), [GitHub Actions: OpenID Connect](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/about-security-hardening-with-openid-connect), [Terraform: azurerm backend](https://developer.hashicorp.com/terraform/language/backend/azurerm), [GitHub OIDC: connect to Azure](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-azure)

### `PIPELINE.md`

Describes the workflow's jobs and lists the repository variables and the environment to create in GitHub before the first run.
- Follows: [GitHub Actions: variables](https://docs.github.com/en/actions/learn-github-actions/variables), [GitHub Actions: deployment environments and required reviewers](https://docs.github.com/en/actions/deployment/targeting-different-environments/using-environments-for-deployment)

## Validation

Passed: `terraform validate`, checkov and Tikner's rules found nothing blocking.

## Assumptions

- Le réseau virtuel (module.network / azurerm_virtual_network.this) est déjà défini dans terraform/modules/network/main.tf — il n'est pas recréé, seuls les NSG y sont ajoutés
- Un NSG est également ajouté sur snet-db (TCP 5432 depuis 10.0.2.0/24) et snet-private-endpoints (accès restreint au VNet 10.0.0.0/16), conformément aux warnings de la review
