provider "azurerm" {
  features {}
}

module "network_security_groups" {
  source                        = "./modules/network_security_groups"
  resource_group_name           = "rg-web-platform-dev"
  vnet_name                     = "vnet-web-platform-dev"
  frontend_subnet_name          = "snet-frontend"
  backend_subnet_name           = "snet-backend"
  db_subnet_name                = "snet-db"
  private_endpoints_subnet_name = "snet-private-endpoints"
  location                      = "francecentral"
}

module "private_endpoint" {
  source                      = "./modules/private_endpoint"
  resource_group_name         = "rg-web-platform-dev"
  location                    = "francecentral"
  vnet_id                     = ""
  private_endpoints_subnet_id = ""
  backend_web_app_id          = ""
  backend_web_app_name        = "app-backend-dev"
}
