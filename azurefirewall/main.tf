terraform {
    required_providers {
        azurerm = {
            source = "hashicorp/azurerm"
        }        
    }
}

provider "azurerm" {
    features {}
    subscription_id = var.sub
    tenant_id = var.tenant
    skip_provider_registration = true
}

resource "azurerm_resource_group" "rg-azure-firewall" {
    name = "azurefirewall-${var.eonid}-${var.environment}-${var.seq}"
    location = var.location
    tags = {
        eonid = var.eonid
        generator = "terraform"
    }
  
}