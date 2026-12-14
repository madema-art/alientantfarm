# Windows x64

## Play

1. Download `AlienAntFarm-Windows-x64.zip` from the trusted release. If using a GitHub Actions artifact, extract its outer ZIP first. Check the inner ZIP with `Get-FileHash .\AlienAntFarm-Windows-x64.zip` against the corresponding SHA-256.
2. Choose **Extract All** in Explorer. Run **Install.bat** from the extracted folder. This uses Windows PowerShell and requires write access to `D:\Alien Ant Farm`. For another drive, run `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 -Destination "C:\Games\Alien Ant Farm"` instead. No developer tools are required. The builds are unsigned. Verify their origin before launching.
3. Open the **Alien Ant Farm** desktop shortcut. It launches the game directly. **Start-AlienAntFarm.bat** is also available on the desktop and inside the installation folder.

Use Windows 10/11 x64 with current GPU drivers supporting OpenGL 3.3 or higher. Game data lives in `%APPDATA%\Godot\app_userdata\Alien Ant Farm`. Back up that folder before trying an experimental build.

## Update

Close the game and run **Update.bat** inside the installed game directory. It downloads the latest published non-prerelease Windows package from `madema-art/alientantfarm`, checks the GitHub asset SHA-256, verifies individual files, then updates in place. A draft release cannot be downloaded this way. To install from a trusted local ZIP instead, repeat the installation steps using the same destination. Neither path removes player data. If the desktop is managed by your organization, use `-NoDesktop` with the PowerShell scripts.

For a private release, use a session-scoped `GH_TOKEN` with repository Contents read permission or download while signed in through your browser. For example, users who already have an authenticated GitHub CLI can run the following in PowerShell from the installation directory.

```powershell
$env:GH_TOKEN = gh auth token
try { .\Update.bat } finally { Remove-Item Env:GH_TOKEN }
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
