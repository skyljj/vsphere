resource "azurerm_public_ip" "pip-azure_firewall" {
  name                = "azurefirewall-pip-001"
  resource_group_name = azurerm_resource_group.rg-azure-firewall.name
  location            = var.location
  allocation_method   = "Static"
  sku = "Standard"
}

resource "azurerm_firewall" "fw-azure_firewall" {
  name                = "azurefirewall-dev-001"
  location            = var.location
  resource_group_name = azurerm_resource_group.rg-azure-firewall.name
  sku_name            = "AZFW_VNet"
  sku_tier            = "Standard"

  ip_configuration {
    name                 = "configuration"
    subnet_id            = azurerm_subnet.sn-azure_firewall.id
    public_ip_address_id = azurerm_public_ip.pip-azure_firewall.id
  }
}