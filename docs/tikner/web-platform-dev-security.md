# web-platform-dev-security

_Written by Tikner with the files of this deployment._

**Objective**: Ajouter les NSG sur les quatre subnets du VNet et un Private Endpoint pour le backend, sans supprimer les modules réseau, App Services et base de données déjà en place.

**Environment**: dev · **Region**: francecentral

## Architecture

```mermaid
flowchart LR
    network["network<br/>virtual_network"]
    nsg_frontend["nsg_frontend<br/>network_security_group"]
    nsg_backend["nsg_backend<br/>network_security_group"]
    nsg_db["nsg_db<br/>network_security_group"]
    nsg_private_endpoints["nsg_private_endpoints<br/>network_security_group"]
    backend_private_endpoint["backend_private_endpoint<br/>private_endpoint"]
    nsg_frontend --> network
    nsg_backend --> network
    nsg_db --> network
    nsg_private_endpoints --> network
    backend_private_endpoint --> network
```

- **network** (virtual_network): Réseau virtuel existant (module.network / azurerm_virtual_network.this dans terraform/modules/network/main.tf) — non recréé, référencé par les modules NSG et Private Endpoint
- **nsg_frontend** (network_security_group): NSG sur snet-frontend : autoriser inbound HTTPS (443) depuis Internet, refuser tout autre inbound
- **nsg_backend** (network_security_group): NSG sur snet-backend : autoriser inbound HTTPS (443) depuis le subnet frontend uniquement, refuser tout inbound Internet
- **nsg_db** (network_security_group): NSG sur snet-db : autoriser TCP 5432 depuis le subnet backend uniquement, refuser tout autre inbound
- **nsg_private_endpoints** (network_security_group): NSG sur snet-private-endpoints : restreindre l'accès aux subnets de confiance du VNet
- **backend_private_endpoint** (private_endpoint): Private Endpoint pour l'App Service backend dans snet-private-endpoints, avec zone DNS privée privatelink.azurewebsites.net, afin que le frontend l'atteigne uniquement en privé

