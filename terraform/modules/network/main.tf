# ─────────────────────────────────────────────
# Locals
# ─────────────────────────────────────────────
locals {
  vnet_name = "${var.name_prefix}-vnet"
}

# ─────────────────────────────────────────────
# Virtual Network
# ─────────────────────────────────────────────
resource "azurerm_virtual_network" "this" {
  name                = local.vnet_name
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = [var.address_space]

  tags = {
    managed_by = "terraform"
  }
}

# ─────────────────────────────────────────────
# Subnet: Frontend App Service VNet integration
# ─────────────────────────────────────────────
resource "azurerm_subnet" "frontend" {
  name                 = "snet-frontend"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.0.1.0/24"]

  delegation {
    name = "frontend-delegation"

    service_delegation {
      name = "Microsoft.Web/serverFarms"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action",
      ]
    }
  }
}

# ─────────────────────────────────────────────
# Subnet: Backend App Service VNet integration
# ─────────────────────────────────────────────
resource "azurerm_subnet" "backend" {
  name                 = "snet-backend"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.0.2.0/24"]

  delegation {
    name = "backend-delegation"

    service_delegation {
      name = "Microsoft.Web/serverFarms"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/action",
      ]
    }
  }
}

# ─────────────────────────────────────────────
# Subnet: PostgreSQL Flexible Server delegation
# ─────────────────────────────────────────────
resource "azurerm_subnet" "db" {
  name                 = "snet-db"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.0.3.0/24"]

  delegation {
    name = "db-delegation"

    service_delegation {
      name = "Microsoft.DBforPostgreSQL/flexibleServers"
      actions = [
        "Microsoft.Network/virtualNetworks/subnets/join/action",
      ]
    }
  }
}

# ─────────────────────────────────────────────
# Subnet: Private Endpoints
# ─────────────────────────────────────────────
resource "azurerm_subnet" "private_endpoints" {
  name                 = "snet-private-endpoints"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = ["10.0.4.0/24"]

  # Private endpoint network policies must be Disabled on the
  # subnet that hosts private endpoints so that Azure can route traffic
  # to them correctly.
  private_endpoint_network_policies = "Disabled"
}
