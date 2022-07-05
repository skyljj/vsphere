resource "azurerm_network_security_group" "nsg" {
    name                = "test-nsg"
    location            = var.region
    resource_group_name = var.resource_group_name
    tags                = var.tags
}