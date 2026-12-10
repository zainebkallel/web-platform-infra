output "private_endpoint_id" {
  description = "The resource ID of the backend App Service private endpoint (pe-app-backend-dev)."
  value       = azurerm_private_endpoint.backend.id
}

output "private_endpoint_name" {
  description = "The name of the backend App Service private endpoint."
  value       = azurerm_private_endpoint.backend.name
}

output "private_endpoint_private_ip" {
  description = "The private IP address allocated inside snet-private-endpoints for the backend App Service."
  value       = azurerm_private_endpoint.backend.private_service_connection[0].private_ip_address
}

output "private_dns_zone_id" {
  description = "The resource ID of the privatelink.azurewebsites.net private DNS zone."
  value       = azurerm_private_dns_zone.app.id
}

output "private_dns_zone_name" {
  description = "The name of the private DNS zone (always privatelink.azurewebsites.net)."
  value       = azurerm_private_dns_zone.app.name
}

output "private_dns_zone_link_id" {
  description = "The resource ID of the VNet link connecting the private DNS zone to the VNet."
  value       = azurerm_private_dns_zone_virtual_network_link.app.id
}

output "private_dns_a_record_fqdn" {
  description = "The fully qualified domain name of the explicit DNS A record registered for the backend App Service."
  value       = azurerm_private_dns_a_record.backend.fqdn
}
