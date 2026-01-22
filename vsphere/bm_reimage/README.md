# BM Reimage Ansible Role

This Ansible role automates the Bare Metal (BM) OS reimage process using iDRAC API.

## Overview

The role performs the following workflow:
1. **Pre-check**: Validates required inputs (hostname, target OS version, etc.)
2. **Backup Network Config**: Backs up network adapter configuration to `/d/d1`
3. **Get iDRAC Info**: Resolves iDRAC IP via DNS and retrieves MAC address from iDRAC API
4. **Infoblox Integration**: Adds the MAC address to Infoblox DHCP filter based on OS version
5. **Configure PXE Boot**: Configures server to boot from first network adapter (PXE) via iDRAC
6. **Reboot**: Reboots the server via iDRAC

## Requirements

- Ansible >= 2.9
- Python >= 3.6
- Access to the bare metal server (SSH)
- Access to iDRAC (Redfish API)
- DNS resolution for `<hostname>-oob.linux.local`
- Access to Infoblox API

## Role Variables

### Required Variables

- `hostname`: Hostname of the bare metal server
- `target_os_version`: Target OS version (e.g., "rhel-8", "ubuntu-20.04")
- `idrac_username`: iDRAC username
- `idrac_password`: iDRAC password
- `infoblox_hostname`: Infoblox server hostname/IP
- `infoblox_username`: Infoblox username
- `infoblox_password`: Infoblox password

### Optional Variables

- `oob_domain`: OOB domain suffix (default: "oob.linux.local")
- `backup_dir`: Directory for network config backup (default: "/d/d1")
- `idrac_validate_certs`: Validate iDRAC SSL certificates (default: false)
- `infoblox_validate_certs`: Validate Infoblox SSL certificates (default: false)

## Usage

### Basic Example

```yaml
---
- hosts: bm-server
  gather_facts: true
  roles:
    - bm_reimage
  vars:
    hostname: "server01"
    target_os_version: "rhel-8"
    idrac_username: "root"
    idrac_password: "{{ vault_idrac_password }}"
    infoblox_hostname: "infoblox.example.com"
    infoblox_username: "admin"
    infoblox_password: "{{ vault_infoblox_password }}"
```

### Advanced Example with Custom Settings

```yaml
---
- hosts: bm-server
  gather_facts: true
  roles:
    - bm_reimage
  vars:
    hostname: "prod-server-01"
    target_os_version: "ubuntu-22.04"
    idrac_username: "admin"
    idrac_password: "{{ vault_idrac_password }}"
    idrac_validate_certs: true
    oob_domain: "oob.linux.local"
    backup_dir: "/d/d1"
    infoblox_hostname: "infoblox.example.com"
    infoblox_username: "admin"
    infoblox_password: "{{ vault_infoblox_password }}"
    infoblox_validate_certs: true
```

## OS Version Mapping

The role includes default mappings for common OS versions to Infoblox DHCP filter names:

- `rhel-8` → `rhel8-pxe-filter`
- `rhel-9` → `rhel9-pxe-filter`
- `ubuntu-20.04` → `ubuntu2004-pxe-filter`
- `ubuntu-22.04` → `ubuntu2204-pxe-filter`
- `windows-2022` → `windows2022-pxe-filter`
- `windows-2019` → `windows2019-pxe-filter`

You can override these mappings by setting `os_version_mapping` variable.

## Workflow Details

### 1. Backup Network Configuration
- Backs up network configuration files to `/d/d1`
- Includes: ifcfg files, netplan configs, NetworkManager configs
- Also backs up `ip addr`, `ip link`, and `ip route` output

### 2. iDRAC IP Resolution
- Uses `nslookup` to resolve `<hostname>-oob.linux.local`
- Falls back to `dig` if nslookup fails
- Requires DNS to be properly configured

### 3. MAC Address Retrieval
- Authenticates with iDRAC using Redfish API
- Retrieves first network adapter MAC address
- Uses iDRAC session token for subsequent API calls

### 4. Infoblox Integration
- Formats MAC address (removes colons, uppercase)
- Maps OS version to DHCP filter name
- Adds MAC address to Infoblox DHCP filter

### 5. PXE Boot Configuration
- Configures boot source override to PXE
- Sets boot mode to UEFI
- Configures one-time boot (BootSourceOverrideEnabled: "Once")

### 6. Server Reboot
- Sends graceful restart command via iDRAC
- Server will boot from PXE on next boot

## Error Handling

The role includes comprehensive error handling:
- Input validation in `precheck.yml`
- DNS resolution failure handling
- iDRAC authentication error handling
- Infoblox API error handling
- Detailed error messages for troubleshooting

## Logging

The role provides detailed logging at each step:
- Pre-check completion
- Backup location
- iDRAC IP resolution
- MAC address retrieval
- Infoblox MAC address registration
- Boot configuration changes
- Reboot initiation

## Dependencies

None

## License

Proprietary

## Author Information

BM Automation Team
