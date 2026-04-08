#name: Exclude and Include FSLogix users
#description: Exclude and Include user for FSLogix Romaing Profile.
#execution mode: Combined
#tags: beckmann.ch

<# Notes:

Use this script to exclude the local administrator from Romaing Profile. You can also exclude other users by adding them to the ExcludeList.
It is also possible to include users by adding them to the IncludeList.

#>

$ErrorActionPreference = 'Stop'

function Test-ValidLocalPrincipal {
    param([string]$Name)
    # Allow: domain\user, user@domain, plain username, SID format
    return ($Name -match '^[a-zA-Z0-9][a-zA-Z0-9\s\._\-\\@]{0,254}$') -and ($Name.Length -le 256)
}

$exclude = @()
$include = @()

If (![string]::IsNullOrEmpty($SecureVars.LocalAdministrator)) {
    $localAdministrator = $SecureVars.LocalAdministrator.Split(",").Trim()
    $exclude += $localAdministrator
}

If (![string]::IsNullOrEmpty($SecureVars.FSLogixExcludeList)) {
    $excludedList = $SecureVars.FSLogixExcludeList.Split(",").Trim()
    $exclude += $excludedList
}

If (![string]::IsNullOrEmpty($SecureVars.FSLogixIncludeList)) {
    $includeList = $SecureVars.FSLogixIncludeList.Split(",").Trim()
    $include += $includeList
}

Write-Output ("Exclude users: " + ($exclude | Out-String))
Write-Output ("Include users: " + ($include | Out-String))

If (![string]::IsNullOrEmpty($exclude)) {
    Write-Output ("Add users to Exclude Groups: " + ($exclude | Out-String))
    try {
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
    Write-Output ("Add users to Exclude Groups: success")
}

If (![string]::IsNullOrEmpty($include)) {
    Write-Output ("Remove users from Include Groups: NT AUTHORITY\Everyone")
    try {
        Remove-LocalGroupMember -Group "FSLogix ODFC Include List" -Member @('NT AUTHORITY\Everyone') -ErrorAction SilentlyContinue
        Remove-LocalGroupMember -Group "FSLogix Profile Include List" -Member @('NT AUTHORITY\Everyone') -ErrorAction SilentlyContinue
    } catch {
        $ErrorActionPreference = 'Continue'
        Write-Output "Encountered error. $_"
        Throw $_
    }
    Write-Output ("Remove users from Include Groups: success")

    Write-Output ("Add users to Include Groups: " + ($include | Out-String))
    try {
        $validatedInclude = $include | Where-Object {
            if (Test-ValidLocalPrincipal -Name $_) { $true }
            else { Write-Output "Skipping invalid principal name: '$_'"; $false }
        }
        if ($validatedInclude.Count -gt 0) {
            Add-LocalGroupMember -Group "FSLogix ODFC Include List" -Member $validatedInclude -ErrorAction SilentlyContinue
            Add-LocalGroupMember -Group "FSLogix Profile Include List" -Member $validatedInclude -ErrorAction SilentlyContinue
        }

    } catch {
        $ErrorActionPreference = 'Continue'
        Write-Output "Encountered error. $_"
        Throw $_
    }
    Write-Output ("Add users to Include Groups: success")
}
