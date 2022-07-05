resource "azurerm_route_table" "rt-azure_firewall_subnet" {
  name                          = "azurefirewall-firewallsubnet-rt-001"
  location                      = var.location
  resource_group_name           = azurerm_resource_group.rg-azure-firewall.name
}

resource "azurerm_route" "default" {
  name                = "default"
  resource_group_name = azurerm_resource_group.rg-azure-firewall.name
  route_table_name    = azurerm_route_table.rt-azure_firewall_subnet.name
  address_prefix      = "0.0.0.0/0"
  next_hop_type       = "Internet"
}