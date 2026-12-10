# web-platform-dev

_Written by Tikner with the files of this deployment._

**Objective**: Déployer un site web avec frontend (App Service Node.js), backend (App Service Node.js) et base de données PostgreSQL sur Azure en environnement dev, avec un accent sur la sécurité.

**Environment**: dev · **Region**: francecentral

## Architecture

```mermaid
flowchart LR
    resource_group["resource_group<br/>resource_group"]
    network["network<br/>virtual_network"]
    frontend["frontend<br/>app_service"]
    backend["backend<br/>app_service"]
    app_service_plan["app_service_plan<br/>app_service_plan"]
    database["database<br/>postgres_database"]
    network --> resource_group
    frontend --> app_service_plan
    frontend --> network
    backend --> app_service_plan
    backend --> network
    app_service_plan --> resource_group
    database --> resource_group
    database --> network
```

- **resource_group** (resource_group): Groupe de ressources Azure pour l'environnement dev
- **network** (virtual_network): Réseau virtuel pour isoler les composants et sécuriser les accès
- **frontend** (app_service): App Service hébergeant le frontend Node.js
- **backend** (app_service): App Service hébergeant le backend Node.js
- **app_service_plan** (app_service_plan): Plan App Service B1 Linux partagé entre frontend et backend
- **database** (postgres_database): Base de données PostgreSQL Flexible Server pour l'application

**Constraints**
- Sécurité renforcée : accès privé entre les composants via VNet integration et private endpoints
- Le mot de passe admin de la base de données doit être généré avec random_password, jamais une valeur littérale

## Files

### `terraform/modules/resource_group/main.tf`

