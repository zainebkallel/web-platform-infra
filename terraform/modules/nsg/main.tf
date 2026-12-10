# ─────────────────────────────────────────────────────────────────────────────
# Locals
# ─────────────────────────────────────────────────────────────────────────────
locals {
  tags = {
    managed_by  = "terraform"
    environment = var.environment
  }

  # VNet name is derived from the subnet ID so no extra variable is needed.
  # The subnet IDs supplied by the system have the form:
  # …/virtualNetworks/<vnet-name>/subnets/<subnet-name>
  # We extract both names with element() + split() to feed the data sources.
  vnet_name            = element(split("/", var.frontend_subnet_id), 8)
  resource_group_vnet  = element(split("/", var.frontend_subnet_id), 4)
  frontend_subnet_name = element(split("/", var.frontend_subnet_id), 10)
  backend_subnet_name  = element(split("/", var.backend_subnet_id), 10)
  db_subnet_name       = element(split("/", var.db_subnet_id), 10)
  pe_subnet_name       = element(split("/", var.private_endpoints_subnet_id), 10)
}

# ─────────────────────────────────────────────────────────────────────────────
# Data sources – existing subnets (read IDs for NSG association)
# The contract already supplies the subnet IDs as variables, but
# azurerm_subnet_network_security_group_association requires a *resource* subnet_id;
# using the variable directly is fully valid and avoids an extra API round-trip.
# ─────────────────────────────────────────────────────────────────────────────
# No data sources needed: the system contract provides the four subnet IDs
# directly as var.frontend_subnet_id, var.backend_subnet_id,
# var.db_subnet_id, var.private_endpoints_subnet_id.

# ─────────────────────────────────────────────────────────────────────────────
# NSG – Frontend (snet-frontend, 10.0.1.0/24)
# Constraint: allow inbound HTTPS (TCP 443) from Internet; deny all other inbound
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_network_security_group" "nsg_frontend" {
  name                = "nsg-${local.frontend_subnet_name}"
  location            = var.location
  resource_group_name = var.resource_group_name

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

  tags = local.tags
}

resource "azurerm_subnet_network_security_group_association" "nsg_frontend" {
  subnet_id                 = var.frontend_subnet_id
  network_security_group_id = azurerm_network_security_group.nsg_frontend.id
}

# ─────────────────────────────────────────────────────────────────────────────
# NSG – Backend (snet-backend, 10.0.2.0/24)
# Constraint: allow inbound HTTPS (TCP 443) from frontend subnet (10.0.1.0/24)
#             only; deny all Internet inbound
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_network_security_group" "nsg_backend" {
  name                = "nsg-${local.backend_subnet_name}"
  location            = var.location
  resource_group_name = var.resource_group_name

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

  tags = local.tags
}

resource "azurerm_subnet_network_security_group_association" "nsg_backend" {
  subnet_id                 = var.backend_subnet_id
  network_security_group_id = azurerm_network_security_group.nsg_backend.id
}

# ─────────────────────────────────────────────────────────────────────────────
# NSG – Database (snet-db, 10.0.3.0/24)
# Constraint: allow TCP 5432 from backend subnet (10.0.2.0/24) only;
#             deny all other inbound
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_network_security_group" "nsg_db" {
  name                = "nsg-${local.db_subnet_name}"
  location            = var.location
  resource_group_name = var.resource_group_name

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

  tags = local.tags
}

resource "azurerm_subnet_network_security_group_association" "nsg_db" {
  subnet_id                 = var.db_subnet_id
  network_security_group_id = azurerm_network_security_group.nsg_db.id
}

# ─────────────────────────────────────────────────────────────────────────────
# NSG – Private Endpoints (snet-private-endpoints, 10.0.4.0/24)
# Constraint: allow inbound from VNet address space (10.0.0.0/16) only;
#             deny all Internet inbound
# ─────────────────────────────────────────────────────────────────────────────
resource "azurerm_network_security_group" "nsg_private_endpoints" {
  name                = "nsg-${local.pe_subnet_name}"
  location            = var.location
  resource_group_name = var.resource_group_name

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

  tags = local.tags
}

resource "azurerm_subnet_network_security_group_association" "nsg_private_endpoints" {
  subnet_id                 = var.private_endpoints_subnet_id
  network_security_group_id = azurerm_network_security_group.nsg_private_endpoints.id
}
