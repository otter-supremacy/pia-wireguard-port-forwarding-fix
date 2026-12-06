# Source for the v0.3.0 Windows installer and service

The service source is PIA desktop commit 13fc29e12f0374b61f18e396e7e44a39948aa27c plus the native port-forwarding retry and WireGuard statistics-timeout patches and local build-tool changes. The corresponding-source release archive contains the entire upstream source snapshot with these changes applied under pia-desktop/. The all-build-changes.patch file records every source change, including the optional vendor-import Rake target override.

The service executable SHA-256 is 801CED320722CE377C65F4A7839A2634ED7F008F830A52FBE60CBF1F72CEAD1F. The installer packages this recorded build; rebuilding it on a different machine may produce a different hash.

## Rebuild the service

1. Install Git/Git LFS, Ruby with rake, and Qt 6.2.4 MSVC 2019 x64. The recorded build used Ruby 3.3.12, MSVC 14.50.35717, and Windows SDK 10.0.26100.0 (NuGet package 10.0.26100.9169). Use the upstream README for the standard toolchain prerequisites.
2. Clone the upstream repository, check out the exact commit, and retrieve dependencies:

   ```powershell
   git clone https://github.com/pia-foss/desktop.git pia-desktop
   git -C pia-desktop checkout --detach 13fc29e12f0374b61f18e396e7e44a39948aa27c
   git -C pia-desktop lfs pull --include="deps/built/win/**,client/res/img/map.png"
   git -C pia-desktop apply ..\all-build-changes.patch
   ```

   Alternatively use the overlaid pia-desktop/ source in the archive, copying the required materialized LFS dependencies from an upstream checkout. The archive includes their pointer files, not platform dependency binaries.

3. Set QTROOT to the directory containing the Qt msvc2019_64 kit. For the recorded newer compiler, set PIA_MSVC_ROOT to its BuildTools root. If using the portable SDK layout used by the build, set PIA_WINDOWS_SDK_ROOT to its c/ directory. The optional SDK override assumes version 10.0.26100.0 and x64.
4. Set the build configuration:

   ```powershell
   $env:GITHUB_CI = '1'
   $env:VARIANT = 'release'
   $env:PIA_OVERRIDE_VERSION = 'v3.8.0'
   $env:PIA_BRANCH_BUILD = 'wireguard-port-retry'
   ```

5. Use the normal upstream build (`rake`) to rebuild all libraries, or reproduce the recorded service-only linkage: with matching official PIA 3.8.0+08539 installed, run Prepare-VendorImports.ps1 from this project's installer/ directory, passing the source path and MSVC tools path. It verifies the recorded DLL hashes and vendor signatures, then generates import libraries from exported symbols. Set PIA_VENDOR_IMPORTS=1 only after this succeeds.
6. From the source directory, run `rake test-portforwarder out/pia_release_x86_64/pia-service/pia-service.exe`. Run the produced port-forwarder test executable, or use `rake run-test-portforwarder` with runtime DLLs available as described by upstream. The recorded test output is included separately.

## Build the installer

1. From this project's root, run:

   ```powershell
   .\installer\Build-Installer.ps1 -ServicePath <path-to-recorded-pia-service.exe> -OutputDirectory <output-directory>
   ```

2. Run the resulting executable with `--verify-package`.
3. Run the transaction tests with Windows PowerShell 5.1:

   ```powershell
   powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\installer\Test-Installer.ps1
   ```

Build-Installer.ps1 verifies the recorded service hash and embeds the payload hash in the wrapper. The C# wrapper uses the Windows .NET Framework compiler and System.IO.Compression. ExecutionPolicy Bypass applies only to the launched script process; it does not change system policy.

If distributing a rebuilt service with a different hash or supported vendor version, review and update the manifest, test the complete installation/restore flow, and publish matching corresponding source.
