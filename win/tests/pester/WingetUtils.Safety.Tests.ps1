[CmdletBinding()]
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$modulePath = Join-Path $PSScriptRoot '..\..\src\Private\WingetUtils.psm1'
Import-Module $modulePath -Force

Describe 'WinGet package ID safety' {
    It 'detects the protected publisher ID after trimming and case normalization' {
        InModuleScope WingetUtils {
            foreach ($Id in @('8wekyb3d8bbwe', '8WEKYB3D8BBWE', ' 8wekyb3d8bbwe ')) {
                if (-not (Test-WinGetProtectedPackageId -Id $Id)) {
                    throw "Expected '$Id' to be classified as a protected package ID."
                }
            }
        }
    }

    It 'allows normal package IDs that are not the protected publisher ID' {
        InModuleScope WingetUtils {
            foreach ($Id in @('Git.Git', 'Microsoft.PowerShell', 'Microsoft.VisualStudioCode', '8wekyb3d8bbwe.extra')) {
                if (Test-WinGetProtectedPackageId -Id $Id) {
                    throw "Expected '$Id' to remain allowed."
                }
            }
        }
    }

    It 'refuses the protected ID for every install type without invoking winget' {
        InModuleScope WingetUtils {
            Mock Invoke-WinGetCommand { throw 'Winget command should not be invoked for a protected package ID.' }
            Mock Get-WinGetInstalledPackagesById { throw 'Installed package lookup should not run for a protected package ID.' }
            Mock Resolve-WinGetDynamicPackageId { throw 'Dynamic ID resolution should not run for a protected package ID.' }
            Mock Resolve-WinGetUnknownPackageId { throw 'Unknown ID resolution should not run for a protected package ID.' }

            $Cases = @(
                @{ Label = 'default'; Parameters = @{ Id = '8wekyb3d8bbwe' } }
                @{ Label = 'FixedId'; Parameters = @{ Id = '8wekyb3d8bbwe'; InstallType = 'FixedId' } }
                @{ Label = 'SkipIfInstalled with mixed case and whitespace'; Parameters = @{ Id = ' 8WEKYB3D8BBWE '; InstallType = 'SkipIfInstalled' } }
                @{ Label = 'DynamicId'; Parameters = @{ Id = '8wekyb3d8bbwe'; InstallType = 'DynamicId'; Like = '*JDK*' } }
                @{ Label = 'UnknownId'; Parameters = @{ Id = '8wekyb3d8bbwe'; InstallType = 'UnknownId' } }
                @{ Label = 'UpgradeOnly'; Parameters = @{ Id = '8wekyb3d8bbwe'; InstallType = 'UpgradeOnly' } }
            )

            foreach ($Case in $Cases) {
                $Parameters = $Case.Parameters
                $CaughtMessage = $null
                try {
                    Install-WinGetPackageClean @Parameters
                }
                catch {
                    $CaughtMessage = $_.Exception.Message
                }

                if (-not $CaughtMessage -or $CaughtMessage -notmatch 'Refusing to process protected package ID') {
                    throw "Case '$($Case.Label)' did not fail with the protected-ID error. Caught: '$CaughtMessage'"
                }
            }

            Assert-MockCalled Invoke-WinGetCommand -Times 0 -Exactly
            Assert-MockCalled Get-WinGetInstalledPackagesById -Times 0 -Exactly
            Assert-MockCalled Resolve-WinGetDynamicPackageId -Times 0 -Exactly
            Assert-MockCalled Resolve-WinGetUnknownPackageId -Times 0 -Exactly
        }
    }
}
