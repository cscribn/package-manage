# Non-package installations (add/update these first):
# davinci resolve, set video directory to Documents\DavinciResolve
## if restoring, use %APPDATA%\Blackmagic Design\DaVinci Resolve\Support\Resolve Project Library\Resolve Projects
# freefilesync
# git-sdk (uninstall once pacman is scriptable)
# libre office settings
## download, install aptos fonts - https://www.microsoft.com/en-us/download/details.aspx?id=106087
## View -> User Interface -> Tabbed, all
## 3 Lines -> Options -> LibreOffice Writer -> Basic Fonts (Western), default aptos, heading aptos display
## 3 Lines -> Options -> LibreOffice Writer -> Compatibility, word-compatible..., use word-compatible..., default
## 3 Lines -> Options -> Load/Save -> General, always save as 365 and warn uncheck. Repeat for calc and impress.
## 3 Lines -> Options -> LibreOffice -> Advanced, uncheck java runtime.
# powershell msi https://github.com/powershell/powershell/releases
# winget
#
# file type associations:
# IrfanView - bmp, gif, heic, jpeg, jpg, png, tif, webp
# LibreOffice.CalcDocument - csv, xls, xlsx
# LibreOffice.WriterDocument - doc, docx
# LibreOffice.ImpressDocument - ppt, pptx
# VLC - 3g2, avi, flac, flv, m4a, m4v, mov, mp3, mpeg, mpg, rm, swf, wav, wmv

[CmdletBinding()]
$Global:InformationPreference = 'Continue'

# blesh
$blesh = "$HOME\.local\share\blesh"
if (!(Test-Path $blesh) -or (Get-Item $blesh).LastWriteTime -lt (Get-Date).AddDays(-30)) {
    & "C:\Program Files\Git\bin\bash.exe" -c "export USER=`$(id -un); export LANG=en_US.UTF-8; cd ~ && curl -fsSL https://github.com/akinomyoga/ble.sh/releases/download/nightly/ble-nightly.tar.xz | tar xJf - && bash ble-nightly/ble.sh --install ~/.local/share && rm -rf ble-nightly"
}

# chocolatey
choco upgrade chocolatey -y -r -q
choco feature enable -n='useRememberedArgumentsForUpgrades'
choco upgrade filezilla -y -r -q --ignore-dependencies

# fonts backup
$FontBackupPath = Join-Path $Env:USERPROFILE 'Fonts Backup'
$summary = robocopy C:\Windows\Fonts $FontBackupPath /XO /R:0 /W:0 |
    Select-String '^[ \t]*Files\s*:' | Select-Object -Last 1
if ($summary -and $summary.Line -match 'Files\s*:\s*\d+\s+(\d+)\s+(\d+)\s+\d+\s+(\d+)') {
    "Fonts Backup Finished — Copied: $($Matches[1]), Skipped: $($Matches[2]), Failed: $($Matches[3])"
} else {
    Write-Output "ERROR: Unable to parse robocopy summary line: '$($summary?.Line)'"
}

# pacman
if (-Not (Test-Path "C:\Program Files\Git\usr\bin\pacman.exe") -and (Test-Path "C:\git-sdk-64\usr\bin\pacman.exe")) {
    Copy-Item "C:\git-sdk-64\usr\bin\pacman.exe" -Destination "C:\Program Files\Git\usr\bin"
    Copy-Item "C:\git-sdk-64\etc\pacman.conf" -Destination "C:\Program Files\Git\etc"
    Copy-Item -Recurse "C:\git-sdk-64\etc\pacman.d" -Destination "C:\Program Files\Git\etc"
    Copy-Item -Recurse "C:\git-sdk-64\var" -Destination "C:\Program Files\Git"
}
& "C:\Program Files\Git\bin\bash.exe" -c "pacman -S -q --needed --noconfirm --overwrite \* pacman"

# powershell modules
Update-Module -Name Microsoft.WinGet.Client
Update-Module -Name posh-git
Update-Module -Name PSReadLine
Update-Module -Name Terminal-Icons

# zsh
& "C:\Program Files\Git\bin\bash.exe" -c "pacman -S -q --needed --noconfirm --overwrite \* zsh"
Git-CloneOrPull -Url "https://github.com/zsh-users/zsh-autosuggestions" -Destination "$Env:USERPROFILE\.zsh\zsh-autosuggestions" -Quiet
Git-CloneOrPull -Url "https://github.com/zsh-users/zsh-syntax-highlighting.git" -Destination "$Env:USERPROFILE\.zsh\zsh-syntax-highlighting" -Quiet
Get-ChildItem $HOME | Where-Object { $_.Name -match '^\.zsh_history\..+' } | Where-Object LastWriteTime -lt  (Get-Date).AddDays(-5) | Remove-Item
