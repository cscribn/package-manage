function Wait-StoreAppInstallCompletion {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [object]$InstallItem,

        [Parameter(Mandatory=$false)]
        [int]$TimeoutSeconds = 600,

        [Parameter(Mandatory=$false)]
        [datetime]$Deadline,

        [Parameter(Mandatory=$false)]
        [int]$PollIntervalSeconds = 2
    )

    if (-not $PSBoundParameters.ContainsKey('Deadline')) {
        $Deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    }

    while ($true) {
        $Status = $InstallItem.GetCurrentStatus()
        $State = [string]$Status.InstallState
        if ($State -eq 'Completed') {
            return $State
        }
        if ($State -in @('Error', 'Canceled')) {
            throw "Microsoft Store operation failed with state '$State'. ErrorCode: $($Status.ErrorCode)"
        }
        if ((Get-Date) -ge $Deadline) {
            throw "Timed out waiting for Microsoft Store operation. Last state: '$State'."
        }
        Start-Sleep -Seconds $PollIntervalSeconds
    }
}

function Invoke-StoreAppInstallInWindowsPowerShell {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [string]$ProductId,

        [Parameter(Mandatory=$true)]
        [string]$SkuId,

        [Parameter(Mandatory=$false)]
        [int]$TimeoutSeconds = 600
    )

    Set-StrictMode -Version 2.0
    $ErrorActionPreference = 'Stop'

    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    [Windows.ApplicationModel.Store.Preview.InstallControl.AppInstallManager, Windows.ApplicationModel, ContentType=WindowsRuntime] | Out-Null
    [Windows.ApplicationModel.Store.Preview.InstallControl.AppInstallItem, Windows.ApplicationModel, ContentType=WindowsRuntime] | Out-Null

    $AsTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
        $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
    } | Select-Object -First 1

    $Deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    $Manager = New-Object Windows.ApplicationModel.Store.Preview.InstallControl.AppInstallManager
    $Operation = $Manager.StartAppInstallAsync($ProductId, $SkuId, $false, $false)
    $Task = $AsTask.MakeGenericMethod([Windows.ApplicationModel.Store.Preview.InstallControl.AppInstallItem]).Invoke($null, @($Operation))
    $RemainingMilliseconds = [int][Math]::Max(0, ($Deadline - (Get-Date)).TotalMilliseconds)
    if (-not $Task.Wait($RemainingMilliseconds)) {
        throw "Timed out starting Microsoft Store installation for '$ProductId'."
    }

    $InstallItem = $Task.Result
    if ($null -eq $InstallItem) {
        throw "Microsoft Store returned no installation for '$ProductId'."
    }

    return Wait-StoreAppInstallCompletion -InstallItem $InstallItem -Deadline $Deadline
}

function Install-StoreAppPackage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory=$true)]
        [ValidatePattern('^[A-Z0-9]+$')]
        [string]$ProductId,

        [Parameter(Mandatory=$true)]
        [ValidatePattern('^[A-Z0-9]+$')]
        [string]$SkuId,

        [Parameter(Mandatory=$false)]
        [int]$TimeoutSeconds = 600
    )

    $ModulePath = $PSCommandPath
    $Session = New-PSSession -UseWindowsPowerShell
    try {
        $State = Invoke-Command -Session $Session -ScriptBlock {
            param($ProductId, $SkuId, $TimeoutSeconds, $ModulePath)
            Import-Module $ModulePath -Force
            Invoke-StoreAppInstallInWindowsPowerShell -ProductId $ProductId -SkuId $SkuId -TimeoutSeconds $TimeoutSeconds
        } -ArgumentList $ProductId, $SkuId, $TimeoutSeconds, $ModulePath

        Write-Information "Microsoft Store package '$ProductId' completed with state '$State'."
        return $State
    } finally {
        if ($Session) {
            $Session | Remove-PSSession
        }
    }
}

Export-ModuleMember -Function *
