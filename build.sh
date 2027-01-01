#!/usr/bin/bash
set -euo pipefail
[[ -f /ctx/system_files/etc/run0edit/editor.conf && ! -e /run/ostree-booted ]] || { echo "Run via the Containerfile" >&2; exit 1; }

# Use the same Mesa build for both ABIs, including the 64-bit Rusticl ICD.
evr() {
    rpm -q --qf '%{EPOCHNUM}:%{VERSION}-%{RELEASE}' "$1"
}
mesa=(mesa-{dri-drivers,filesystem,libEGL,libGL,libgbm,vulkan-drivers})
mesa_evr=$(dnf5 -q --repo=fedora-multimedia repoquery --available --latest-limit=1 \
    --queryformat '%{evr}' mesa-dri-drivers.x86_64)
test -n "$mesa_evr"
graphics=("mesa-libOpenCL-$mesa_evr.x86_64")
for package in "${mesa[@]}"; do
    graphics+=("$package-$mesa_evr.x86_64" "$package-$mesa_evr.i686")
done

# Match the installed NVIDIA userspace and kernel module when present. Never upgrade them for Steam.
has_nvidia=0
dnf_repo_args=(--enable-repo=fedora-multimedia)
if rpm -q nvidia-driver-libs.x86_64 >/dev/null 2>&1; then
    has_nvidia=1
    nv_evr=$(evr nvidia-driver-libs.x86_64)
    graphics+=("nvidia-driver-libs-$nv_evr.i686" "nvidia-driver-common-$nv_evr.i686")
    dnf_repo_args=(
        "--enable-repo=fedora-multimedia,fedora-nvidia"
        "--setopt=fedora-nvidia.includepkgs=nvidia-driver-libs.i686,nvidia-driver-common.i686"
    )
fi

mkdir -p /etc/yum.repos.d
cat > /etc/yum.repos.d/personal-build.repo <<'REPOS'
[brave-build]
name=Brave Origin
baseurl=https://brave-browser-rpm-release.s3.brave.com/$basearch
gpgkey=https://brave-browser-rpm-release.s3.brave.com/brave-core.asc
gpgcheck=1
includepkgs=brave-origin,brave-keyring

[secureblue-build]
name=Secureblue packages
baseurl=https://download.copr.fedorainfracloud.org/results/secureblue/packages/fedora-$releasever-$basearch/
gpgkey=https://download.copr.fedorainfracloud.org/results/secureblue/packages/pubkey.gpg
gpgcheck=1
includepkgs=run0edit
REPOS

# The Brave RPM unpacks into /opt. Aurora's symlink may point at an empty /var.
test -L /opt
mv -T /opt /opt.aurora
mkdir /opt
dnf5 -y "${dnf_repo_args[@]}" \
    --setopt=install_weak_deps=False install \
    "${graphics[@]}" vulkan-loader.i686 steam brave-origin micro run0edit

# Pull Aurora testing's graphical updater (bazzite-updater -> teal-updater) and cardwire from Terra.
if grep -qx teal-updater < <(dnf5 -y -q --repo=terra repoquery --available --latest-limit=1 --qf '%{name}\n' teal-updater.x86_64); then
    updater_pkg=teal-updater
else
    updater_pkg=bazzite-updater
fi
terra_actions=(--action install "$updater_pkg" cardwire-gui)
for pkg in switcheroo-control kcm_ublue; do
    if rpm -q "$pkg" >/dev/null 2>&1; then
        terra_actions+=(--action remove "$pkg")
    fi
done
dnf5 -y 'do' --enable-repo=terra --from-repo=terra "${terra_actions[@]}"

mkdir -p /usr/lib/opt
mv -T /opt/brave.com /usr/lib/opt/brave.com
rmdir /opt
mv -T /opt.aurora /opt
rm -f /etc/yum.repos.d/{personal-build,brave-origin}.repo /etc/cron.daily/brave-origin
dnf5 clean all

# Keep vi and nano. Drop full Vim only when no other RPM needs it.
if rpm -q vim-enhanced && rpm -e --test vim-enhanced; then
    rpm -e vim-enhanced
fi

# Preserve Aurora's NVIDIA Open driver selection after the Mesa update.
if (( has_nvidia )); then
    rm -f /usr/share/vulkan/icd.d/nouveau_icd.*.json
fi

cp -R --no-preserve=ownership /ctx/system_files/. /
install -d -m 0755 "/usr/share/${updater_pkg}"
install -m 0644 -t "/usr/share/${updater_pkg}" /ctx/updater_config/*
kwriteconfig6 --file /etc/xdg/kdeglobals --group General --key BrowserApplication brave-origin.desktop
desktop-file-edit --set-icon=aurora-update "/usr/share/applications/io.github.rfrench3.${updater_pkg}.desktop"
cp /usr/share/icons/hicolor/scalable/apps/aurora-update.svg "/usr/share/icons/hicolor/scalable/apps/io.github.rfrench3.${updater_pkg}.svg"
rm -f /usr/share/applications/dev.getaurora.system-update.desktop

# Keep build-time state out of the bootc deployment.
rm -rf /run/dnf /run/setrans /var/lib/dnf/repos

check_multilib=("${mesa[@]}")
if (( has_nvidia )); then
    check_multilib+=(nvidia-driver-libs nvidia-driver-common)
fi
for package in "${check_multilib[@]}"; do
    rpm -q "$package.x86_64" "$package.i686"
    test "$(evr "$package.x86_64")" = "$(evr "$package.i686")"
done
if (( has_nvidia )); then
    test "$(evr nvidia-driver-libs.x86_64)" = "$nv_evr"
fi
test "$(evr mesa-libOpenCL.x86_64)" = "$mesa_evr"
rpm -q steam brave-origin micro run0edit OpenCL-ICD-Loader intel-opencl pocl mesa-libOpenCL "$updater_pkg" cardwire cardwire-gui
test -s /etc/OpenCL/vendors/rusticl.icd
test -e /usr/lib64/libRusticlOpenCL.so.1
test -x /usr/lib/opt/brave.com/brave-origin/brave-origin
test -x "$(cat /etc/run0edit/editor.conf)"
test -x /usr/bin/run0edit
test -f /usr/share/applications/brave-origin.desktop
test -f "/usr/share/applications/io.github.rfrench3.${updater_pkg}.desktop"
test ! -e /usr/share/applications/dev.getaurora.system-update.desktop
test -x /usr/libexec/uupd-update
test -s "/usr/share/${updater_pkg}/config.ini"
test -s "/usr/share/${updater_pkg}/KAboutData_OS.json"
test -s "/usr/share/${updater_pkg}/rebase-targets.json"
systemctl enable flatpak-preinstall.service cardwired.service
systemctl is-enabled cardwired.service >/dev/null
bash /ctx/signing/install.sh
test -s /usr/share/flatpak/remotes.d/flatpark.flatpakrepo
test -s /usr/share/flatpak/preinstall.d/pdfcraft.preinstall
test "$(kreadconfig6 --file /etc/xdg/kdeglobals --group General --key BrowserApplication)" = brave-origin.desktop
test "$(kreadconfig6 --file /etc/xdg/mimeapps.list --group 'Default Applications' --key application/pdf)" = ai.storyteller.pdfcraft.desktop
