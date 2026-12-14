# Windows x64

## Play

1. Download `AlienAntFarm-Windows-x64.zip` from the trusted release. If using a GitHub Actions artifact, extract its outer ZIP first. Check the inner ZIP with `Get-FileHash .\AlienAntFarm-Windows-x64.zip` against the corresponding SHA-256.
2. Choose **Extract All** in Explorer. Run **Install.bat** from the extracted folder. This uses Windows PowerShell and requires write access to `D:\Alien Ant Farm`. For another drive, run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 -Destination "C:\Games\Alien Ant Farm"` instead. No developer tools are required. The builds are unsigned. Verify their origin before launching.
3. Open the **Alien Ant Farm** desktop shortcut. It starts the update check and then opens the game. **Start-AlienAntFarm.bat** is also available on the desktop and inside the installation folder.

Use Windows 10/11 x64 with current GPU drivers supporting OpenGL 3.3 or higher. Game data lives in `%APPDATA%\Godot\app_userdata\Alien Ant Farm`. Back up that folder before trying an experimental build.

## Automatic updates from 0.2.1

Install this version once with Install.bat over the existing installation. This rewrites the existing desktop shortcut and retains its icon. Older shortcuts point directly to the executable and cannot discover this change themselves. Use the shortcut or Start-AlienAntFarm.bat for normal launches. Update.bat is an alias. Launching the executable directly skips updates.

The shortcut starts a hidden Windows PowerShell bootstrap. A machine-wide mutex serializes launch and installation. An existing game process blocks the update. The updater checks the latest published GitHub release with a short timeout. Only a strictly newer stable vMAJOR.MINOR.PATCH tag reachable from main qualifies. A missing release, connectivity failure or rejected package leaves the current installation in use.

The launcher trusts the repository's release publishers and GitHub HTTPS metadata. The Windows asset must have GitHub's SHA-256 digest. Its version, tag build commit and internal checksums must match. These checks do not protect against a compromised publisher. A normal branch or PR build has no stable.txt and is ineligible. Releases must use the tag workflow below and be explicitly published as latest stable.

The updater extracts into a fresh build directory under the installation and smoke-tests it before atomically switching active.txt. The previous installation stays intact if staging is interrupted. Failure to start the new process restores the old selection. The root bootstrap and icon remain fixed. Each active build supplies the next Update.ps1 and Transfer.ps1. Keep their calling convention compatible with Launch.ps1. Old directories remain available for recovery and consume disk space. Player data stays in the separate Godot user folder. Rollback does not revert player data or detect gameplay crashes after a successful process start.

Public access needs no configuration. For a private repository use a fine-grained token with Contents read access only for this repository. In Windows PowerShell, run the following once as the player and enter the token as the password. Windows encrypts the credential for this account and machine. Remove the XML file to forget it. A session GH_TOKEN takes precedence.

```powershell
$dir = Join-Path $env:LOCALAPPDATA AlienAntFarm
New-Item -ItemType Directory -Force $dir | Out-Null
Get-Credential -UserName github -Message 'Repository read credential' | Export-Clixml (Join-Path $dir github.xml)
```

## Build and release

On x86-64 Linux, use Bash, curl, unzip, zip, Python 3 and GNU coreutils. Run these in the project root. The setup script pins Godot 4.7.2 and verifies SHA-256 before extracting the editor or export templates. The initial template download is about 1.3 GB. Use writable XDG cache, config and data directories.

```bash
bash distribution/setup.sh editor
export PATH="${XDG_CACHE_HOME:-$HOME/.cache}/aaf:$PATH"
python3 distribution/verify.py
bash distribution/test.sh
bash distribution/build.sh ../release
```

The build script checks the Windows binary architecture and GUI subsystem, then runs the shipping pack in Godot's matching Linux release runtime. This does not measure GPU performance. The ZIP includes Godot and third-party notices and both font licenses.

GitHub Actions tests PRs. Pushes and manual runs additionally export, package, then test the installer and Windows binary on a Windows runner. A pushed version tag matching `vMAJOR.MINOR.PATCH` prepares a draft release after those checks. Match the project version, inspect the package, and validate on physical Windows hardware before publishing.
