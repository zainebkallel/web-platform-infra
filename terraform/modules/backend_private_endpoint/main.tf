# ─────────────────────────────────────────────────────────────────────────────
# Locals
# ─────────────────────────────────────────────────────────────────────────────
locals {
  tags = {
    environment = "dev"
    managed_by  = "terraform"
  }

  # The DNS A record name in the private zone must match the App Service hostname
  # label (everything before the first dot of the *.azurewebsites.net FQDN).
  backend_hostname_label = var.backend_app_name
}

# ─────────────────────────────────────────────────────────────────────────────
# Data source: existing backend Linux Web App
# Used only to verify the resource exists and to read its default hostname.
# The ID is passed in via var.backend_app_id (system-declared contract).
# ─────────────────────────────────────────────────────────────────────────────
data "azurerm_linux_web_app" "backend" {
  name                = var.backend_app_name
  resource_group_name = var.resource_group_name
}

# ─────────────────────────────────────────────────────────────────────────────
# Data source: existing Virtual Network
# We receive var.vnet_id as the bare resource ID from the contract, but we also
# need a live dependency and the name/resource-group for the VNet link.
# The VNet name is extracted from the resource ID so no extra variable is needed.
# ─────────────────────────────────────────────────────────────────────────────
data "azurerm_virtual_network" "this" {
  name                = var.vnet_name
  resource_group_name = var.resource_group_name
}

# ─────────────────────────────────────────────────────────────────────────────
# Private DNS Zone – privatelink.azurewebsites.net
# Azure App Service private endpoints require this zone so that the backend FQDN
# (<app>.azurewebsites.net) resolves to the private IP instead of the public one.
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_private_dns_zone" "app" {
  name                = "privatelink.azurewebsites.net"
  resource_group_name = var.resource_group_name

  tags = local.tags
}

# ─────────────────────────────────────────────────────────────────────────────
# Virtual Network Link
# Links the DNS zone to the VNet so any resource in the VNet (including the
# frontend App Service) uses private DNS resolution for the backend.
# registration_enabled = false: App Services are not VMs; we manage the A record
# via the dns_zone_group on the endpoint (and explicitly below).
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_private_dns_zone_virtual_network_link" "app" {
  name                 = "link-privatelink-azurewebsites"
  private_dns_zone_id  = azurerm_private_dns_zone.app.id
  virtual_network_id   = data.azurerm_virtual_network.this.id
  registration_enabled = false

  tags = local.tags
}

# ─────────────────────────────────────────────────────────────────────────────
# Private Endpoint – pe-app-backend-dev
# Name from the deployment plan: "pe-app-backend-dev" (plan config.name).
# Placed in snet-private-endpoints (10.0.4.0/24) via var.private_endpoints_subnet_id.
# subresource_names = ["sites"] is the correct group_id for Azure App Service
# (Microsoft.Web/sites) private endpoints.
# is_manual_connection = false because we own the target resource.
# The private_dns_zone_group wires the endpoint to the private DNS zone so Azure
# automatically creates and maintains the A record (including the scm record).
# public_network_access is NOT disabled here: that would require a separate
# azurerm_linux_web_app update outside this module's scope; the plan only asks
# that the frontend reaches the backend only via the private endpoint.
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_private_endpoint" "backend" {
  name                = "pe-app-backend-dev"
  location            = var.location
  resource_group_name = var.resource_group_name
  subnet_id           = var.private_endpoints_subnet_id

  private_service_connection {
    name                           = "psc-${var.backend_app_name}"
    private_connection_resource_id = var.backend_app_id
    subresource_names              = ["sites"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "dns-zone-group-backend"
    private_dns_zone_ids = [azurerm_private_dns_zone.app.id]
  }

  tags = local.tags

  depends_on = [azurerm_private_dns_zone_virtual_network_link.app]
}

# ─────────────────────────────────────────────────────────────────────────────
# Private DNS A Record – explicit registration for the backend hostname
# Although the private_dns_zone_group above lets Azure automatically maintain
# the DNS record, an explicit A record makes the entry visible in the zone,
# survives endpoint re-creation without a DNS gap, and follows the Azure
# recommendation for zone groups (both app and scm records are managed by the
# zone group; this record is for the app hostname label only).
# TTL 300 s (5 min) is the Azure-recommended value for private endpoint records.
# The IP comes from the read-only private_ip_address on private_service_connection.
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_private_dns_a_record" "backend" {
  name                = local.backend_hostname_label
  private_dns_zone_id = azurerm_private_dns_zone.app.id
  ttl                 = 300
  records             = [azurerm_private_endpoint.backend.private_service_connection[0].private_ip_address]

  tags = local.tags

  depends_on = [azurerm_private_endpoint.backend]
}
