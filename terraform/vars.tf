variable "domain_config_file" {
  description = "Path to the domain configuration file"
  type        = string
  default     = "../config/domain-config.yml"
}

variable "accounts_config_file" {
  description = "Path to the file with the local administrator account of the workstations"
  type        = string
  default     = "../config/account_ansible.yml"
}

variable "domain_accounts_config_file" {
  description = "Path to the file with the domain accounts"
  type        = string
  default     = "../config/account_domain.yml"
}

variable "prefix" {
  description = "Prefix for the names of the network resources"
  type        = string
  default     = "ad-lab"
}

variable "servers_subnet_cidr" {
  description = "CIDR to use for the Servers subnet"
  type        = string
  default     = "10.0.4.0/24"
}

variable "workstations_subnet_cidr" {
  description = "CIDR to use for the Workstations subnet"
  type        = string
  default     = "10.0.5.0/24"
}

variable "region" {
  description = "Azure region in which resources should be created. See https://azure.microsoft.com/explore/global-infrastructure/geographies/"
  type        = string
  default     = "UK South"
}

variable "resource_group" {
  description = "Resource group in which resources should be created. Will automatically be created and should not exist prior to running Terraform"
  type        = string
  default     = "ad-domtest-lab"
}

variable "dc_vm_size" {
  description = "Size of the Domain Controller VM. Must support Trusted Launch. See https://learn.microsoft.com/azure/virtual-machines/sizes/overview"
  type        = string
  default     = "Standard_D2s_v5"
}

variable "workstations_vm_size" {
  description = "Size of the workstations VMs. Must support Windows 11 and Trusted Launch. See https://learn.microsoft.com/azure/virtual-machines/sizes/overview"
  type        = string
  default     = "Standard_D2s_v5"
}
