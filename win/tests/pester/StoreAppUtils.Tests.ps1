[CmdletBinding()]
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$modulePath = Join-Path $PSScriptRoot '..\..\src\Private\StoreAppUtils.psm1'
Import-Module $modulePath -Force

function New-FakeInstallItem {
    param(
        [Parameter(Mandatory=$true)]
        [string[]]$States,

        [Parameter(Mandatory=$false)]
        [string]$ErrorCode = ''
    )

    $Queue = [System.Collections.Generic.Queue[string]]::new()
    foreach ($State in $States) {
        $Queue.Enqueue($State)
    }

    $Item = [pscustomobject]@{
        StateQueue = $Queue
        ErrorCode = $ErrorCode
    }
    $Item | Add-Member -MemberType ScriptMethod -Name GetCurrentStatus -Value {
        $CurrentState = if ($this.StateQueue.Count -gt 0) { $this.StateQueue.Dequeue() } else { 'Pending' }
        [pscustomobject]@{
            InstallState = $CurrentState
            ErrorCode = if ($CurrentState -eq 'Error') { $this.ErrorCode } else { $null }
        }
    }

    return $Item
}


Describe 'Store app installation' {
    It 'returns after pending states reach Completed' {
        $item = New-FakeInstallItem -States @('Pending', 'Starting', 'Downloading', 'Installing', 'Completed')
        $state = Wait-StoreAppInstallCompletion -InstallItem $item -TimeoutSeconds 30 -PollIntervalSeconds 0
        if ($state -ne 'Completed') {
            throw "Expected Completed state, got '$state'."
        }
    }

    It 'throws when the install ends in Error' {
        $item = New-FakeInstallItem -States @('Error') -ErrorCode '0x80070005'
        $message = $null
        try {
            Wait-StoreAppInstallCompletion -InstallItem $item -TimeoutSeconds 30 -PollIntervalSeconds 0
        } catch {
            $message = $_.Exception.Message
        }

        if (-not $message -or $message -notmatch "state 'Error'" -or $message -notmatch '0x80070005') {
            throw "Expected Error state details, got '$message'."
        }
    }

    It 'throws when the install is Canceled' {
        $item = New-FakeInstallItem -States @('Canceled')
        $message = $null
        try {
            Wait-StoreAppInstallCompletion -InstallItem $item -TimeoutSeconds 30 -PollIntervalSeconds 0
        } catch {
            $message = $_.Exception.Message
        }

        if (-not $message -or $message -notmatch "state 'Canceled'") {
            throw "Expected Canceled state details, got '$message'."
        }
    }

    It 'throws when the timeout elapses while still pending' {
        $item = New-FakeInstallItem -States @('Pending')
        $message = $null
        try {
            Wait-StoreAppInstallCompletion -InstallItem $item -TimeoutSeconds 0 -PollIntervalSeconds 0
        } catch {
            $message = $_.Exception.Message
        }

        if (-not $message -or $message -notmatch 'Timed out' -or $message -notmatch "Last state: 'Pending'") {
            throw "Expected timeout details, got '$message'."
        }
    }

    It 'passes product and SKU to Windows PowerShell and removes the session on success and failure' {
        Mock New-PSSession -ModuleName StoreAppUtils {
            $ConnectionInfo = [System.Management.Automation.Runspaces.WSManConnectionInfo]::new([Uri]'http://localhost:5985/wsman')
            $RemoteRunspace = [System.Management.Automation.Runspaces.RunspaceFactory]::CreateRunspace($ConnectionInfo)
            $Constructor = [System.Management.Automation.Runspaces.PSSession].GetConstructors([System.Reflection.BindingFlags]'NonPublic,Public,Instance') | Select-Object -First 1
            $Constructor.Invoke(@($RemoteRunspace))
        }
        Mock Invoke-Command -ModuleName StoreAppUtils {
            if ($ArgumentList[2] -eq 1) {
                throw 'install failed'
            }
            return 'Completed'
        }
        Mock Remove-PSSession -ModuleName StoreAppUtils {}

        $result = Install-StoreAppPackage -ProductId '9WZDNCRFHWD2' -SkuId '0010' -TimeoutSeconds 45
        if ($result -ne 'Completed') {
            throw "Expected Completed result, got '$result'."
        }

        Assert-MockCalled Invoke-Command -ModuleName StoreAppUtils -Times 1 -Exactly -ParameterFilter {
            $ArgumentList[0] -eq '9WZDNCRFHWD2' -and $ArgumentList[1] -eq '0010' -and $ArgumentList[2] -eq 45
        }

        $message = $null
        try {
            Install-StoreAppPackage -ProductId '9WZDNCRFHWD2' -SkuId '0010' -TimeoutSeconds 1
        } catch {
            $message = $_.Exception.Message
        }

        if ($message -notmatch 'install failed') {
            throw "Expected install failure, got '$message'."
        }

        Assert-MockCalled Invoke-Command -ModuleName StoreAppUtils -Times 2 -Exactly
        Assert-MockCalled Remove-PSSession -ModuleName StoreAppUtils -Times 2 -Exactly
    }
}
