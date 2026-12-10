output "nsg_frontend_id" {
  description = "The ID of the NSG associated with snet-frontend."
  value       = azurerm_network_security_group.frontend.id
}

output "nsg_backend_id" {
  description = "The ID of the NSG associated with snet-backend."
  value       = azurerm_network_security_group.backend.id
}

output "nsg_db_id" {
  description = "The ID of the NSG associated with snet-db."
  value       = azurerm_network_security_group.db.id
}

output "nsg_private_endpoints_id" {
  description = "The ID of the NSG associated with snet-private-endpoints."
  value       = azurerm_network_security_group.private_endpoints.id
}
