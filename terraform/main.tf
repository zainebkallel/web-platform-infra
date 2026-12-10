provider "azurerm" {
  features {}
}

module "resource_group" {
  source         = "./modules/resource_group"
  resource_group = "rg-web-platform-dev"
  location       = "francecentral"
  environment    = "dev"
}

module "network" {
  source              = "./modules/network"
  location            = "francecentral"
  address_space       = "10.0.0.0/16"
  name_prefix         = "webplatform"
  resource_group_name = module.resource_group.resource_group_name
}

module "app_services" {
  source              = "./modules/app_services"
  location            = "francecentral"
  name_prefix         = "webplatform"
  environment         = "dev"
  resource_group_name = module.resource_group.resource_group_name
  frontend_subnet_id  = module.network.frontend_subnet_id
  backend_subnet_id   = module.network.backend_subnet_id
}

module "database" {
  source              = "./modules/database"
  location            = "francecentral"
  name_prefix         = "webplatform"
  environment         = "dev"
  pg_sku              = "B_Standard_B1ms"
  pg_storage_mb       = 32768
  resource_group_name = module.resource_group.resource_group_name
  db_subnet_id        = module.network.db_subnet_id
  vnet_id             = module.network.vnet_id
}
