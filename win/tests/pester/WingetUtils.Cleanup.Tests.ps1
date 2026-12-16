[CmdletBinding()]
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$modulePath = Join-Path $PSScriptRoot '..\..\src\Private\WingetUtils.psm1'
Import-Module $modulePath -Force

Describe 'WinGet older package cleanup: exact old version' {
    It 'uninstalls an older version of the target package by exact version' {
        InModuleScope WingetUtils {
            $script:UninstallCalls = @()
            Mock Get-WinGetInstalledPackagesForCleanup {
                return @(
                    [pscustomobject]@{ Id = 'FlorianHeidenreich.Mp3tag'; Name = 'Mp3tag'; Version = '3.38.0'; Source = 'winget' }
                    [pscustomobject]@{ Id = 'FlorianHeidenreich.Mp3tag'; Name = 'Mp3tag'; Version = '3.37.1'; Source = 'winget' }
                    [pscustomobject]@{ Id = 'MSIX\35795FlorianHeidenreich.Mp3tag.ShellExtension_3.38.0.100_x64__hyhc94k68ebpm'; Name = 'Mp3tag Shell Extension'; Version = '3.38.0.100'; Source = 'winget' }
                )
            }
            Mock Invoke-WinGetUninstall {
                param($Id, $Version, [switch]$AllVersions)
                $script:UninstallCalls += [pscustomobject]@{ Id = $Id; Version = $Version; AllVersions = [bool]$AllVersions }
                return [pscustomobject]@{ Success = $true; ExitCode = 0; Output = '' }
            }

            Remove-OldWinGetPackageVersions -Id 'FlorianHeidenreich.Mp3tag' -IsDynamic $false

            Assert-MockCalled Invoke-WinGetUninstall -Times 1 -Exactly
            $call = @($script:UninstallCalls)[0]
            if ($call.Id -ne 'FlorianHeidenreich.Mp3tag' -or $call.Version -ne '3.37.1' -or $call.AllVersions) {
                throw "Expected a version-specific uninstall of 3.37.1, but got Id='$($call.Id)' Version='$($call.Version)' AllVersions=$($call.AllVersions)."
            }
        }
    }
}

Describe 'WinGet older package cleanup: preserves target package' {
    It 'never removes the target package when a stale family package has a higher version' {
        InModuleScope WingetUtils {
            $script:UninstallCalls = @()
            Mock Get-WinGetInstalledPackagesForCleanup {
                return @(
                    [pscustomobject]@{ Id = 'EclipseAdoptium.Temurin.27.JDK'; Name = 'Temurin 27'; Version = '27.0.1'; Source = 'winget' }
                    [pscustomobject]@{ Id = 'EclipseAdoptium.Temurin.28.JDK'; Name = 'Temurin 28'; Version = '28.0.1'; Source = 'winget' }
                )
            }
            Mock Invoke-WinGetUninstall {
                param($Id, $Version, [switch]$AllVersions)
                $script:UninstallCalls += [pscustomobject]@{ Id = $Id; Version = $Version; AllVersions = [bool]$AllVersions }
                return [pscustomobject]@{ Success = $true; ExitCode = 0; Output = '' }
            }

            Remove-OldWinGetPackageVersions -Id 'EclipseAdoptium.Temurin.27.JDK' -IsDynamic $true -Like '*JDK*'

            Assert-MockCalled Invoke-WinGetUninstall -Times 1 -Exactly
            $call = @($script:UninstallCalls)[0]
            if ($call.Id -ne 'EclipseAdoptium.Temurin.28.JDK' -or -not $call.AllVersions) {
                throw "Expected only the stale family package to be removed with all versions, but got Id='$($call.Id)' AllVersions=$($call.AllVersions)."
            }
        }
    }
}

Describe 'WinGet older package cleanup: uncomparable versions' {
    It 'does not remove target versions it cannot prove are older' {
        InModuleScope WingetUtils {
            Mock Get-WinGetInstalledPackagesForCleanup {
                return @(
                    [pscustomobject]@{ Id = 'Example.Package'; Name = 'Example'; Version = 'not-a-version'; Source = 'winget' }
                    [pscustomobject]@{ Id = 'Example.Package'; Name = 'Example'; Version = 'also-not-a-version'; Source = 'winget' }
                )
            }
            Mock Invoke-WinGetUninstall { throw 'Uninstall should not run when versions cannot be compared.' }

            Remove-OldWinGetPackageVersions -Id 'Example.Package' -IsDynamic $false

            Assert-MockCalled Invoke-WinGetUninstall -Times 0 -Exactly
        }
    }
}

Describe 'WinGet older package cleanup: companion MSIX package' {
    It 'does not uninstall a companion MSIX package for a fixed ID install' {
        InModuleScope WingetUtils {
            Mock Get-WinGetInstalledPackagesForCleanup {
                return @(
                    [pscustomobject]@{ Id = 'FlorianHeidenreich.Mp3tag'; Name = 'Mp3tag'; Version = '3.37.1'; Source = 'winget' }
                    [pscustomobject]@{ Id = 'MSIX\35795FlorianHeidenreich.Mp3tag.ShellExtension_3.37.1.100_x64__hyhc94k68ebpm'; Name = 'Mp3tag Shell Extension'; Version = '3.37.1.100'; Source = 'winget' }
                )
            }
            Mock Invoke-WinGetUninstall { throw 'Companion MSIX package must not be uninstalled.' }

            Remove-OldWinGetPackageVersions -Id 'FlorianHeidenreich.Mp3tag' -IsDynamic $false

            Assert-MockCalled Invoke-WinGetUninstall -Times 0 -Exactly
        }
    }
}

Describe 'WinGet older package cleanup: version-specific uninstall command' {
    It 'builds a version-specific uninstall command without all-versions' {
        InModuleScope WingetUtils {
            $script:CapturedArguments = $null
            Mock Invoke-WinGetCommand {
                param([string[]]$Arguments)
                $script:CapturedArguments = $Arguments
                return [pscustomobject]@{ Success = $true; ExitCode = 0; Output = '' }
            }

            Invoke-WinGetUninstall -Id 'Example.Package' -Version '1.2.3' | Out-Null

            $arguments = @($script:CapturedArguments)
            if (($arguments -join ' ') -ne 'uninstall -e --accept-source-agreements --id Example.Package --version 1.2.3') {
                throw "Unexpected uninstall arguments: '$($arguments -join ' ')'."
            }
            if ($arguments -contains '--all-versions') {
                throw 'Version-specific uninstall must not pass --all-versions.'
            }
        }
    }
}

