# Building the source patch on Windows

This is a developer workflow. The release does not install or replace a running VPN service.

1. Install Git with Git LFS and the upstream prerequisites: Ruby/rake, Qt 6.2.4 with MSVC 2019 x64 components, and Visual Studio with the C++ components specified in the upstream repository. Follow the [version-pinned upstream instructions](https://github.com/pia-foss/desktop/blob/13fc29e12f0374b61f18e396e7e44a39948aa27c/README.md).
2. Clone and check out the supported source revision:

   ```powershell
   git clone https://github.com/pia-foss/desktop.git pia-desktop
   git -C pia-desktop checkout --detach 13fc29e12f0374b61f18e396e7e44a39948aa27c
   git -C pia-desktop lfs pull
   ```

3. From this patch repository, apply the native patch:

   ```powershell
   .\scripts\Apply-Patch.ps1 -SourcePath ..\pia-desktop
   ```

   The script checks the upstream commit and validates the patch before applying it. It changes only the source checkout.

4. Build and run the port-forwarding tests from the source checkout:

   ```powershell
   Set-Location ..\pia-desktop
   $env:VARIANT = 'release'
   rake run-test-portforwarder
   ```

5. Build a staged application or installer using the upstream targets:

   ```powershell
   rake
   # Or:
   rake installer
   ```

6. Review upstream installation and signing instructions before installing your own build. Preserve an official installer for rollback. Custom builds do not carry PIA's release signature. Run the tests on your own build and verify forwarding on a supported region.

The recorded local build used Qt 6.2.4 and additional machine-specific build-tool compatibility changes. Those changes and the local vendor-import shortcut are outside this native patch. The standard upstream toolchain workflow above has not been reproduced on a second machine.

To undo the source change, use the following command from the source checkout, replacing the patch path with its actual location:

```powershell
git apply --reverse --check ..\pia-wireguard-port-forwarding-fix\patches\pia-3.8.0-wireguard-port-forwarding-retry.patch
git apply --reverse ..\pia-wireguard-port-forwarding-fix\patches\pia-3.8.0-wireguard-port-forwarding-retry.patch
```

Undoing source changes does not roll back an installed custom application. Reinstall the official PIA application to restore its shipped binaries.
