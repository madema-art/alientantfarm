---
name: release-check
description: Verify a Windows build and preserve previously installed worlds through an update.
---
Read docs/windows.md and docs/performance.md. Use bash distribution/test.sh and bash distribution/build.sh ../release from the root. Validate both the archive hash and the checksums inside. Confirm the shipping pack launched. Use a disposable Windows destination for install and update checks. Compare file hashes before and after the simulated bad update. Check the desktop shortcut target and icon. Play, save, reinstall and reopen the same world. Exercise mouse, gamepad, volume channels and clean observation on physical hardware. Record frame times with actual pixel dimensions. Never infer Windows GPU performance from headless tests. Do not publish or tag without authorization.
