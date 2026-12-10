provider "azurerm" {
  features {}
}

module "nsg" {
  source                      = "./modules/nsg"
  location                    = "francecentral"
  frontend_subnet_id          = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-web-platform-dev/providers/Microsoft.Network/virtualNetworks/vnet-web-platform-dev/subnets/snet-frontend"
  backend_subnet_id           = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-web-platform-dev/providers/Microsoft.Network/virtualNetworks/vnet-web-platform-dev/subnets/snet-backend"
  db_subnet_id                = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-web-platform-dev/providers/Microsoft.Network/virtualNetworks/vnet-web-platform-dev/subnets/snet-db"
  private_endpoints_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-web-platform-dev/providers/Microsoft.Network/virtualNetworks/vnet-web-platform-dev/subnets/snet-private-endpoints"
  resource_group_name         = "rg-web-platform-dev"
}

module "backend_private_endpoint" {
  source                      = "./modules/backend_private_endpoint"
  location                    = "francecentral"
  private_endpoints_subnet_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-web-platform-dev/providers/Microsoft.Network/virtualNetworks/vnet-web-platform-dev/subnets/snet-private-endpoints"
  vnet_id                     = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-web-platform-dev/providers/Microsoft.Network/virtualNetworks/vnet-web-platform-dev"
  backend_app_id              = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-web-platform-dev/providers/Microsoft.Web/sites/app-backend-dev"
  backend_app_name            = "app-backend-dev"
  resource_group_name         = "rg-web-platform-dev"
}
