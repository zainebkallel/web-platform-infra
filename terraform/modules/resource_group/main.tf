locals {
  tags = {
    environment = var.environment
    project     = "web-platform"
    managed_by  = "terraform"
  }
}

resource "azurerm_resource_group" "this" {
  name     = var.resource_group
  location = var.location
  tags     = local.tags
}
