variable "location" {
  description = "Contract value 'location'."
  type        = string
}

variable "private_endpoints_subnet_id" {
  description = "Contract value 'private_endpoints_subnet_id'."
  type        = string
}

variable "vnet_id" {
  description = "Contract value 'vnet_id'."
  type        = string
}

variable "backend_app_id" {
  description = "Contract value 'backend_app_id'."
  type        = string
}

variable "backend_app_name" {
  description = "Contract value 'backend_app_name'."
  type        = string
}

variable "resource_group_name" {
  description = "Contract value 'resource_group_name'."
  type        = string
}

variable "vnet_name" {
  description = "Name of the existing virtual network. Used by the azurerm_virtual_network data source for the DNS zone VNet link. Defaults to the value from the deployment contract."
  type        = string
  default     = "vnet-web-platform-dev"
}