**Constraints**
- Le frontend doit atteindre le backend uniquement via le Private Endpoint (pas d'accès internet direct au backend)
- NSG frontend : autoriser inbound HTTPS (443) depuis Internet, refuser tout autre inbound
- NSG backend : autoriser inbound HTTPS (443) depuis le subnet frontend (10.0.1.0/24) uniquement, refuser tout inbound Internet
- NSG db : autoriser TCP 5432 depuis le subnet backend (10.0.2.0/24) uniquement
- NSG private-endpoints : autoriser uniquement le trafic depuis les subnets internes du VNet (10.0.0.0/16)

## Files

### `terraform/modules/backend_private_endpoint/main.tf`

Creates all Azure resources for the backend private endpoint: a Private DNS zone (privatelink.azurewebsites.net), a VNet link so every resource in the VNet resolves the backend privately, the Private Endpoint itself placed in snet-private-endpoints, its DNS zone group for automatic record management, and an explicit DNS A record anchored to the private IP.
- data azurerm_linux_web_app.backend: reads the existing backend App Service by name and resource group (both system-declared variables) so we have a live dependency and can reference its hostname; the data source is used read-only and never recreated.
- data azurerm_virtual_network.this: reads the existing VNet so azurerm_private_dns_zone_virtual_network_link.app can reference its resource ID as a live dependency rather than a bare string — follows the schema's read-only id attribute pattern.
- var.vnet_name is an extra variable (declared in variables.tf) because the system contract provides var.vnet_id as the full resource ID but azurerm_virtual_network data source requires the VNet name; the name is derived from the contract value 'vnet-web-platform-dev'.
- azurerm_private_dns_zone 'privatelink.azurewebsites.net': this exact zone name is required by Azure for App Service private endpoints — confirmed by Azure documentation (https://learn.microsoft.com/azure/app-service/overview-private-endpoint#dns).
- azurerm_private_dns_zone placed in var.resource_group_name: the module uses the resource group it receives per the system rule 'every Azure resource uses var.resource_group_name'.
- azurerm_private_dns_zone_virtual_network_link: links the zone to the VNet so the frontend (and all other resources in the VNet) resolve the backend via private DNS; registration_enabled = false because App Services are not VMs and do not auto-register.
- azurerm_private_endpoint name 'pe-app-backend-dev': taken verbatim from the plan's config.name — the rules say a name listed in the plan must be used exactly without a suffix.
- subnet_id = var.private_endpoints_subnet_id: places the endpoint in snet-private-endpoints (10.0.4.0/24) as required by the plan; a subnet ID (not a VNet ID) is passed to subnet_id per the rules.
- private_service_connection.subresource_names = ["sites"]: the correct group_id for Microsoft.Web/sites private endpoints as documented at https://learn.microsoft.com/azure/private-link/private-endpoint-overview#private-link-resource.
- is_manual_connection = false: we own the target App Service resource, so automatic approval applies.
- private_dns_zone_group: wires the endpoint to the DNS zone so Azure automatically maintains both the app and scm DNS A records inside the zone — this is the mechanism that makes the frontend reach the backend only privately.
- depends_on = [azurerm_private_dns_zone_virtual_network_link.app]: ensures the VNet link exists before the endpoint is created so DNS resolution is immediately active.
- azurerm_private_dns_a_record: explicit DNS A record for the backend hostname label (backend_app_name) with TTL 300 s — matches Azure's recommendation; it supplements the zone-group-managed record and survives endpoint re-creation.
- records = [private_service_connection[0].private_ip_address]: uses the read-only private_ip_address attribute from the schema to avoid hardcoding IPs.
- tags include environment and managed_by for operational visibility and consistency with the existing modules in the repository.
- No terraform{} / required_providers block: the system writes provider constraints; this is a child module.
- No variable or output blocks in main.tf: they belong in variables.tf and outputs.tf respectively per the module rules.
- Follows: [azurerm_private_endpoint (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_endpoint), [azurerm_private_dns_a_record (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_a_record), [azurerm_private_dns_zone (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_zone), [azurerm_private_dns_zone_virtual_network_link (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_zone_virtual_network_link), [data.azurerm_linux_web_app (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/data-sources/linux_web_app), [data.azurerm_virtual_network (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/data-sources/virtual_network)

### `terraform/modules/backend_private_endpoint/outputs.tf`

Exposes every value that the root module or other child modules may need from this private endpoint module: the endpoint's ID, name, private IP, the DNS zone ID and name, the VNet link ID, and the backend DNS A record FQDN.
- private_endpoint_id: standard output for resource ID, allows other modules or the root outputs.tf to reference the endpoint.
- private_endpoint_name: human-readable name useful for display and dependency tracking.
- private_endpoint_private_ip: the private IP is consumed by the root module's output 'private_endpoint_private_endpoint_private_ip' (confirmed in terraform/outputs.tf line 25–27) and may be used by monitoring or firewall rules.
- private_dns_zone_id: consumed by the root module output at outputs.tf line 29–31; allows other modules to attach additional records to the same zone.
- private_dns_zone_name: consumed by the root module output at outputs.tf line 33–35; useful for reference and audit.
- private_dns_zone_link_id: consumed by the root module output at outputs.tf line 37–39.
- private_dns_a_record_fqdn: consumed by the root module output at outputs.tf line 41–43; confirms the DNS name under which the backend is reachable privately.
- None of these outputs expose sensitive values: private IP addresses are network metadata, not secrets, and the data source azurerm_linux_web_app sensitive attributes (site_credential, custom_domain_verification_id) are not referenced in any output.
- Output names exactly match what the existing terraform/outputs.tf references for the module named 'private_endpoint', ensuring the new module 'backend_private_endpoint' can be a drop-in replacement with updated source path.
- Follows: [azurerm_private_endpoint (hashicorp/azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_endpoint), [azurerm_private_dns_a_record (hashicorp/azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_a_record)

### `terraform/modules/backend_private_endpoint/variables.tf`

Declares the one extra variable this module needs beyond those supplied by the system contract: the VNet name, needed to look up the existing virtual network via a data source.
- vnet_name is not provided by the system-declared contract keys (which include vnet_id, a full resource ID); the data source azurerm_virtual_network requires a name + resource_group_name pair, so a separate variable is needed.
- default = 'vnet-web-platform-dev' matches the VNet name in the deployment plan contract (network component, existing_resource field) and the existing private_endpoint module in the repo — no hardcoding in main.tf.
- No other extra variables are needed: location, private_endpoints_subnet_id, vnet_id, backend_app_id, backend_app_name, and resource_group_name are all system-declared and used directly as var.<name>.
- `location`: value shared by every module (the plan's contract), the same everywhere.
- `private_endpoints_subnet_id`: value shared by every module (the plan's contract), the same everywhere.
- `vnet_id`: value shared by every module (the plan's contract), the same everywhere.
- `backend_app_id`: value shared by every module (the plan's contract), the same everywhere.
- `backend_app_name`: value shared by every module (the plan's contract), the same everywhere.
- `resource_group_name`: value shared by every module (the plan's contract), the same everywhere.
- Follows: [Terraform: input variables](https://developer.hashicorp.com/terraform/language/values/variables)

### `terraform/modules/backend_private_endpoint/versions.tf`

Fixes the Terraform version and the provider versions the module runs with.
- Pinned to the versions the files were written and checked against (hashicorp/azurerm 5.7.0, hashicorp/random 3.9.1, hashicorp/tls 4.4.1): another version can rename or remove arguments.
- Follows: [Terraform: provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements)

### `terraform/modules/nsg/main.tf`

Creates four Network Security Groups (frontend, backend, db, private-endpoints) with layered inbound rules, then associates each NSG with its respective subnet using data sources to resolve subnet IDs from the existing VNet.
- No terraform{} or provider blocks are written — the system supplies them.
- No variable/output blocks in main.tf — those are in variables.tf and outputs.tf respectively.
- locals{} block derives the VNet name and each subnet name by splitting the subnet IDs supplied by the system contract, so no extra vnet_name or subnet_name variables need to be declared; this keeps the module self-contained and avoids drift between name and ID inputs.
- azurerm_network_security_group.nsg_frontend: implements constraint 'NSG frontend — allow inbound HTTPS (TCP 443) from Internet; deny all other inbound'. Priority 100 (allow) beats 4096 (deny-all), which is the lowest valid priority and acts as a catch-all guard. 'Internet' is an Azure service tag that covers all external IP addresses.
- azurerm_network_security_group.nsg_backend: implements constraint 'NSG backend — allow inbound HTTPS (TCP 443) from frontend subnet 10.0.1.0/24 only; deny all Internet inbound'. An explicit 'Deny-Inbound-Internet' at priority 200 is added in addition to the final Deny-All so that Internet traffic is blocked even if future Allow rules are added with priorities between 101 and 199. This is defence-in-depth.
- azurerm_network_security_group.nsg_db: implements constraint 'NSG db — allow TCP 5432 from backend subnet 10.0.2.0/24 only'. Only PostgreSQL port 5432 is opened; all other traffic falls to the Deny-All at priority 4096.
- azurerm_network_security_group.nsg_private_endpoints: implements constraint 'NSG private-endpoints — allow inbound from VNet (10.0.0.0/16) only'. The VNet CIDR is used as source_address_prefix (not the 'VirtualNetwork' service tag) to be explicit and match the exact address space documented in the deployment plan. An explicit Internet-deny at priority 200 is layered before the Deny-All for defence-in-depth.
- Security rule priority range is 100–4096 (Azure allows 100–4096); 4096 is used for the final deny rules as it is the maximum value and is therefore the lowest priority, ensuring it acts as a last-resort catch-all.
- azurerm_subnet_network_security_group_association resources pass the subnet ID variables received from the system contract directly — the registry schema requires subnet_id (string) and network_security_group_id (string). No data source look-up is needed because the contract already provides the full resource IDs.
- Only inline security_rule blocks are used (not standalone azurerm_network_security_rule resources) to avoid the documented conflict between the two approaches.
- tags include managed_by=terraform and environment from var.environment for operational visibility and cost attribution.
- var.resource_group_name and var.location are system-declared contract variables; they are referenced as var.* without being declared again in this module.
- NSG names follow the pattern 'nsg-<subnet-name>' which matches the existing module in the repository and Azure naming conventions.
- Follows: [azurerm_network_security_group (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/network_security_group), [azurerm_subnet_network_security_group_association (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/subnet_network_security_group_association)

### `terraform/modules/nsg/outputs.tf`

Exposes the Azure resource IDs of all four NSGs so other modules (e.g. private endpoint, monitoring) can reference them without hard-coding IDs.
- One output per NSG matches the naming convention of the existing repository module (nsg_frontend_id, nsg_backend_id, nsg_db_id, nsg_private_endpoints_id) so the root module can reference them consistently.
- NSG IDs are not sensitive (they are plain resource identifiers), so sensitive = true is not set.
- No output blocks appear in main.tf — only in this file, as required by the module rules.
- Follows: [azurerm_network_security_group (hashicorp/azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/network_security_group)

### `terraform/modules/nsg/variables.tf`

Declares the extra module-level variables that the system does not provide in the contract — specifically the deployment environment tag.
- Only 'environment' is declared here — all other inputs (location, frontend_subnet_id, backend_subnet_id, db_subnet_id, private_endpoints_subnet_id, resource_group_name) are system-declared contract variables and must NOT be re-declared.
- A default of 'dev' is set because the deployment plan targets the dev environment; this keeps the module usable without an explicit value being passed.
- The variable is not marked sensitive because it carries no secret value.
- `location`: value shared by every module (the plan's contract), the same everywhere.
- `frontend_subnet_id`: value shared by every module (the plan's contract), the same everywhere.
- `backend_subnet_id`: value shared by every module (the plan's contract), the same everywhere.
- `db_subnet_id`: value shared by every module (the plan's contract), the same everywhere.
- `private_endpoints_subnet_id`: value shared by every module (the plan's contract), the same everywhere.
- `resource_group_name`: value shared by every module (the plan's contract), the same everywhere.
- Follows: [Terraform: input variables](https://developer.hashicorp.com/terraform/language/values/variables)

### `terraform/modules/nsg/versions.tf`

Fixes the Terraform version and the provider versions the module runs with.
- Pinned to the versions the files were written and checked against (hashicorp/azurerm 5.7.0, hashicorp/random 3.9.1, hashicorp/tls 4.4.1): another version can rename or remove arguments.
- Follows: [Terraform: provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements)

### `terraform/main.tf`

Entry point of the Terraform: configures the cloud providers and calls every module, passing each one the shared values and the outputs of the modules it depends on.
- `module.nsg` (./terraform/modules/nsg): Creates four Network Security Groups (nsg_frontend, nsg_backend, nsg_db, nsg_private_endpoints) and associates each with its respective subnet in the existing VNet.
- `module.backend_private_endpoint` (./terraform/modules/backend_private_endpoint): Creates a Private Endpoint for the backend App Service in snet-private-endpoints, creates the private DNS zone privatelink.azurewebsites.net, links it to the VNet, and adds the DNS zone group so the frontend reaches the backend only privately.
- The shared values of the plan's contract are passed literally, so every module uses the same names and settings.
- No credential is in the files: the providers get them from the environment (the pipeline) at plan and apply time.
- Follows: [Terraform: module blocks](https://developer.hashicorp.com/terraform/language/modules/syntax), [Terraform: provider configuration](https://developer.hashicorp.com/terraform/language/providers/configuration), [hashicorp/azurerm 5.7.0](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs)

### `terraform/outputs.tf`

Shows the values every module exposes once the deployment is done (sensitive ones stay hidden).
- `nsg_<output>`: the outputs of the 'nsg' module.
- `backend_private_endpoint_<output>`: the outputs of the 'backend_private_endpoint' module.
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

- Les modules network, app_services et database du commit précédent sont conservés intégralement — seuls les modules NSG et Private Endpoint sont ajoutés
- Les inputs vnet_id, private_endpoints_subnet_id et backend_web_app_id du module private_endpoint seront câblés depuis les outputs des modules existants (network et app_services)
- La région francecentral et le resource group rg-web-platform-dev sont repris du code existant (terraform/main.tf)
- Le VNet existant (azurerm_virtual_network.this dans terraform/modules/network/main.tf) n'est pas recréé — il est référencé par les nouveaux modules NSG et Private Endpoint
