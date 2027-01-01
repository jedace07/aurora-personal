# Personal Aurora

[![Build](https://github.com/jedace07/aurora-personal/actions/workflows/build.yml/badge.svg?branch=main)](https://github.com/jedace07/aurora-personal/actions/workflows/build.yml)

Minimal x86-64 bootc derivatives of upstream Aurora `stable`, keeping Aurora's kernel, drivers and Plasma appearance:

| Image | Base | Target |
|---|---|---|
| `ghcr.io/jedace07/aurora-personal:stable` | `ghcr.io/ublue-os/aurora:stable` | Non-NVIDIA (Intel / AMD) |
| `ghcr.io/jedace07/aurora-nvidia-personal:stable` | `ghcr.io/ublue-os/aurora-nvidia-open:stable` | NVIDIA Open |

Both variants include:
- Native Steam with matching 32-bit graphics support and Brave Origin as the default browser.
- Rusticl alongside Aurora's Intel, NVIDIA (on the NVIDIA image) and CPU OpenCL implementations.
- micro for terminal editing and run0edit. Nano and vi remain available.
- FlatPark as a system remote and PdfCraft as the default PDF application. Aurora's Flatpak preinstall service downloads PdfCraft on boot with network access.
- Aurora `:testing`'s graphical updater (`teal-updater`, falling back to `bazzite-updater` until Terra publishes the rename, configured with personal + upstream rebase targets) and `cardwire-gui` (`cardwired.service` replacing `switcheroo-control`).

## Updates

The [workflow](.github/workflows/build.yml) builds both variants in parallel on changes to `main`, on manual dispatch and weekly on Tuesdays at 06:23 UTC (2:23 AM AST, matching upstream Aurora `stable`'s weekly schedule ahead of `uupd.timer`). Each variant signs and promotes independently, so a driver mismatch on NVIDIA won't block non-NVIDIA updates.

The [build script](build.sh) takes both Mesa architectures and Rusticl from the same Negativo17 release. On the NVIDIA variant, the 32-bit NVIDIA packages must match Aurora's installed driver; if that version is missing, the build fails and the previous stable image stays available.

Each build pushes a candidate tagged with its Actions run ID. A separate signing job verifies two signatures before promoting that digest to `:stable`:
- A keyless signature tied to the GitHub workflow identity.
- A Cosign key signature using the [personal image key](signing/aurora.pub) in the attachment format that `bootc` and `rpm-ostree` verify.

The `aurora-signing` GitHub environment restricts `AURORA_SIGNING_KEY` and `AURORA_SIGNING_PASSWORD` to `main`.

## Trust and switch to an image

Confirm the public key SHA-256 (`20e1e7dcedfbc608e45e586ba0d5f9066d76611c9e51ba6a03b0abafb0492610`) and install the host policy rules (covers both `aurora-personal` and `aurora-nvidia-personal`):

```sh
sha256sum signing/aurora.pub
run0 bash "$PWD/signing/install.sh"
```

The installer merges repository rules for both images into `/etc/containers/policy.json` and enables sigstore attachments for them, leaving all existing rules intact. Both built images ship the same configuration.

Switch to the signed image for your hardware:

```sh
# Non-NVIDIA (laptop)
run0 ostree admin pin booted
rpm-ostree rebase ostree-image-signed:docker://ghcr.io/jedace07/aurora-personal:stable

# NVIDIA Open (desktop)
run0 ostree admin pin booted
rpm-ostree rebase ostree-image-signed:docker://ghcr.io/jedace07/aurora-nvidia-personal:stable
```

Check `rpm-ostree status` before rebooting. *(If rebasing from stock Aurora with `brave-origin` layered, add `--uninstall=brave-origin`.)*

## Verify a published build

```sh
for image in ghcr.io/jedace07/aurora-personal ghcr.io/jedace07/aurora-nvidia-personal; do
  digest=$(skopeo inspect --format '{{.Digest}}' "docker://$image:stable")
  cosign verify --new-bundle-format=false --key signing/aurora.pub "$image@$digest"
  cosign verify \
    --certificate-identity 'https://github.com/jedace07/aurora-personal/.github/workflows/build.yml@refs/heads/main' \
    --certificate-oidc-issuer https://token.actions.githubusercontent.com \
    "$image@$digest"
done
```
