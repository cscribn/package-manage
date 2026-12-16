# Winget test collection

This directory holds intentionally different workflows.

## Manual reproduction

Use the scripts in `manual-repro/` when a human has seen a package-install failure in the log and wants to rerun the exact scenario in isolation.

Examples:

```powershell
pwsh -NoLogo -NoProfile -File .\win\tests\manual-repro\Repro-InstallUnknownId.ps1
pwsh -NoLogo -NoProfile -File .\win\tests\manual-repro\Repro-UpgradeOnly.ps1
```

These scripts are intentionally narrow and copy-paste friendly. A human can read the log, copy the failing command, paste it into the script, and rerun it to inspect the output immediately.

## Pester regression suite

Use the live winget integration suite in `pester/` for repeatable validation after fixes.

```powershell
$env:PACKAGE_MANAGE_ENABLE_WINGET_TESTS = '1'
Invoke-Pester .\win\tests\pester\WingetUtils.Tests.ps1
```

## Offline safety tests

Run the package ID safety tests without touching the local winget installation.

```powershell
Invoke-Pester .\win\tests\pester\WingetUtils.Safety.Tests.ps1
```

These tests verify that protected publisher IDs are refused before any winget command runs.

## Offline cleanup tests

Run the older-version cleanup tests without touching the local winget installation.

```powershell
Invoke-Pester .\win\tests\pester\WingetUtils.Cleanup.Tests.ps1
```

These tests verify that same-ID older versions use version-specific uninstall, the target package is retained, and uncomparable versions are not removed.

## Store app helper tests

Run the Microsoft Store install helper tests without installing a package.

```powershell
Invoke-Pester .\win\tests\pester\StoreAppUtils.Tests.ps1
```

These tests cover install state polling, timeout/error handling, and Windows PowerShell session cleanup.

## Naming

- `manual-repro/` = exact reproduction of a failing command from the log
- `pester/` = automated regression and safety coverage

## Notes

The live tests in `WingetUtils.Tests.ps1` touch the local machine. Run them deliberately and treat failures as regression candidates for the logic in `win/src/Private/WingetUtils.psm1`. The safety tests in `WingetUtils.Safety.Tests.ps1` are offline and do not invoke winget.
