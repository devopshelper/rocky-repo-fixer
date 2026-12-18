#!/usr/bin/env bash
# fix-rocky-repos.sh - Rocky Linux 9
# Fast mirrors + dnf-automatic every 2 hours (download only, no auto-install)
# Usage:  chmod +x fix-rocky-repos.sh && sudo ./fix-rocky-repos.sh
# Optional: UPDATE_NOW=1 sudo -E ./fix-rocky-repos.sh   (also runs dnf update now)
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Please run as root." >&2
  exit 1
fi

. /etc/os-release
case "$VERSION_ID" in
  9*) ;;
  *) echo "Expected Rocky 9, found VERSION_ID=$VERSION_ID - aborting." >&2; exit 1 ;;
esac

TS="$(date +%Y%m%d-%H%M%S)"
echo "==> Backing up current config to /root/*.backup-$TS"
[ -d /etc/yum.repos.d ] && cp -a /etc/yum.repos.d "/root/yum.repos.d.backup-$TS" || true
[ -f /etc/dnf/dnf.conf ] && cp -a /etc/dnf/dnf.conf "/root/dnf.conf.backup-$TS" || true
mkdir -p /etc/yum.repos.d /etc/dnf /etc/pki/rpm-gpg

echo "==> Restoring any repo files moved into /home"
shopt -s nullglob
for f in /home/*.repo; do
  b="$(basename "$f")"
  if [ ! -e "/etc/yum.repos.d/$b" ]; then
    echo "    $f -> /etc/yum.repos.d/$b"
    mv "$f" /etc/yum.repos.d/
  fi
done
shopt -u nullglob

echo "==> Ensuring GPG keys"
[ -f /etc/pki/rpm-gpg/RPM-GPG-KEY-Rocky-9 ] || curl -fsSL -o /etc/pki/rpm-gpg/RPM-GPG-KEY-Rocky-9 https://mirror.yer.az/rocky-linux/RPM-GPG-KEY-Rocky-9 || true
[ -f /etc/pki/rpm-gpg/RPM-GPG-KEY-EPEL-9 ] || curl -fsSL -o /etc/pki/rpm-gpg/RPM-GPG-KEY-EPEL-9 https://mirrors.ustc.edu.cn/epel/RPM-GPG-KEY-EPEL-9 || true
[ -f /etc/pki/rpm-gpg/RPM-GPG-KEY-rpmfusion-free-el-9 ] || curl -fsSL -o /etc/pki/rpm-gpg/RPM-GPG-KEY-rpmfusion-free-el-9 https://mirrors.ustc.edu.cn/rpmfusion/free/el/RPM-GPG-KEY-rpmfusion-free-el-9 || true

echo "==> Rocky repos (mirror.yer.az)"
cat > /etc/yum.repos.d/rocky.repo <<"EOF"
[baseos]
name=Rocky Linux $releasever - BaseOS
baseurl=https://mirror.yer.az/rocky-linux/$releasever/BaseOS/$basearch/os/
enabled=1
countme=1
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-Rocky-9
metadata_expire=6h

[appstream]
name=Rocky Linux $releasever - AppStream
baseurl=https://mirror.yer.az/rocky-linux/$releasever/AppStream/$basearch/os/
enabled=1
countme=1
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-Rocky-9
metadata_expire=6h

[crb]
name=Rocky Linux $releasever - CRB
baseurl=https://mirror.yer.az/rocky-linux/$releasever/CRB/$basearch/os/
enabled=1
countme=1
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-Rocky-9
metadata_expire=6h
EOF

cat > /etc/yum.repos.d/rocky-extras.repo <<"EOF"
[extras]
name=Rocky Linux $releasever - Extras
baseurl=https://mirror.yer.az/rocky-linux/$releasever/extras/$basearch/os/
enabled=1
countme=1
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-Rocky-9
metadata_expire=6h
EOF

echo "==> EPEL repos (USTC - fresh; do not use stale snapshots)"
cat > /etc/yum.repos.d/epel.repo <<"EOF"
[epel]
name=Extra Packages for Enterprise Linux 9 - $basearch
baseurl=https://mirrors.ustc.edu.cn/epel/9/Everything/$basearch/
enabled=1
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-EPEL-9

[epel-debuginfo]
name=Extra Packages for Enterprise Linux 9 - $basearch - Debug
baseurl=https://mirrors.ustc.edu.cn/epel/9/Everything/$basearch/debug/
enabled=0
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-EPEL-9

[epel-source]
name=Extra Packages for Enterprise Linux 9 - $basearch - Source
baseurl=https://mirrors.ustc.edu.cn/epel/9/Everything/source/tree/
enabled=0
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-EPEL-9
EOF

cat > /etc/yum.repos.d/epel-testing.repo <<"EOF"
[epel-testing]
name=Extra Packages for Enterprise Linux 9 - $basearch - Testing
baseurl=https://mirrors.ustc.edu.cn/epel/testing/9/Everything/$basearch/
enabled=0
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-EPEL-9

[epel-testing-debuginfo]
name=Extra Packages for Enterprise Linux 9 - $basearch - Testing - Debug
baseurl=https://mirrors.ustc.edu.cn/epel/testing/9/Everything/$basearch/debug/
enabled=0
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-EPEL-9

[epel-testing-source]
name=Extra Packages for Enterprise Linux 9 - $basearch - Testing - Source
baseurl=https://mirrors.ustc.edu.cn/epel/testing/9/Everything/source/tree/
enabled=0
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-EPEL-9
EOF

# Cisco openh264 mirror is unreachable from here; EPEL noopenh264 shim covers libopenh264.so.7
if [ -f /etc/yum.repos.d/epel-cisco-openh264.repo ]; then
  sed -i -E "s/^enabled=.*/enabled=0/" /etc/yum.repos.d/epel-cisco-openh264.repo
