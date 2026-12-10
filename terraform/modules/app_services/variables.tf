variable "location" {
  description = "Contract value 'location'."
  type        = string
}

variable "name_prefix" {
  description = "Contract value 'name_prefix'."
  type        = string
}

variable "environment" {
  description = "Contract value 'environment'."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group where the App Services are deployed"
  type        = any
}

variable "frontend_subnet_id" {
  description = "Dedicated subnet for frontend App Service VNet integration"
  type        = any
}

variable "backend_subnet_id" {
  description = "Dedicated subnet for backend App Service VNet integration"
  type        = any
}
