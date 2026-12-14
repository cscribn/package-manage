[CmdletBinding()]
$Global:InformationPreference = 'Continue'

Import-Module "$PSScriptRoot\WingetUtils.psm1" -Force
Import-Module "$PSScriptRoot\StoreAppUtils.psm1" -Force

# appx
Install-StoreAppPackage -ProductId 9WZDNCRFHWD2 -SkuId 0010 # microsoft solitaire collection

# winget
Install-WinGetPackageClean -Id 9NP83LWLPZ9K # apple devices
Install-WinGetPackageClean -Id 9PKTQ5699M62 # icloud