fi

echo "==> Docker repo (Aliyun)"
cat > /etc/yum.repos.d/docker-ce.repo <<"EOF"
[docker-ce-stable]
name=Docker CE Stable - $basearch
baseurl=https://mirrors.aliyun.com/docker-ce/linux/centos/$releasever/$basearch/stable
enabled=1
gpgcheck=1
gpgkey=https://mirrors.aliyun.com/docker-ce/linux/centos/gpg
EOF

echo "==> RPM Fusion repo (USTC, baseurl pinned - no metalink)"
cat > /etc/yum.repos.d/rpmfusion-free-updates.repo <<"EOF"
[rpmfusion-free-updates]
name=RPM Fusion for EL 9 - Free - Updates
baseurl=https://mirrors.ustc.edu.cn/rpmfusion/free/el/updates/9/x86_64/
enabled=1
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-rpmfusion-free-el-9
EOF
if [ -f /etc/yum.repos.d/rpmfusion-free-updates-testing.repo ]; then
  sed -i -E "s/^enabled=.*/enabled=0/" /etc/yum.repos.d/rpmfusion-free-updates-testing.repo
fi

echo "==> Tuning dnf.conf (IPv4, short timeouts)"
touch /etc/dnf/dnf.conf
for kv in "ip_resolve=4" "timeout=15" "retries=2" "installonly_limit=3"; do
  k="${kv%%=*}"
  if grep -q "^${k}=" /etc/dnf/dnf.conf; then
    sed -i -E "s/^${k}=.*/${kv}/" /etc/dnf/dnf.conf
  else
    echo "$kv" >> /etc/dnf/dnf.conf
  fi
done

echo "==> Refreshing metadata"
dnf clean metadata || true
timeout 180 dnf makecache

echo "==> Installing and scheduling dnf-automatic (every 2 hours, download only)"
dnf -y install dnf-automatic
if [ -f /etc/dnf/automatic.conf ]; then
  sed -i -E "s/^upgrade_type.*$/upgrade_type = default/" /etc/dnf/automatic.conf
  sed -i -E "s/^download_updates.*$/download_updates = yes/" /etc/dnf/automatic.conf
  sed -i -E "s/^apply_updates.*$/apply_updates = no/" /etc/dnf/automatic.conf
  sed -i -E "s/^emit_via.*$/emit_via = stdio/" /etc/dnf/automatic.conf
fi
mkdir -p /etc/systemd/system/dnf-automatic.timer.d
cat > /etc/systemd/system/dnf-automatic.timer.d/override.conf <<"EOF"
[Timer]
# every 2 hours
OnCalendar=
OnCalendar=*-*-* 00/2:00:00
RandomizedDelaySec=0
Persistent=true
EOF
systemctl daemon-reload
systemctl enable --now dnf-automatic.timer

if [ "${UPDATE_NOW:-0}" = "1" ]; then
  echo "==> UPDATE_NOW=1 - running dnf update"
  dnf -y update
fi

echo "==> Done. Enabled repos:"
dnf -q repolist --enabled || true
systemctl list-timers dnf-automatic.timer --no-pager || true
echo "Updates available (if any):"
dnf -q check-update || true
