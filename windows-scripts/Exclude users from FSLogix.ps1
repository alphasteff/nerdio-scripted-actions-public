#name: Exclude users from FSLogix
#description: Exclude user from FSLogix Romaing Profile.
#execution mode: Combined
#tags: beckmann.ch

<# Notes:

Use this script to exclude the local administrator from Romaing Profile.

#>

$ErrorActionPreference = 'Stop'

function Test-ValidLocalPrincipal {
    param([string]$Name)
    # Allow: domain\user, user@domain, plain username, SID format
    return ($Name -match '^[a-zA-Z0-9][a-zA-Z0-9\s\._\-\\@]{0,254}$') -and ($Name.Length -le 256)
}

$exclude = @()

If (![string]::IsNullOrEmpty($SecureVars.LocalAdministrator)) {
    $localAdministrator = $SecureVars.LocalAdministrator.Split(",").Trim()
    $exclude += $localAdministrator
}

If (![string]::IsNullOrEmpty($SecureVars.FSLogixExcludeList)) {
    $excludedList = $SecureVars.FSLogixExcludeList.Split(",").Trim()
    $exclude += $excludedList
}

try {
    Write-Output ("Add users to Exclude Groups: " + ($exclude | Out-String))
    $validatedExclude = $exclude | Where-Object {
        if (Test-ValidLocalPrincipal -Name $_) { $true }
        else { Write-Output "Skipping invalid principal name: '$_'"; $false }
    }
    if ($validatedExclude.Count -gt 0) {
        Add-LocalGroupMember -Group "FSLogix ODFC Exclude List" -Member $validatedExclude -ErrorAction SilentlyContinue
        Add-LocalGroupMember -Group "FSLogix Profile Exclude List" -Member $validatedExclude -ErrorAction SilentlyContinue
    }

} catch {
    $ErrorActionPreference = 'Continue'
    Write-Output "Encountered error. $_"
    Throw $_
}
