# Nerdio Manager – Scripted Actions

A curated collection of PowerShell scripts for [Nerdio Manager](https://getnerdio.com/) Scripted Actions,
targeting **Azure Virtual Desktop (AVD)** and **Windows 365** environments.

The scripts automate common operational tasks — image preparation, session-host configuration, Azure
resource provisioning, and self-healing shell applications — following Nerdio's built-in conventions for
metadata headers, user-defined variables, and injected runtime context.

> **Audience:** Nerdio administrators and PowerShell engineers who want to extend or customise their AVD/W365
> environment using Nerdio Scripted Actions.

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Repository Structure](#repository-structure)
3. [Importing Scripts into Nerdio Manager](#importing-scripts-into-nerdio-manager)
4. [Scripted Actions Conventions](#scripted-actions-conventions)
   - [Metadata Headers](#metadata-headers)
   - [User Variables Block](#user-variables-block)
   - [Execution Modes](#execution-modes)
5. [Injected Variables Reference](#injected-variables-reference)
6. [Contributing](#contributing)
7. [License](#license)

---

## Prerequisites

| Requirement | Notes |
|---|---|
| **Nerdio Manager for Enterprise** | The scripts target the Nerdio Manager scripted-actions engine. Community/MSP editions may differ. |
| **Az PowerShell module** | Required for `azure-runbooks/` scripts. Install via `Install-Module Az`. |
| **PSFramework module** | Used for structured logging in `deployment-scripts/` and `windows-scripts/`. Install via `Install-Module PSFramework`. |
| **Azure Automation account** | Runbooks in `azure-runbooks/` execute inside an Azure Automation account linked to Nerdio Manager. |
| **Appropriate RBAC permissions** | Service principals / Managed Identities used by Nerdio must hold the roles required by each script (e.g. *Contributor* on the target resource group for provisioning scripts). |

---

## Repository Structure

```
.
├── azure-runbooks/          # Azure Automation Runbooks — run in Azure, not on the VM
├── windows-scripts/         # Session-host scripts — run directly on AVD/W365 VMs
├── deployment-scripts/      # Image-build scripts — run during Nerdio image creation
├── shellapps-scripts/       # Shell Applications — Detect / Install / Uninstall pattern
└── additional-scripts/      # Standalone utilities called by other scripts
```

### `azure-runbooks/`

Scripts executed by **Azure Automation** in the context of Nerdio Manager.
They provision or configure Azure resources (storage accounts, managed identities, private endpoints, etc.)
using Az PowerShell cmdlets.

- Runtime context: Azure Automation runbook worker
- Key injected variable: `$KeyVaultName` (Nerdio's Key Vault, used to derive subscription/resource-group context)
- Typical modules: `Az.Accounts`, `Az.KeyVault`, `Az.Storage`, `Az.ManagedServiceIdentity`

### `windows-scripts/`

Scripts executed **directly on session hosts** (AVD or W365 VMs) as Nerdio Scripted Actions targeting
individual machines or pools.

- Runtime context: SYSTEM / admin session on the VM
- Key injected variable: `$SecureVars` (HashTable of Nerdio Secure Variables)
- Typical use cases: registry configuration, FSLogix management, LAPS reset, package installation

### `deployment-scripts/`

Scripts that run during **Nerdio image creation** (VM image builder workflow).
They prepare reference images: tattoo build metadata, disable shutdown, install baseline packages.

- Runtime context: Image-build VM
- Key environment variables: `$env:InstallLogDir`, `$env:InstallDir`, `$env:ScriptDir`
- Logging: PSFramework `logfile` provider (CMTrace format) writing to `$env:InstallLogDir`

### `shellapps-scripts/`

**Shell Applications** — Nerdio's mechanism for deploying and managing software on session hosts.
Each Shell App is a folder containing three scripts that implement a standard lifecycle:

| File | Purpose |
|---|---|
| `Detect.ps1` | Returns `$true` if the correct version is already installed; `$false` otherwise |
| `Install.ps1` | Installs or upgrades the application |
| `Uninstall.ps1` | Removes the application |

All three scripts receive a `$Context` runtime object injected by Nerdio (see [Injected Variables Reference](#injected-variables-reference)).

### `additional-scripts/`

Standalone PowerShell utilities that are **called by other scripts** (e.g. from blob storage during
image build). Not intended to be imported into Nerdio directly.

---

## Importing Scripts into Nerdio Manager

1. In Nerdio Manager, navigate to **Scripted Actions** (under *Settings* or *Automation*, depending on your version).
2. Click **Add** → **From file** (or paste the script content directly).
3. Nerdio reads the `#name:`, `#description:`, `#tags:`, and `#execution mode:` headers automatically.
4. Any `<# Variables: { … } #>` block is parsed and rendered as a UI form so operators can supply
   values at run-time without editing the script.
5. Assign the Scripted Action to a host pool, desktop image, or run it on demand.

> **Tip:** Scripts in `azure-runbooks/` must be imported as *Azure Runbook* type Scripted Actions.
> Scripts in `windows-scripts/` and `deployment-scripts/` are imported as *Script* type actions.
> Scripts in `shellapps-scripts/` are imported as *Shell App* bundles.

---

## Scripted Actions Conventions

### Metadata Headers

Every script begins with a set of comment-line headers that Nerdio Manager parses:

```powershell
#name: My Script Name
#description: A short description of what this script does.
#execution mode: Combined
#tags: tag1, tag2
```

| Header | Required | Description |
|---|---|---|
| `#name:` | Recommended | Human-readable display name shown in the Nerdio UI |
| `#description:` | Recommended | Short description of the script's purpose |
| `#execution mode:` | Yes | Controls how the script runs against multiple hosts (see below) |
| `#tags:` | Optional | Comma-separated tags for filtering/categorisation |

An optional `<# Notes: … #>` block can provide extended documentation that is visible in the Nerdio UI
but not surfaced as parameters.

### User Variables Block

Scripts declare user-configurable parameters in a structured JSON comment block:

```powershell
<# Variables:
{
  "StorageAccountName": {
    "Description": "Name of the storage account to be created.",
    "IsRequired": true
  },
  "SkuName": {
    "Description": "SKU of the storage account.",
    "IsRequired": true,
    "DefaultValue": "Standard_ZRS"
  }
}
#>
```

Nerdio renders each key as a labelled input field in the run dialog. The variable is injected into the
script scope with the supplied value at execution time.

Supported field properties:

| Property | Type | Description |
|---|---|---|
| `Description` | string | Label / tooltip shown in the UI |
| `IsRequired` | bool | Whether the operator must supply a value |
| `DefaultValue` | string | Pre-filled value |

### Execution Modes

The `#execution mode:` header controls how Nerdio distributes the script across a host pool:

| Mode | Behaviour |
|---|---|
| `Combined` | The script runs **once** against the entire host pool (or is not VM-targeted). Suitable for Azure resource operations or pool-wide configuration. |
| `Individual` | The script runs **once per session host** in parallel. Nerdio injects `$AzureSubscriptionId`, `$AzureResourceGroupName`, and `$AzureVMName` for each target. |
| `IndividualWithRestart` (or `Individual with restart`) | Same as `Individual`, but Nerdio restarts each session host after the script completes. Useful for changes that require a reboot to take effect. |

---

## Injected Variables Reference

Nerdio injects variables into the script scope at runtime depending on the execution context.

### Azure Runbooks (`azure-runbooks/`)

| Variable | Type | Description |
|---|---|---|
| `$KeyVaultName` | `string` | Name of the Nerdio-managed Azure Key Vault. Used to resolve subscription, resource group, and location. Pattern: `<prefix>-<env>-<region>-<id>-kv` |

### Windows / Deployment Scripts (`windows-scripts/`, `deployment-scripts/`)

| Variable | Type | Description |
|---|---|---|
| `$SecureVars` | `HashTable` | Key-value store of Nerdio Secure Variables. Values are typically JSON strings that can be deserialized with `ConvertFrom-Json`. Example: `$SecureVars.DeployStorageAccount \| ConvertFrom-Json` |
| `$AzureSubscriptionId` | `string` | Azure subscription ID of the target VM *(Individual mode only)* |
| `$AzureResourceGroupName` | `string` | Resource group of the target VM *(Individual mode only)* |
| `$AzureVMName` | `string` | Name of the target VM *(Individual mode only)* |

### Deployment Scripts — Environment Variables

| Variable | Description |
|---|---|
| `$env:InstallLogDir` | Directory for log files written during image build |
| `$env:InstallDir` | Base installation directory on the image VM |
| `$env:ScriptDir` | Directory where scripts are staged during image build |

### Shell Apps (`shellapps-scripts/`)

All three lifecycle scripts (`Detect.ps1`, `Install.ps1`, `Uninstall.ps1`) receive a `$Context` object:

| Member | Type | Description |
|---|---|---|
| `$Context.Log(message)` | method | Writes a message to the Nerdio Shell App execution log |
| `$Context.GetAttachedBinary(version)` | method | Returns the local path of the binary attached to this Shell App version |
| `$Context.TargetVersion` | `string` | The version string configured for the current Shell App deployment |

---

## Contributing

### Adding a New Script

1. **Fork** this repository and create a feature branch.
2. Place your script in the appropriate directory (see [Repository Structure](#repository-structure)).
3. Add the required metadata headers at the top of the file:
   ```powershell
   #name: My New Script
   #description: What this script does.
   #execution mode: Combined
   #tags: your-tag
   ```
4. Declare any user parameters in a `<# Variables: { … } #>` block.
5. Use `$ErrorActionPreference = 'Stop'` and wrap risky operations in `try/catch` blocks.
6. For scripts that write log files, use **PSFramework** (`Write-PSFMessage`) with the `logfile` provider
   pointing to `$env:InstallLogDir` — consistent with the existing `deployment-scripts/` pattern.
7. Open a Pull Request against `main` with a clear description of what the script does and why.

### Code Style Guidelines

- Use single quotes for string literals unless interpolation is needed.
- Prefer `[System.Collections.ArrayList]` or typed arrays over untyped arrays for performance.
- Avoid hard-coded resource names — surface them as `Variables:` parameters or read them from `$SecureVars`.
- Do not commit credentials, SAS tokens, or subscription IDs.

---

## License

See the [LICENSE](LICENSE) file for details.
