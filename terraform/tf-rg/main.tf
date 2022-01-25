provider "azurerm"{
  features {}
  subscription_id = var.sub_id
}


resource "azurerm_resource_group" "capsule" {
  name     = format("eon%s-%s-%s-rg",var.eonid,lookup(var.region_short_code,var.location),var.name)
  location = var.location
  tags = var.additional_tags
}

resource "azurerm_role_assignment" "rbac_rg" {
    count = length(var.roles)
    scope = azurerm_resource_group.capsule.id
    role_definition_name = var.roles[count.index].role
    principal_id  = var.roles[count.index].id
}