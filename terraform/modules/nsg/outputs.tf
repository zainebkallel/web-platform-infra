output "nsg_frontend_id" {
  description = "The resource ID of the NSG associated with snet-frontend."
  value       = azurerm_network_security_group.nsg_frontend.id
}

output "nsg_backend_id" {
  description = "The resource ID of the NSG associated with snet-backend."
  value       = azurerm_network_security_group.nsg_backend.id
}

output "nsg_db_id" {
  description = "The resource ID of the NSG associated with snet-db."
  value       = azurerm_network_security_group.nsg_db.id
}

output "nsg_private_endpoints_id" {
  description = "The resource ID of the NSG associated with snet-private-endpoints."
  value       = azurerm_network_security_group.nsg_private_endpoints.id
}
