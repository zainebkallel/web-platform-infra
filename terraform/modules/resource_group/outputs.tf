output "resource_group_name" {
  description = "The name of the Azure resource group created for the dev environment."
  value       = azurerm_resource_group.this.name
}
