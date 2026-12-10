variable "resource_group_name" {
  description = "Contract value 'resource_group_name'."
  type        = string
}

variable "location" {
  description = "Contract value 'location'."
  type        = string
}

variable "vnet_id" {
  description = "Contract value 'vnet_id'."
  type        = string
}

variable "private_endpoints_subnet_id" {
  description = "Contract value 'private_endpoints_subnet_id'."
  type        = string
}

variable "backend_web_app_id" {
  description = "Contract value 'backend_web_app_id'."
  type        = string
}

variable "backend_web_app_name" {
  description = "Contract value 'backend_web_app_name'."
  type        = string
}

variable "vnet_name" {
  description = "Name of the existing virtual network to link the private DNS zone to. Matches the contract value 'vnet_name' (vnet-web-platform-dev)."
  type        = string
  default     = "vnet-web-platform-dev"
}