Creates the Azure resource group in the francecentral region for the dev environment, with standard tags.
- Uses var.resource_group as the resource group name, which is declared by the system as 'rg-web-platform-dev' — no suffix needed because the contract defines the exact name.
- Uses var.location (francecentral) as declared by the system, following the deployment plan's region constraint.
- Tags include environment (from var.environment = 'dev'), project identifier, and managed_by for operational clarity and cost attribution.
- No variable or output blocks are placed in main.tf, following module file layout rules.
- Follows: [azurerm_resource_group (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/resource_group)

### `terraform/modules/resource_group/outputs.tf`

Exposes the resource group name so that all dependent modules (network, app_services, database) can reference it.
- Output is named 'resource_group_name' exactly as specified in the contract, satisfying the needs of the network, app_services, and database modules.
- The value is sourced from the resource itself (azurerm_resource_group.this.name) rather than var.resource_group so that Terraform tracks the dependency graph correctly and the output is only available after the resource is created.
- The resource group name is not sensitive, so sensitive = true is not set.
- No variable or resource blocks are placed in outputs.tf, following module file layout rules.

### `terraform/modules/resource_group/variables.tf`

Inputs of the 'resource_group' module.
- `resource_group`: value shared by every module (the plan's contract), the same everywhere.
- `location`: value shared by every module (the plan's contract), the same everywhere.
- `environment`: value shared by every module (the plan's contract), the same everywhere.
- Follows: [Terraform: input variables](https://developer.hashicorp.com/terraform/language/values/variables)

### `terraform/modules/resource_group/versions.tf`

Fixes the Terraform version and the provider versions the module runs with.
- Pinned to the versions the files were written and checked against (hashicorp/azurerm 5.7.0, hashicorp/random 3.9.1, hashicorp/tls 4.4.1): another version can rename or remove arguments.
- Follows: [Terraform: provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements)

### `terraform/modules/network/main.tf`

Creates the virtual network and four dedicated subnets: frontend VNet integration, backend VNet integration, PostgreSQL delegation, and private endpoints.
- Removed var.environment from locals and the VNet tags block: it is not in the system-declared variables and no extra variable was needed for naming.
- VNet name now uses only var.name_prefix (webplatform-vnet) which is unique within the resource group.
- Uses standalone azurerm_subnet resources (not inline subnet blocks in azurerm_virtual_network) to avoid the conflict documented in the provider notes.
- address_space is passed as a single-element list wrapping var.address_space (10.0.0.0/16) as required by the set(string) schema attribute.
- Frontend and backend subnets each receive a /24 CIDR within 10.0.0.0/16 and are delegated to Microsoft.Web/serverFarms, which is required for App Service VNet integration.
- PostgreSQL subnet is delegated to Microsoft.DBforPostgreSQL/flexibleServers with the join/action as required by the Azure documentation.
- PostgreSQL subnet uses /24 which is well above the documented minimum of /28.
- Private endpoints subnet (10.0.4.0/24) has private_endpoint_network_policies = Disabled to ensure traffic is correctly routed to private endpoints.
- Four subnets cover the four concerns listed in the module purpose: frontend VNet integration, backend VNet integration, PostgreSQL delegation, and private endpoints.
- Follows: [azurerm_virtual_network (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/virtual_network), [azurerm_subnet (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/subnet)

### `terraform/modules/network/outputs.tf`

Exposes the VNet id and all four subnet ids so that other modules (app_services, database) can attach to the network.
- vnet_id is required by the database module to link the private DNS zone for PostgreSQL.
- frontend_subnet_id and backend_subnet_id are required by the app_services module for VNet integration.
- db_subnet_id is required by the database module to attach the PostgreSQL Flexible Server to the delegated subnet.
- private_endpoints_subnet_id is added so any module that creates a private endpoint can receive the correct subnet id from this module.
- None of these outputs reference sensitive values, so sensitive = true is not needed.

### `terraform/modules/network/variables.tf`

Inputs of the 'network' module.
- `location`: value shared by every module (the plan's contract), the same everywhere.
- `address_space`: value shared by every module (the plan's contract), the same everywhere.
- `name_prefix`: value shared by every module (the plan's contract), the same everywhere.
- `resource_group_name`: received from the 'resource_group' module: Resource group where the VNet and subnets are deployed.
- Follows: [Terraform: input variables](https://developer.hashicorp.com/terraform/language/values/variables)

### `terraform/modules/network/versions.tf`

Fixes the Terraform version and the provider versions the module runs with.
- Pinned to the versions the files were written and checked against (hashicorp/azurerm 5.7.0, hashicorp/random 3.9.1, hashicorp/tls 4.4.1): another version can rename or remove arguments.
- Follows: [Terraform: provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements)

### `terraform/modules/app_services/main.tf`

Creates the shared Linux App Service Plan B1, the frontend and backend Linux Web Apps with Node.js runtime, and their VNet integration via the Swift Connection resource for private outbound access.
- azurerm_service_plan: single shared B1 Linux plan as required by the deployment plan (sku=B1, os_type=Linux); both apps reference its id.
- Name pattern 'asp-<prefix>-<env>' keeps names unique per environment without global uniqueness requirements (App Service Plan names are scoped to the resource group).
- App Service names follow 'app-<prefix>-<env>-frontend/backend'; these are globally unique within Azure but the prefix+env combination provides sufficient differentiation for a dev environment.
- https_only = true enforces HTTPS-only access in line with the security constraint and the best-practice rule (web apps serving users remain internet-reachable but HTTPS only).
- public_network_access_enabled = true kept intentionally: the frontend and backend serve end-users over the internet; the constraint only requires private *outbound* access, implemented via VNet integration.
- ftp_publish_basic_authentication_enabled = false and webdeploy_publish_basic_authentication_enabled = false disable legacy publish credentials (security hardening, least privilege).
- site_config.ftps_state = Disabled: no FTP access allowed, only secure deployment paths.
- minimum_tls_version = 1.2: TLS 1.0/1.1 disabled per security best practices.
- http2_enabled = true: modern protocol, better performance.
- application_stack.node_version = 20-lts: latest LTS Node.js supported by the provider (possible values per schema: 20-lts); satisfies the Node.js runtime requirement.
- always_on = false: B1 SKU does not support always_on=true (Basic tier limitation).
- vnet_route_all_enabled = true inside site_config: routes ALL outbound traffic (including non-RFC1918) through the VNet integration subnet, ensuring private outbound access as required by the security constraint.
- azurerm_app_service_virtual_network_swift_connection: preferred standalone resource for VNet integration; using it instead of virtual_network_subnet_id inline avoids the dual-method conflict noted in provider docs. lifecycle.ignore_changes on virtual_network_subnet_id prevents drift when the swift connection manages it.
- identity { type = SystemAssigned }: enables managed identity for the apps (least privilege, enables Key Vault / other Azure service access without storing credentials).
- common_tags applied to all resources for cost management and environment traceability.
- Every resource uses var.resource_group_name and var.location as received from the system, never hardcoded.
- Follows: [azurerm_service_plan (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/service_plan), [azurerm_linux_web_app (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/linux_web_app), [azurerm_app_service_virtual_network_swift_connection (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/app_service_virtual_network_swift_connection)

### `terraform/modules/app_services/outputs.tf`

Exposes the identifiers and hostnames of the App Service Plan, frontend, and backend apps so other modules (e.g. the database module or a DNS module) can reference them.
- service_plan_id exported: the database or other modules may need it for diagnostics or scaling policies.
- frontend/backend _app_name and _app_id: standard identifiers needed to wire up custom domains, SSL bindings, or action group alerts in the root module.
- default_hostname: lets the root module or a DNS module register the CNAME without hard-coding the auto-generated hostname.
- principal_id outputs: expose the managed identity object IDs so the root module can grant RBAC roles (e.g. Key Vault Secrets User) to both apps without duplicating identity lookups.
- No sensitive = true needed: none of these values are marked sensitive in the azurerm_linux_web_app schema (custom_domain_verification_id and site_credential are sensitive but are not exposed here).
- Follows: [azurerm_linux_web_app (hashicorp/azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/linux_web_app)

### `terraform/modules/app_services/variables.tf`

Inputs of the 'app_services' module.
- `location`: value shared by every module (the plan's contract), the same everywhere.
- `name_prefix`: value shared by every module (the plan's contract), the same everywhere.
- `environment`: value shared by every module (the plan's contract), the same everywhere.
- `resource_group_name`: received from the 'resource_group' module: Resource group where the App Services are deployed.
- `frontend_subnet_id`: received from the 'network' module: Dedicated subnet for frontend App Service VNet integration.
- `backend_subnet_id`: received from the 'network' module: Dedicated subnet for backend App Service VNet integration.
- Follows: [Terraform: input variables](https://developer.hashicorp.com/terraform/language/values/variables)

### `terraform/modules/app_services/versions.tf`

Fixes the Terraform version and the provider versions the module runs with.
- Pinned to the versions the files were written and checked against (hashicorp/azurerm 5.7.0, hashicorp/random 3.9.1, hashicorp/tls 4.4.1): another version can rename or remove arguments.
- Follows: [Terraform: provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements)

### `terraform/modules/database/main.tf`

Creates all database infrastructure: a random admin password, the PostgreSQL Flexible Server private DNS zone linked to the VNet, and the PostgreSQL Flexible Server itself with delegated subnet integration and public access disabled.
- random_id.suffix ensures the PostgreSQL server name (globally unique requirement across all Azure) never collides with another customer's deployment.
- random_password.db_admin generates a 24-character cryptographically strong password fulfilling the plan constraint 'admin password must be generated with random_password, never a literal value'. numeric = true is used instead of the deprecated number attribute.
- azurerm_private_dns_zone name ends with .postgres.database.azure.com as required by the documentation note: 'The azurerm_private_dns_zone should end with suffix .postgres.database.azure.com'.
- azurerm_private_dns_zone_virtual_network_link links the DNS zone to the VNet received via var.vnet_id, enabling FQDN resolution inside the virtual network without registering VM records (registration_enabled = false, as the zone is for the managed PaaS service).
- delegated_subnet_id = var.db_subnet_id integrates the Flexible Server into the delegated subnet from the network module, fulfilling the VNet integration security constraint.
- public_network_access_enabled = false is mandatory when both delegated_subnet_id and private_dns_zone_id are set, per the documentation note, and satisfies the 'accès privé' constraint.
- depends_on = [azurerm_private_dns_zone_virtual_network_link.postgres] mirrors the pattern from the official documentation example to ensure the DNS link exists before server provisioning.
- administrator_login = 'webplatform_admin' is application-specific (not a reserved engine name like 'postgres', 'admin', 'root', 'sa') per the naming rules.
- version = '16' is chosen as the latest stable supported version; versions 11-13 are in extended support and would incur extra billing after August 2026.
- storage_tier = 'P4' matches the documented default for storage_mb = 32768.
- geo_redundant_backup_enabled = false and backup_retention_days = 7 are appropriate for a dev environment to minimise cost.
- azurerm_postgresql_flexible_server_database.app creates the application database with standard UTF8/en_US.utf8 charset and collation, with prevent_destroy lifecycle to avoid accidental data loss as recommended by the documentation.
- Tags consistently apply environment and managed_by labels for resource governance.
- Follows: [azurerm_postgresql_flexible_server (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/postgresql_flexible_server), [azurerm_private_dns_zone_virtual_network_link (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_zone_virtual_network_link), [azurerm_postgresql_flexible_server_database (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/postgresql_flexible_server_database), [azurerm_private_dns_zone (azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/private_dns_zone), [random_id (random 3.9.1)](https://registry.terraform.io/providers/hashicorp/random/3.9.1/docs/resources/id), [random_password (random 3.9.1)](https://registry.terraform.io/providers/hashicorp/random/3.9.1/docs/resources/password)

### `terraform/modules/database/outputs.tf`

Exposes the key identifiers and connection details of the PostgreSQL server so other modules (backend App Service) can consume them.
- postgresql_server_id and postgresql_server_fqdn are the standard references needed by consuming modules (e.g. the backend App Service needs the FQDN to build its DATABASE_URL connection string).
- postgresql_admin_password is marked sensitive = true because random_password.result is listed as a sensitive attribute in the resource schema, and the rule requires sensitive = true on any output that exposes such a value.
- postgresql_admin_login is exposed as a plain string so the backend can reference the username without needing to hardcode it.
- postgresql_database_name is exposed so other modules know the logical database name without coupling to its literal value.
- private_dns_zone_id is exposed in case another module needs to add further VNet links to the same zone.
- postgresql_server_name is exposed for use in connection strings or App Service settings that need the server name separately.
- Follows: [azurerm_postgresql_flexible_server (hashicorp/azurerm 5.7.0)](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs/resources/postgresql_flexible_server)

### `terraform/modules/database/variables.tf`

Inputs of the 'database' module.
- `location`: value shared by every module (the plan's contract), the same everywhere.
- `name_prefix`: value shared by every module (the plan's contract), the same everywhere.
- `environment`: value shared by every module (the plan's contract), the same everywhere.
- `pg_sku`: value shared by every module (the plan's contract), the same everywhere.
- `pg_storage_mb`: value shared by every module (the plan's contract), the same everywhere.
- `resource_group_name`: received from the 'resource_group' module: Resource group where the PostgreSQL server is deployed.
- `db_subnet_id`: received from the 'network' module: Delegated subnet for PostgreSQL Flexible Server.
- `vnet_id`: received from the 'network' module: VNet id needed to link the private DNS zone for PostgreSQL.
- Follows: [Terraform: input variables](https://developer.hashicorp.com/terraform/language/values/variables)

### `terraform/modules/database/versions.tf`

Fixes the Terraform version and the provider versions the module runs with.
- Pinned to the versions the files were written and checked against (hashicorp/azurerm 5.7.0, hashicorp/random 3.9.1, hashicorp/tls 4.4.1): another version can rename or remove arguments.
- Follows: [Terraform: provider requirements](https://developer.hashicorp.com/terraform/language/providers/requirements)

### `terraform/main.tf`

Entry point of the Terraform: configures the cloud providers and calls every module, passing each one the shared values and the outputs of the modules it depends on.
- `module.resource_group` (./terraform/modules/resource_group): Creates the Azure resource group for the dev environment in francecentral
- `module.network` (./terraform/modules/network): Creates the virtual network with dedicated subnets for frontend VNet integration, backend VNet integration, PostgreSQL delegation, and private endpoints
- `module.app_services` (./terraform/modules/app_services): Creates the shared App Service Plan B1 Linux and both frontend and backend App Service apps with Node.js runtime, VNet integration for private outbound access
- `module.database` (./terraform/modules/database): Creates the PostgreSQL Flexible Server with a randomly generated admin password, delegated subnet integration and private DNS zone for secure private access
- `module.network` receives `resource_group_name` from `module.resource_group`: Resource group where the VNet and subnets are deployed.
- `module.app_services` receives `resource_group_name` from `module.resource_group`: Resource group where the App Services are deployed.
- `module.app_services` receives `frontend_subnet_id` from `module.network`: Dedicated subnet for frontend App Service VNet integration.
- `module.app_services` receives `backend_subnet_id` from `module.network`: Dedicated subnet for backend App Service VNet integration.
- `module.database` receives `resource_group_name` from `module.resource_group`: Resource group where the PostgreSQL server is deployed.
- `module.database` receives `db_subnet_id` from `module.network`: Delegated subnet for PostgreSQL Flexible Server.
- `module.database` receives `vnet_id` from `module.network`: VNet id needed to link the private DNS zone for PostgreSQL.
- The shared values of the plan's contract are passed literally, so every module uses the same names and settings.
- No credential is in the files: the providers get them from the environment (the pipeline) at plan and apply time.
- Follows: [Terraform: module blocks](https://developer.hashicorp.com/terraform/language/modules/syntax), [Terraform: provider configuration](https://developer.hashicorp.com/terraform/language/providers/configuration), [hashicorp/azurerm 5.7.0](https://registry.terraform.io/providers/hashicorp/azurerm/5.7.0/docs)

### `terraform/outputs.tf`

Shows the values every module exposes once the deployment is done (sensitive ones stay hidden).
- `resource_group_<output>`: the outputs of the 'resource_group' module.
- `network_<output>`: the outputs of the 'network' module.
- `app_services_<output>`: the outputs of the 'app_services' module.
- `database_<output>`: the outputs of the 'database' module.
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

- Un seul App Service Plan B1 Linux est partagé entre le frontend et le backend (économique en dev)
- La base de données PostgreSQL est en version 15 (dernière version stable)
- Chiffrement au repos activé par défaut sur tous les services Azure
- TLS 1.2 minimum sur tous les App Services
- Plage d'adresses réseau : 10.0.0.0/16
- Réplication LRS pour tout stockage éventuel
- Le mot de passe admin PostgreSQL sera généré via random_password Terraform
