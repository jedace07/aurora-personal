# Personal Aurora

[![Build](https://github.com/jedace07/aurora-personal/actions/workflows/build.yml/badge.svg?branch=main)](https://github.com/jedace07/aurora-personal/actions/workflows/build.yml)

A minimal x86-64 bootc derivative of `ghcr.io/ublue-os/aurora-nvidia-open:stable`.
It keeps Aurora's kernel, NVIDIA module and Plasma appearance.

- Native Steam with 32-bit graphics support and Brave Origin as the default browser.
- Rusticl alongside Aurora's Intel, NVIDIA and CPU OpenCL implementations.
- micro for terminal editing and run0edit. Nano and vi remain available.
- FlatPark as a system remote and PdfCraft as the default PDF application. Aurora's Flatpak preinstall service downloads PdfCraft on boot with network access.

## Updates

The [workflow](.github/workflows/build.yml) builds on changes to `main`, on manual dispatch and daily at 06:23 UTC (2:23 AM AST, ahead of `uupd.timer`).

The [build script](build.sh) takes both Mesa architectures and Rusticl from the same Negativo17 release. The 32-bit NVIDIA packages must match Aurora's installed driver. If that version is missing, the build fails and the previous stable image stays available.

Each build pushes a candidate tagged with its Actions run ID. A separate signing job verifies two signatures before promoting that digest to `ghcr.io/jedace07/aurora-personal:stable`:
- A keyless signature tied to the GitHub workflow identity.
- A Cosign key signature using the [personal image key](signing/aurora.pub) in the attachment format that `bootc` and `rpm-ostree` verify.

The `aurora-signing` GitHub environment restricts `AURORA_SIGNING_KEY` and `AURORA_SIGNING_PASSWORD` to `main`.

## Trust and switch to this image

Confirm the public key SHA-256 (`20e1e7dcedfbc608e45e586ba0d5f9066d76611c9e51ba6a03b0abafb0492610`) and install the host policy rule:

```sh
sha256sum signing/aurora.pub
run0 bash "$PWD/signing/install.sh"
```

The installer merges one rule for `ghcr.io/jedace07/aurora-personal` into `/etc/containers/policy.json` and enables sigstore attachments for it, leaving all existing rules intact. The built image ships the same configuration.

Switch to the signed image:

```sh
run0 ostree admin pin booted
rpm-ostree rebase ostree-image-signed:docker://ghcr.io/jedace07/aurora-personal:stable
rpm-ostree status
```

*(If rebasing from stock Aurora with `brave-origin` layered, add `--uninstall=brave-origin`.)*

## Verify a published build

```sh
image=ghcr.io/jedace07/aurora-personal
digest=$(skopeo inspect --format '{{.Digest}}' "docker://$image:stable")
cosign verify --new-bundle-format=false --key signing/aurora.pub "$image@$digest"
cosign verify \
  --certificate-identity 'https://github.com/jedace07/aurora-personal/.github/workflows/build.yml@refs/heads/main' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com \
  "$image@$digest"
```
