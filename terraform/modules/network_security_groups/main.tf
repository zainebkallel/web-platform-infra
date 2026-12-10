# ─────────────────────────────────────────────
# Data sources – existing resource group, VNet, and subnets
# ─────────────────────────────────────────────
data "azurerm_resource_group" "this" {
  name = var.resource_group_name
}

data "azurerm_virtual_network" "this" {
  name                = var.vnet_name
  resource_group_name = data.azurerm_resource_group.this.name
}

data "azurerm_subnet" "frontend" {
  name                 = var.frontend_subnet_name
  resource_group_name  = data.azurerm_resource_group.this.name
  virtual_network_name = data.azurerm_virtual_network.this.name
}

data "azurerm_subnet" "backend" {
  name                 = var.backend_subnet_name
  resource_group_name  = data.azurerm_resource_group.this.name
  virtual_network_name = data.azurerm_virtual_network.this.name
}

data "azurerm_subnet" "db" {
  name                 = var.db_subnet_name
  resource_group_name  = data.azurerm_resource_group.this.name
  virtual_network_name = data.azurerm_virtual_network.this.name
}

data "azurerm_subnet" "private_endpoints" {
  name                 = var.private_endpoints_subnet_name
  resource_group_name  = data.azurerm_resource_group.this.name
  virtual_network_name = data.azurerm_virtual_network.this.name
}

locals {
  common_tags = {
    managed_by  = "terraform"
    environment = var.environment
  }
}

# ─────────────────────────────────────────────
# NSG – Frontend (snet-frontend, 10.0.1.0/24)
# Allow inbound HTTPS from Internet; deny all other inbound
# ─────────────────────────────────────────────
resource "azurerm_network_security_group" "frontend" {
  name                = "nsg-${var.frontend_subnet_name}"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.this.name

  security_rule {
    name                       = "Allow-Inbound-HTTPS-Internet"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.common_tags
}

resource "azurerm_subnet_network_security_group_association" "frontend" {
  subnet_id                 = data.azurerm_subnet.frontend.id
  network_security_group_id = azurerm_network_security_group.frontend.id
}

# ─────────────────────────────────────────────
# NSG – Backend (snet-backend, 10.0.2.0/24)
# Allow inbound HTTPS only from frontend subnet; deny all Internet inbound
# ─────────────────────────────────────────────
resource "azurerm_network_security_group" "backend" {
  name                = "nsg-${var.backend_subnet_name}"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.this.name

  security_rule {
    name                       = "Allow-Inbound-HTTPS-Frontend"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "10.0.1.0/24"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Deny-Inbound-Internet"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.common_tags
}

resource "azurerm_subnet_network_security_group_association" "backend" {
  subnet_id                 = data.azurerm_subnet.backend.id
  network_security_group_id = azurerm_network_security_group.backend.id
}

# ─────────────────────────────────────────────
# NSG – Database (snet-db, 10.0.3.0/24)
# Allow TCP 5432 from backend subnet only; deny all other inbound
# ─────────────────────────────────────────────
resource "azurerm_network_security_group" "db" {
  name                = "nsg-${var.db_subnet_name}"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.this.name

  security_rule {
    name                       = "Allow-Inbound-PG-Backend"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "5432"
    source_address_prefix      = "10.0.2.0/24"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.common_tags
}

resource "azurerm_subnet_network_security_group_association" "db" {
  subnet_id                 = data.azurerm_subnet.db.id
  network_security_group_id = azurerm_network_security_group.db.id
}

# ─────────────────────────────────────────────
# NSG – Private Endpoints (snet-private-endpoints, 10.0.4.0/24)
# Allow inbound from VNet (10.0.0.0/16) only; deny Internet inbound
# ─────────────────────────────────────────────
resource "azurerm_network_security_group" "private_endpoints" {
  name                = "nsg-${var.private_endpoints_subnet_name}"
  location            = var.location
  resource_group_name = data.azurerm_resource_group.this.name

  security_rule {
    name                       = "Allow-Inbound-VNet"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "10.0.0.0/16"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Deny-Inbound-Internet"
    priority                   = 200
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "Internet"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "Deny-All-Inbound"
    priority                   = 4096
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  tags = local.common_tags
}

resource "azurerm_subnet_network_security_group_association" "private_endpoints" {
  subnet_id                 = data.azurerm_subnet.private_endpoints.id
  network_security_group_id = azurerm_network_security_group.private_endpoints.id
}
