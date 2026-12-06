# Source for both v0.4.0 variants

Each corresponding-source archive contains an upstream source snapshot with the selected changes applied under pia-desktop/, and this patch project's build/installer sources under patch-project/. The upstream base is commit 13fc29e12f0374b61f18e396e7e44a39948aa27c. Full variant patches are in variants/port-only/all-build-changes.patch and variants/port-ip/all-build-changes.patch relative to this file.

The source archives retain upstream Git LFS pointers. Retrieve materialized dependencies/assets from an upstream checkout at the exact base commit, using Git LFS, before building. No modified service binary, PDB, private logs, account data, or vendor DLL bundle is included in the source archive.

## Service build

1. Install the upstream prerequisites: Git/Git LFS, Ruby/rake, Qt 6.2.4 with MSVC 2019 x64, and the C++ toolchain. Recorded builds used Ruby 3.3.12, MSVC 14.50.35717, and Windows SDK 10.0.26100.0. Follow the upstream README.
2. Use the selected overlaid snapshot, or apply its all-build-changes.patch to a clean checkout of the exact base. Set QTROOT to the directory containing the msvc2019_64 kit.
3. Set GITHUB_CI=1, VARIANT=release, PIA_OVERRIDE_VERSION=v3.8.0, and PIA_BRANCH_BUILD=wireguard-port-retry. The optional PIA_MSVC_ROOT override selects a BuildTools root. PIA_WINDOWS_SDK_ROOT supports the recorded portable SDK c/ layout and assumes SDK 10.0.26100.0, x64.
4. Build all libraries with the upstream rake workflow, or reproduce service-only linkage with the exact supported PIA installed: run Prepare-VendorImports.ps1 -SourcePath <source> -MsvcToolsPath <MSVC bin/Hostx64/x64>. It verifies recorded vendor hashes/signatures before generating import libraries. Then set PIA_VENDOR_IMPORTS=1.
5. From the source directory, build rake test-portforwarder test-wgrecovery out/pia_release_x86_64/pia-service/pia-service.exe. For the IP variant, also build test-vpnipdisplay. Run the produced test executables with Qt/runtime DLL directories in PATH.

### Isolated recovery fixture

The recovery test requires PIA_WG_TEST_HELPER to name a separately compiled fixture, not the installed wgservice.exe. Compile tests/fixtures/WgStatusFixture.cs with the Windows .NET Framework C# compiler, for example:

    & "$env:WINDIR\\Microsoft.NET\\Framework64\\v4.0.30319\\csc.exe" /nologo /target:exe /out:WgStatusFixture.exe tests/fixtures/WgStatusFixture.cs
    $env:PIA_WG_TEST_HELPER = (Resolve-Path .\\WgStatusFixture.exe).Path

Then run the produced test-wgrecovery executable. The fixture only emits test JSON, delays, or exits; it does not install a driver or operate a VPN. The test temporarily changes its own process-local helper path. Forwarding/display tests use mocked transport.

## Installer build

From the patch project root:

    .\\installer\\Build-Installer.ps1 -Variant port-only -ServicePath <port-only-service.exe> -OutputDirectory <output>
    .\\installer\\Build-Installer.ps1 -Variant port-ip -ServicePath <port-and-IP-service.exe> -OutputDirectory <output>

Use the correct service for each command. The builder selects variants/<variant>/manifest.json, verifies the service hash, embeds its payload hash, and produces the clearly named executable. It uses Windows .NET Framework csc.exe and System.IO.Compression.

Run each executable with --verify-package. Run installer/Test-Installer.ps1 under Windows PowerShell 5.1; the recorded 15 cases use real temporary files with service/admin/signature checks mocked. A different rebuilt service requires a reviewed manifest update and matching source publication.

The C# wrapper and PowerShell module share the original service backup between variants. Hash manifests accept the supported vendor service, recognized earlier patches, and the sibling variant; they refuse unknown or newer builds. Restore always targets the verified original vendor backup.

References: [build records](../evidence/build-record-v0.4.0.json), [installation](../INSTALLING.md), [security tradeoffs](../SECURITY-PRIVACY.md), and [license](../LICENSE).
