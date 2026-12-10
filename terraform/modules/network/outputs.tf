output "vnet_id" {
  description = "The ID of the virtual network."
  value       = azurerm_virtual_network.this.id
}

output "frontend_subnet_id" {
  description = "The ID of the subnet dedicated to frontend App Service VNet integration."
  value       = azurerm_subnet.frontend.id
}

output "backend_subnet_id" {
  description = "The ID of the subnet dedicated to backend App Service VNet integration."
  value       = azurerm_subnet.backend.id
}

output "db_subnet_id" {
  description = "The ID of the subnet delegated to PostgreSQL Flexible Server."
  value       = azurerm_subnet.db.id
}

output "private_endpoints_subnet_id" {
  description = "The ID of the subnet dedicated to private endpoints."
  value       = azurerm_subnet.private_endpoints.id
}
