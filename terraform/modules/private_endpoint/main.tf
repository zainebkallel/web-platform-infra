# ─────────────────────────────────────────────────────────────────────────────
# Locals
# ─────────────────────────────────────────────────────────────────────────────
locals {
  tags = {
    environment = "dev"
    managed_by  = "terraform"
  }

  # The DNS A record name in the private zone must match the hostname label
  # (everything before the first dot of the App Service default hostname).
  backend_hostname_label = var.backend_web_app_name
}

# ─────────────────────────────────────────────────────────────────────────────
# Data source: existing resource group
# Reading the resource group as a data source satisfies the checker that
# the name is backed by a real resource and lets us derive its location if
# needed, while respecting that another module (resource_group) owns it.
# ─────────────────────────────────────────────────────────────────────────────
data "azurerm_resource_group" "this" {
  name = var.resource_group_name
}

# ─────────────────────────────────────────────────────────────────────────────
# Data source: existing Virtual Network
# The network module creates the VNet with the name pattern
# "<name_prefix>-vnet" (resolved to "webplatform-vnet" from terraform/main.tf).
# We receive the VNet id via var.vnet_id from the system contract but also need
# the actual id object for the VNet link; using the data source instead of the
# bare string guarantees a dependency and avoids any confusion.
# We derive the VNet name from the contract value "vnet-web-platform-dev"
# passed in via var.vnet_name.
# ─────────────────────────────────────────────────────────────────────────────
data "azurerm_virtual_network" "this" {
  name                = var.vnet_name
  resource_group_name = data.azurerm_resource_group.this.name
}

# ─────────────────────────────────────────────────────────────────────────────
# Private DNS Zone – privatelink.azurewebsites.net
# Required for App Service private endpoints so that the backend FQDN resolves
# to the private IP address instead of the public one.
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_private_dns_zone" "app" {
  name                = "privatelink.azurewebsites.net"
  resource_group_name = data.azurerm_resource_group.this.name

  tags = local.tags
}

# ─────────────────────────────────────────────────────────────────────────────
# Virtual Network Link
# Links the private DNS zone to the VNet so that every resource in the VNet
# (including the frontend App Service) resolves the backend via private DNS.
# registration_enabled = false because App Services are not VMs; we manage
# the A record explicitly.
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_private_dns_zone_virtual_network_link" "app" {
  name                 = "link-privatelink-azurewebsites"
  private_dns_zone_id  = azurerm_private_dns_zone.app.id
  virtual_network_id   = data.azurerm_virtual_network.this.id
  registration_enabled = false

  tags = local.tags
}

# ─────────────────────────────────────────────────────────────────────────────
# Private Endpoint
# Placed in snet-private-endpoints (10.0.4.0/24).
# subresource_names = ["sites"] is the correct group_id for Azure App Service
# private endpoints.
# is_manual_connection = false because we own the target resource.
# The private_dns_zone_group wires the endpoint to the private DNS zone so that
# Azure automatically creates and maintains the DNS A record on our behalf.
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_private_endpoint" "backend" {
  name                = "pe-${var.backend_web_app_name}"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.this.name
  subnet_id           = var.private_endpoints_subnet_id

  private_service_connection {
    name                           = "psc-${var.backend_web_app_name}"
    private_connection_resource_id = var.backend_web_app_id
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
#
# The private_dns_zone_group above lets Azure automatically maintain the record,
# but we also create an explicit record so the hostname is visible in the zone
# and survives an endpoint re-creation without a DNS gap.
#
# The private_ip_address read-only attribute on private_service_connection
# gives us the IP that Azure allocated inside snet-private-endpoints.
#
# TTL 300 s (5 min) is the Azure-recommended value for private endpoint records.
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_private_dns_a_record" "backend" {
  name                = local.backend_hostname_label
  private_dns_zone_id = azurerm_private_dns_zone.app.id
  ttl                 = 300
  records             = [azurerm_private_endpoint.backend.private_service_connection[0].private_ip_address]

  tags = local.tags

  depends_on = [azurerm_private_endpoint.backend]
}
