locals {
  app_name_prefix = "${var.name_prefix}-${var.environment}"
  common_tags = {
    environment = var.environment
    managed_by  = "terraform"
  }
}

# ─── App Service Plan (B1 Linux, shared) ─────────────────────────────────────
resource "azurerm_service_plan" "this" {
  name                = "asp-${local.app_name_prefix}"
  location            = var.location
  resource_group_name = var.resource_group_name
  os_type             = "Linux"
  sku_name            = "B1"

  tags = local.common_tags
}

# ─── Frontend App Service ─────────────────────────────────────────────────────
resource "azurerm_linux_web_app" "frontend" {
  name                = "app-${local.app_name_prefix}-frontend"
  location            = var.location
  resource_group_name = var.resource_group_name
  service_plan_id     = azurerm_service_plan.this.id

  https_only                                     = true
  public_network_access_enabled                  = true
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false

  site_config {
    always_on              = false # B1 SKU supports always_on=false
    ftps_state             = "Disabled"
    minimum_tls_version    = "1.2"
    http2_enabled          = true
    vnet_route_all_enabled = true # Route all outbound traffic through VNet

    application_stack {
      node_version = "20-lts"
    }
  }

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [
      virtual_network_subnet_id
    ]
  }
}

# VNet Integration – frontend → frontend subnet
resource "azurerm_app_service_virtual_network_swift_connection" "frontend" {
  app_service_id = azurerm_linux_web_app.frontend.id
  subnet_id      = var.frontend_subnet_id
}

# ─── Backend App Service ──────────────────────────────────────────────────────
resource "azurerm_linux_web_app" "backend" {
  name                = "app-${local.app_name_prefix}-backend"
  location            = var.location
  resource_group_name = var.resource_group_name
  service_plan_id     = azurerm_service_plan.this.id

  https_only                                     = true
  public_network_access_enabled                  = true
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false

  site_config {
    always_on              = false # B1 SKU supports always_on=false
    ftps_state             = "Disabled"
    minimum_tls_version    = "1.2"
    http2_enabled          = true
    vnet_route_all_enabled = true # Route all outbound traffic through VNet

    application_stack {
      node_version = "20-lts"
    }
  }

  identity {
    type = "SystemAssigned"
  }

  tags = local.common_tags

  lifecycle {
    ignore_changes = [
      virtual_network_subnet_id
    ]
  }
}

# VNet Integration – backend → backend subnet
resource "azurerm_app_service_virtual_network_swift_connection" "backend" {
  app_service_id = azurerm_linux_web_app.backend.id
  subnet_id      = var.backend_subnet_id
}
