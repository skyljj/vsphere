resource "azurerm_policy_definition" "deny_unapproved_marketplace_image" {
  lifecycle {
    ignore_changes = [
      metadata
    ]
  }
  name         = "deny_unapproved_marketplace_image"
  policy_type  = "Custom"
  mode         = "All"
  display_name = "deny_unapproved_marketplace_image"
  description = "Deny the creation of an azure vms unless the selected image is in the approved list"

  metadata = <<METADATA
    {
    "category": "_MS_LZ_Compute"
    }
  METADATA

  policy_rule = file("${path.module}/policy_definition.json")

  parameters = file("${path.module}/policy_parameters.json")

  timeouts {
    create = "10m"
    delete = "5m"
  }

}


resource "azurerm_subscription_policy_assignment" "deny_unapproved_img" {
  depends_on = [azurerm_policy_definition.deny_unapproved_marketplace_image]

  name                 = "deny_vm_images"
  subscription_id =    format("/subscriptions/%s",var.management_group_name)
  policy_definition_id = azurerm_policy_definition.deny_unapproved_marketplace_image.id
  description          = "Deny unapproved Marketplace image"
  display_name         = "Deny unapproved Marketplace image"

  parameters = jsonencode(
    {
      effect: {
        value: var.effect
      },
      allowedVMImageOffers: {
        value: var.allowedVMImageOffers
      },
      allowedVMImagePublishers: {
        value: var.allowedVMImagePublishers
      },
      allowedVMImageVersions: {
        value: var.allowedVMImageVersions
      },
      allowedManagedImageOffers: {
        value: var.allowedManagedImageOffers
      },
      allowedManagedImagePublishers: {
        value: var.allowedManagedImagePublishers
      },
      allowedVMImageId: {
        value: var.allowedVMImageId
      }
    }
  )

  not_scopes = var.exceptions

  timeouts {
    create = "10m"
    delete = "5m"
  }

}