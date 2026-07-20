# Release Checklist

- [ ] Choose a Semantic Versioning release and move relevant Unreleased entries.
- [ ] Validate the tag and matching changelog heading with `make release-check`.
- [ ] Recheck every changed vendor URL, key fingerprint, version, and checksum.
- [ ] Run `make check` and the Ubuntu 24.04/26.04 host checks.
- [ ] Confirm full-profile dry-run makes zero changes.
- [ ] Review ShellCheck, shfmt, markdownlint, yamllint, and all Bats results.
- [ ] Review module source output and all manual-only/unsupported labels.
- [ ] Confirm no credentials, private keys, font binaries, or proprietary binaries.
- [ ] Confirm security modules perform no scan and retain authorization notices.
- [ ] Build the source archive, SHA-256 file, and SPDX SBOM in CI.
- [ ] Verify GitHub artifact provenance and SBOM attestations when the repository plan
  supports attestations.
- [ ] Test state migration and state-aware uninstall from the previous release.
- [ ] Review release notes, known limitations, and recovery instructions.
- [ ] Publish only through an explicitly pushed, signed `vMAJOR.MINOR.PATCH` tag.
