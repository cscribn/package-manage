# package-manage

## Configure

Configure project after cloning.

```zsh
git config core.hooksPath .githooks
chmod +x ./macos/bin/*.sh
```

The `chmod` step is required for launchd and direct runs. The pre-commit hook sets `+x` on staged `.sh`/`.ps1` files; entry scripts in `macos/bin/` are also tracked executable in git.

## pi* & ubuntu*

Bash scripts that install/upgrade Raspberry Pi/Ubuntu packages.

### ubuntu daily package updates

The Ubuntu workflow uses systemd instead of launchd so the daily package update job runs as root at 4:00 AM.

Files live in [`ubuntu/`](ubuntu/) and include:

- [`ubuntu/run-package-manage.sh`](ubuntu/run-package-manage.sh) for lock/log management and workflow execution
- [`ubuntu/package-manage.service`](ubuntu/package-manage.service) for the systemd service unit
- [`ubuntu/package-manage.timer`](ubuntu/package-manage.timer) for the 4:00 AM daily trigger
- [`ubuntu/bin/install-chad.sh`](ubuntu/bin/install-chad.sh) for the actual Ubuntu install/update step

First-time setup

```bash
sudo cp ./ubuntu/package-manage.service /etc/systemd/system/package-manage.service
sudo cp ./ubuntu/package-manage.timer /etc/systemd/system/package-manage.timer
sudo systemctl daemon-reload
sudo systemctl enable --now package-manage.timer
sudo systemctl status package-manage.timer
```

Update existing setup after changes

```bash
sudo cp ./ubuntu/package-manage.service /etc/systemd/system/package-manage.service
sudo cp ./ubuntu/package-manage.timer /etc/systemd/system/package-manage.timer
sudo systemctl daemon-reload
sudo systemctl restart package-manage.timer
sudo systemctl status package-manage.timer
```

Manual run

```bash
sudo systemctl start package-manage.service
sudo journalctl -u package-manage.service -f
```

Check logs

```bash
tail -f ./logs/package-manage.log
```

A successful run ends with `systemd finish` in the log.

## mac*

Bash scripts that install/upgrade Mac packages.

### mac prerequisites

Install brew via Terminal

