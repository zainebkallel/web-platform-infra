output "service_plan_id" {
  description = "The ID of the shared B1 Linux App Service Plan."
  value       = azurerm_service_plan.this.id
}

output "frontend_app_name" {
  description = "The name of the frontend Linux Web App."
  value       = azurerm_linux_web_app.frontend.name
}

output "frontend_app_id" {
  description = "The resource ID of the frontend Linux Web App."
  value       = azurerm_linux_web_app.frontend.id
}

output "frontend_default_hostname" {
  description = "The default HTTPS hostname of the frontend app (e.g. app-webplatform-dev-frontend.azurewebsites.net)."
  value       = azurerm_linux_web_app.frontend.default_hostname
}

output "frontend_principal_id" {
  description = "The object ID of the system-assigned managed identity of the frontend app."
  value       = azurerm_linux_web_app.frontend.identity[0].principal_id
}

output "backend_app_name" {
  description = "The name of the backend Linux Web App."
  value       = azurerm_linux_web_app.backend.name
}

output "backend_app_id" {
  description = "The resource ID of the backend Linux Web App."
  value       = azurerm_linux_web_app.backend.id
}

output "backend_default_hostname" {
  description = "The default HTTPS hostname of the backend app (e.g. app-webplatform-dev-backend.azurewebsites.net)."
  value       = azurerm_linux_web_app.backend.default_hostname
}

output "backend_principal_id" {
  description = "The object ID of the system-assigned managed identity of the backend app."
  value       = azurerm_linux_web_app.backend.identity[0].principal_id
}
