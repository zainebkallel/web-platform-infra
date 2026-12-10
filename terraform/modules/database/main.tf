# -----------------------------------------------------------------------
# Random suffix – PostgreSQL server name must be globally unique
# -----------------------------------------------------------------------
resource "random_id" "suffix" {
  byte_length = 4
}

# -----------------------------------------------------------------------
# Admin password – generated, never literal
# -----------------------------------------------------------------------
resource "random_password" "db_admin" {
  length           = 24
  upper            = true
  lower            = true
  numeric          = true
  special          = true
  min_upper        = 2
  min_lower        = 2
  min_numeric      = 2
  min_special      = 2
  override_special = "!#%&*()-_=+[]{}<>:?"
}

# -----------------------------------------------------------------------
# Private DNS zone – required by Flexible Server + delegated subnet
# Name MUST end with .postgres.database.azure.com
# -----------------------------------------------------------------------
resource "azurerm_private_dns_zone" "postgres" {
  name                = "${var.name_prefix}-${var.environment}.private.postgres.database.azure.com"
  resource_group_name = var.resource_group_name

  tags = {
    environment = var.environment
    managed_by  = "terraform"
  }
}

# -----------------------------------------------------------------------
# Link the private DNS zone to the VNet so that Flexible Server FQDNs
# resolve inside the virtual network
# -----------------------------------------------------------------------
resource "azurerm_private_dns_zone_virtual_network_link" "postgres" {
  name                 = "psql-dns-link-${random_id.suffix.hex}"
  private_dns_zone_id  = azurerm_private_dns_zone.postgres.id
  virtual_network_id   = var.vnet_id
  registration_enabled = false

  tags = {
    environment = var.environment
    managed_by  = "terraform"
  }
}

# -----------------------------------------------------------------------
# PostgreSQL Flexible Server
# -----------------------------------------------------------------------
resource "azurerm_postgresql_flexible_server" "this" {
  name                = "${var.name_prefix}-psql-${var.environment}-${random_id.suffix.hex}"
  resource_group_name = var.resource_group_name
  location            = var.location

  version    = "16"
  sku_name   = var.pg_sku
  storage_mb = var.pg_storage_mb

  # Per documentation: storage_tier default for 32768 MB is P4
  storage_tier = "P4"

  administrator_login    = "webplatform_admin"
  administrator_password = random_password.db_admin.result

  # Delegated subnet: Flexible Server lives entirely inside the subnet –
  # public_network_access_enabled MUST be false when delegated_subnet_id
  # and private_dns_zone_id are both set (documentation note)
  delegated_subnet_id           = var.db_subnet_id
  private_dns_zone_id           = azurerm_private_dns_zone.postgres.id
  public_network_access_enabled = false

  # Backup: 7-day retention (minimum) is sufficient for dev
  backup_retention_days        = 7
  geo_redundant_backup_enabled = false

  tags = {
    environment = var.environment
    managed_by  = "terraform"
  }

  # The VNet link must exist before the server is created so DNS
  # resolution works during provisioning
  depends_on = [azurerm_private_dns_zone_virtual_network_link.postgres]
}

# -----------------------------------------------------------------------
# Default application database
# -----------------------------------------------------------------------
resource "azurerm_postgresql_flexible_server_database" "app" {
  name      = "appdb"
  server_id = azurerm_postgresql_flexible_server.this.id
  collation = "en_US.utf8"
  charset   = "UTF8"

  lifecycle {
    prevent_destroy = true
  }
}