```zsh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

### mac askpass (unattended sudo)

Some brew cask installs/upgrades require sudo. For launchd runs (no terminal), create an askpass script outside this repo and make it executable for the user that launches the job:

```zsh
mkdir -p ~/.ssh/secrets; cat > ~/.ssh/secrets/.supwd.sh <<'EOF'
#!/opt/homebrew/bin/bash
echo 'YOUR_MACOS_PASSWORD'
EOF
chmod 700 ~/.ssh/secrets/.supwd.sh
```

Validate that the script works before relying on it:

```zsh
export SUDO_ASKPASS="$HOME/.ssh/secrets/.supwd.sh"
sudo -A -v
```

The mac launchd setup relies on `sudo -A` and `SUDO_ASKPASS` for privileged operations, so the password script must exist and be executable for the user under `~/Library/LaunchAgents` and the matching systemd/launchd environment.

### mac install scripts

Machine-specific install scripts live in [`macos/bin/`](macos/bin/) (e.g. [`install-chad.sh`](macos/bin/install-chad.sh)). Shared helpers are in [`macos/lib/install-helpers.sh`](macos/lib/install-helpers.sh).

Source libs in this order:

```bash
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/../lib/sudo-askpass.sh"
source "${script_dir}/../lib/install-helpers.sh"
```

`install-helpers.sh` provides `setup_brew_env`, `brew_bootstrap`, `brew_install_formula`, cask helpers (`brew_install_cask`, `brew_ensure_cask`, `brew_upgrade_force_cask`), `nvm_install_lts_prune`, `git_clone_or_pull`, `log_section`, and `brew_cleanup`. Cask helpers call `refresh_sudo` from `sudo-askpass.sh`.

`brew_install_formula` returns 0 only when the formula was installed or upgraded, and nonzero when it was already up-to-date or the brew calls failed.

To add a new machine, copy `install-chad.sh`, keep the shared lib sourcing and helper calls, and swap the package lists plus machine-specific libs (e.g. `copy-projects-chad.sh` → `copy-projects-lisa.sh`). Set `PACKAGE_MANAGE_LOG_PREFIX` before sourcing helpers to distinguish machines in logs.

### mac launchd (setup/update)

Use launchd to run the daily mac package workflow via [`run-package-manage.sh`](macos/bin/run-package-manage.sh). The wrapper:

- prevents overlapping runs with a lock file at `macos/state/package-manage.lock`
- uses `caffeinate` to keep the Mac awake during long installs
- refreshes sudo before cask installs
- writes start/finish markers to `logs/package-manage.log` for each phase (`launchd`, `install-chad.sh`, `Update-Modules-Mac.ps1`)

First-time setup

```zsh
cp ./macos/launchd/package-manage.plist ~/Library/LaunchAgents/; launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/package-manage.plist
```

Update existing setup after script path changes

```zsh
launchctl bootout gui/$(id -u)/com.appfire-chadscribner.package-manage; \
cp ./macos/launchd/package-manage.plist ~/Library/LaunchAgents/; \
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/package-manage.plist
```

Manual run (same as scheduled launchd job)

Run the full daily workflow now with the same environment and logging as launchd (`git pull`, `install-chad.sh`, and `Update-Modules-Mac.ps1` via the wrapper):

```zsh
launchctl kickstart -k gui/$(id -u)/com.appfire-chadscribner.package-manage
```

Or run the wrapper directly:

```zsh
./macos/bin/run-package-manage.sh
```

Verify and monitor logs

```zsh
launchctl print gui/$(id -u)/com.appfire-chadscribner.package-manage; \
tail -f ./logs/package-manage.log; \
tail -f ./logs/package-manage-launchd.log
```

If `launchctl print` shows `last exit code = 78: EX_CONFIG`, the wrapper scripts are not executable. Run `chmod +x ./macos/bin/*.sh`, then repeat the update steps (bootout, copy plist, bootstrap) before `kickstart`.

A successful run ends with `launchd finish` in `package-manage.log`.

### mac launchd (KeyBindings backup)

Use launchd to back up `~/Library/KeyBindings/DefaultKeyBinding.dict` into `~/projects/KeyBindings/` daily at 3:00 AM via [`run-keybindings-backup.sh`](macos/bin/run-keybindings-backup.sh). The wrapper:

- creates the destination directory if needed
- copies the live keybindings file into `~/projects/KeyBindings/`
- writes start/finish markers to `logs/keybindings-backup.log`

First-time setup

```zsh
cp ./macos/launchd/keybindings-backup.plist ~/Library/LaunchAgents/; \
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/keybindings-backup.plist
```

Update existing setup after script path changes

```zsh
launchctl bootout gui/$(id -u)/com.appfire-chadscribner.keybindings-backup; \
cp ./macos/launchd/keybindings-backup.plist ~/Library/LaunchAgents/; \
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/keybindings-backup.plist
```

Manual run (same as scheduled launchd job)

```zsh
launchctl kickstart -k gui/$(id -u)/com.appfire-chadscribner.keybindings-backup
```

Or run the wrapper directly:

```zsh
./macos/bin/run-keybindings-backup.sh
```

Verify and monitor logs

```zsh
launchctl print gui/$(id -u)/com.appfire-chadscribner.keybindings-backup; \
tail -f ./logs/keybindings-backup.log
```

A successful run ends with `launchd finish` in `keybindings-backup.log`.

## win/

Powershell scripts that install/upgrade Windows packages. Different files are used for different machines.

### Win prerequisites

Install Chocolatey via PowerShell

```pwsh
Set-ExecutionPolicy Bypass -Scope Process -Force; [System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor 3072; iex ((New-Object System.Net.WebClient).DownloadString('https://community.chocolatey.org/install.ps1'))
```

Download and install the lates PowerShell Core release from [GitHub](https://github.com/PowerShell/PowerShell/releases).

Set the Execution Policy in PowerShell Core

```pwsh
Set-ExecutionPolicy Unrestricted
```

Unblock all script files in the package-manage directory

```pwsh
dir -r | Unblock-File
```

Run all scripts using PowerShell Core

### Microsoft Store apps

`Install-StoreAppPackage` in `win/src/Private/StoreAppUtils.psm1` installs and updates Microsoft Store products that are not exposed through the winget `msstore` source, such as Microsoft Solitaire Collection (`9WZDNCRFHWD2`, SKU `0010`). It runs through `AppInstallManager` in Windows PowerShell and must run in the non-elevated WinGet workflow so the package is registered for the current user.

### WinGet package ID safety

`Install-WinGetPackageClean` refuses the protected Microsoft publisher identifier `8wekyb3d8bbwe` (case-insensitive, surrounding whitespace ignored) with a terminating error before invoking winget. Use a valid WinGet package ID instead.

After install, `Install-WinGetPackageClean` removes older versions of the installed package by specifying the exact old version (`winget uninstall --version`), so the newly installed version remains present. Stale package IDs from dynamic or unknown resolution that match the target family pattern are removed with `--all-versions`; the resolved target ID and companion `MSIX\...` packages are never removed.
