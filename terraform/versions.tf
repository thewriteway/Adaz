terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "5.16.0"
    }
    http = {
      source  = "hashicorp/http"
      version = "3.6.3"
    }
    time = {
      source  = "hashicorp/time"
      version = "0.14.2"
    }
  }
}

# Uses the default subscription of "az login".
# To use another one, set the ARM_SUBSCRIPTION_ID environment variable.
provider "azurerm" {
  features {}
  resource_provider_registrations = "core"
}
