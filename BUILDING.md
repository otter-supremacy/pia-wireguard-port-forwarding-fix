# Build either source variant

The supported upstream base is PIA desktop tag 3.8.0, commit 13fc29e12f0374b61f18e396e7e44a39948aa27c.

1. Obtain the upstream source with Git/Git LFS and check out that exact commit. Retrieve its required LFS dependencies. Follow the [version-pinned upstream prerequisites](https://github.com/pia-foss/desktop/blob/13fc29e12f0374b61f18e396e7e44a39948aa27c/README.md).
2. From this patch repository, run scripts/Apply-Patch.ps1 with -SourcePath pointing to the checkout and -Variant port-only or -Variant port-ip. The default is port-only. It validates the base commit and checks the patch before applying it.
3. Build and run the forwarding and recovery tests. The IP variant also requires the display tests. Follow [the detailed commands and fixture instructions](installer/SOURCE-BUILD.md).
4. Build the service/application with the upstream workflow and review its signing/installation instructions before deployment. Preserve an official installer for rollback.

The native patches are patches/pia-3.8.0-port-fixes.patch and patches/pia-3.8.0-port-and-ip-fixes.patch. They are alternatives, each applied to the clean upstream base, rather than patches to apply on top of each other. Undo a selected source patch with git apply --reverse --check followed by git apply --reverse against that same file.

The matching release source archive already contains its changes applied under pia-desktop/. Do not apply them a second time. It includes the patch project's installer/build sources under patch-project/. Full build-tool compatibility changes are recorded separately for each variant in installer/variants/<variant>/all-build-changes.patch.

The recorded builds used Qt 6.2.4 MSVC 2019 x64, Ruby 3.3.12, MSVC 14.50.35717, and Windows SDK 10.0.26100.0. The service-only build linked matching existing vendor DLLs through generated import libraries. See [detailed build instructions](installer/SOURCE-BUILD.md) and [recorded service hashes](evidence/build-record-v0.4.0.json).

Rebuilding elsewhere may produce a different hash. The installer builder intentionally refuses an executable that does not match the chosen manifest. Review provenance and update the manifest for your own build; do not claim it is byte-identical to the published binary.

Changing source does not restore an installed service. Use --restore or an official installer as described in [INSTALLING.md](INSTALLING.md).
