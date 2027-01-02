#!/usr/bin/env bash
set -euo pipefail
umask 022
test "$(uname -s)" = Linux && test "$(uname -m)" = x86_64 && test "$(id -u)" != 0 || { echo 'Use an unprivileged Ubuntu 24.04 x86_64 user'; exit 1; }
case "$PWD" in *" "*) exit 2;; esac
export LC_ALL=C
ref=7881a42bb6e71e46e6e44636008aa8ec60dc94bf
theme_ref=f701b1fb978e21a24992f977f690670c9029557d
project=$PWD
# Cache restore runs before git init. Reject stale checkouts, outputs and symlinks.
if [[ -e source-zwrt || -L source-zwrt ]]; then
  [[ ${ZWRT_CACHE:-0} == 1 && -d source-zwrt && ! -L source-zwrt ]] || exit 1
  shopt -s dotglob nullglob
  for entry in source-zwrt/*; do
    case "$entry" in
      source-zwrt/dl|source-zwrt/.ccache) [[ -d "$entry" && ! -L "$entry" ]] || exit 1 ;;
      *) echo "Unexpected build input: $entry" >&2; exit 1 ;;
    esac
  done
  shopt -u dotglob nullglob
fi
test ! -e result && test ! -e expected-feeds || { echo 'Use a new directory'; exit 1; }
if [[ "${1:-}" = --deps ]]; then
  sudo apt-get update
  sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y busybox antlr3 asciidoc autoconf automake autopoint binutils bison build-essential  bzip2 ccache clang cmake cpio curl device-tree-compiler ecj fastjar flex gawk gettext gcc-multilib  g++-multilib git gnutls-dev gperf help2man intltool lib32gcc-s1 libc6-dev-i386 libelf-dev  libglib2.0-dev libgmp3-dev libltdl-dev libmpc-dev libmpfr-dev libncurses-dev libpython3-dev  libreadline-dev libssl-dev libtool libyaml-dev libz-dev lld llvm mkisofs  ninja-build p7zip p7zip-full patch pkgconf python3 python3-pip python3-ply python3-docutils  python3-pyelftools qemu-utils re2c rsync scons squashfs-tools subversion swig texinfo uglifyjs  unzip wget xmlto xxd zlib1g-dev zstd
fi
bash verify.sh
git init -q source-zwrt
cd source-zwrt
git remote add origin https://github.com/fxfall/ZWRT.git
git fetch --depth=1 origin "$ref"
git checkout --detach FETCH_HEAD
test "$(git rev-parse HEAD)" = "$ref"
cat > ../expected-feeds <<'END_FEEDS'
src-git packages https://github.com/immortalwrt/packages.git^3f37537ae8f410bd300852330a0e540d71c70a95
src-git luci https://github.com/fxfall/luci.git^7820df4d4255e07833767c0ccb93ec48f30b4da6
src-git routing https://github.com/openwrt/routing.git^bfe1c696846e6c5bf69df97d155f639879cf9729
src-git telephony https://github.com/openwrt/telephony.git^c58ec5a6703966dcccb53d0919698c8aba3a9ef5
END_FEEDS
diff -u ../expected-feeds <(sed -e '/^$/d' feeds.conf.default)
# Pinned prebuilt LuCI assets, no remote installer or Node toolchain on the device.
theme=package/luci-theme-lxinwrt
git init -q "$theme"
git -C "$theme" fetch --depth=1 https://github.com/52Lxcloud/luci-theme-lxinwrt.git "$theme_ref"
git -C "$theme" checkout --detach FETCH_HEAD
test "$(git -C "$theme" rev-parse HEAD)" = "$theme_ref"
python3 - "$theme/root/usr/share" <<'PY'
import json, pathlib, sys
root = pathlib.Path(sys.argv[1])
acl = json.loads((root/'rpcd/acl.d/luci-theme-lxinwrt.json').read_text())
assert set(acl['luci-theme-lxinwrt']) == {'description','read'}
path = root/'luci/menu.d/luci-theme-lxinwrt.json'
menu = json.loads(path.read_text())
item = menu['admin/dashboard']
assert item['action']['path'] == 'lxinwrt/dashboard'
assert item['depends']['acl'] == ['luci-theme-lxinwrt']
# Keep the native overview with PON, CPU and NPU data as the landing page.
item.update(order=15, title='仪表盘')
path.write_text(json.dumps(menu, ensure_ascii=False, indent=2) + '\n')
PY
for js in menu-lxinwrt view/lxinwrt/dashboard; do
  node -e "new Function(require('fs').readFileSync(process.argv[1],'utf8'))" "$theme/htdocs/luci-static/resources/$js.js"
done
./scripts/feeds update -a
while read -r type name spec; do
  test "$(git -C "feeds/$name" rev-parse HEAD)" = "${spec##*^}"
done < ../expected-feeds
./scripts/feeds install -a
grep -Fxq 'PKG_RELEASE:=18' package/network/services/hostapd/Makefile
test ! -f package/network/services/hostapd/patches/050-Fix-OpenWrt-13156.patch
grep -Fxq 'PKG_RELEASE:=10' package/kernel/mt76/Makefile
grep -Fxq 'PKG_SOURCE_VERSION:=d51a5f8f10cf69823c7a7711f8b856d868edade4' package/kernel/mt76/Makefile
test -s package/kernel/mt76/patches/310-mt7915-l1-recovery-timeout-and-sta-wait.patch
iptv=package/zte/luci-app-zte-iptv
busybox ash -n "$iptv/root/usr/sbin/zte-iptv-ctl"
node -e "new Function(require('fs').readFileSync(process.argv[1],'utf8'))" "$iptv/htdocs/luci-static/resources/view/zte-iptv/main.js"
{
  for fn in add_unique_word get_section_ports_raw is_candidate_lan_port set_bridge_ports; do
    sed -n "/^${fn}() {$/,/^}$/p" "$iptv/root/usr/sbin/zte-iptv-ctl"
  done
  cat ../test-bridge.sh
} | busybox ash
git apply --check ../epon.patch
git apply ../epon.patch
node -e "new Function(require('fs').readFileSync('package/zte/luci-app-zte-pon/htdocs/luci-static/resources/view/zte-pon/status.js','utf8'))"
python3 ../aptv/guard.py
python3 ../ui/apply.py
node ../ui/test.cjs
busybox ash -n package/zte/zte-iptv-msd/files/zte-iptv-msd.init
# Install and verify the same set of files, including LuCI menu and RPC ACL.
overlay=(
  '755 ui/99-g7615-offload etc/uci-defaults/99-g7615-offload'
  '644 ui/home.js www/luci-static/resources/view/firewall/home.js'
  '644 15_g7615.js www/luci-static/resources/view/status/include/15_g7615.js'
  '755 aptv/95-cdiptv etc/uci-defaults/95-cdiptv'
  '644 aptv/render.awk usr/share/cdiptv/render.awk'
  '644 aptv/start.m3u etc/cdiptv/all.m3u'
  '644 aptv/default.prefs etc/cdiptv/preferences'
  '755 aptv/cdiptv usr/sbin/cdiptv'
  '644 aptv/channels.awk usr/share/cdiptv/channels.awk'
  '644 aptv/cd.js www/luci-static/resources/view/cdiptv.js'
  '644 aptv/menu.json usr/share/luci/menu.d/cdiptv.json'
  '644 aptv/acl.json usr/share/rpcd/acl.d/cdiptv.json'
  '644 aptv/start.m3u www/iptv/aptv.m3u'
)
for entry in "${overlay[@]}"; do
  read -r mode src dst <<< "$entry"
  install -Dm"$mode" "$project/$src" "files/$dst"
done
mkdir -p files/lib/upgrade/keep.d
printf '%s\n' /etc/cdiptv/ /www/iptv/aptv.m3u > files/lib/upgrade/keep.d/cdiptv
cat > .config <<'CONFIG'
CONFIG_TARGET_zte=y
CONFIG_TARGET_zte_zx279133=y
CONFIG_TARGET_zte_zx279133_DEVICE_zte_g7615v2=y
CONFIG_TARGET_ROOTFS_INITRAMFS=y
CONFIG_TARGET_ROOTFS_SQUASHFS=y
CONFIG_PACKAGE_luci-app-zte-iptv=y
CONFIG_PACKAGE_zte-iptv-msd=y
# CONFIG_PACKAGE_zte-iptv-epg-shanghai is not set
CONFIG_PACKAGE_curl=y
CONFIG_PACKAGE_flock=y
CONFIG_PACKAGE_ca-bundle=y
CONFIG_PACKAGE_zte-iptv-omcproxy=y
CONFIG_PACKAGE_luci-app-zte-pon=y
CONFIG_PACKAGE_kmod-nnp=y
CONFIG_PACKAGE_nnp-firmware=y
CONFIG_PACKAGE_kmod-zte-nnp-wed=y
CONFIG_PACKAGE_luci-app-zte-sqm=y
CONFIG_PACKAGE_luci-theme-argon=y
CONFIG_PACKAGE_luci-theme-lxinwrt=y
CONFIG_PACKAGE_kmod-wireguard=y
CONFIG_PACKAGE_wireguard-tools=y
CONFIG_PACKAGE_luci-proto-wireguard=y
# CONFIG_PACKAGE_luci-app-prism is not set
# CONFIG_PACKAGE_luci-app-zmesh is not set
# CONFIG_PACKAGE_zmeshd is not set
# CONFIG_PACKAGE_zmesh-agent is not set
CONFIG_PACKAGE_kmod-mt7915e=y
CONFIG_PACKAGE_kmod-mt7916-firmware=y
CONFIG_PACKAGE_wpad-openssl=y
CONFIG_PACKAGE_zte-wlan-caldata=y
# CONFIG_PACKAGE_luci-app-zte-oc is not set
CONFIG_PACKAGE_ppp-mod-pppoe=y
CONFIG_PACKAGE_odhcp6c=y
CONFIG_PACKAGE_firewall4=y
CONFIG_PACKAGE_ip-bridge=y
CONFIG_PACKAGE_tcpdump-mini=y
CONFIG_PACKAGE_luci-i18n-base-zh-cn=y
CONFIG_PACKAGE_luci-i18n-firewall-zh-cn=y
CONFIG_PACKAGE_luci-app-upnp=y
CONFIG_PACKAGE_luci-i18n-upnp-zh-cn=y
CONFIG_PACKAGE_miniupnpd-nftables=y
# CONFIG_PACKAGE_haproxy is not set
# CONFIG_PACKAGE_luci-app-fwupdate is not set
CONFIG
if [[ ${ZWRT_CACHE:-0} == 1 ]]; then
  printf '%s\n' CONFIG_DEVEL=y CONFIG_CCACHE=y >> .config
fi
make defconfig
if [[ ${ZWRT_CACHE:-0} == 1 ]]; then
  grep -Fxq CONFIG_CCACHE=y .config
  # Count hits for this build only. Keep the cached object files.
  mkdir -p .ccache
  CCACHE_DIR="$PWD/.ccache" ccache --zero-stats || echo "ccache stats reset unavailable"
fi
grep -Fxq CONFIG_TARGET_zte_zx279133_DEVICE_zte_g7615v2=y .config
grep -Fxq CONFIG_PACKAGE_luci-app-zte-iptv=y .config
grep -Fxq CONFIG_PACKAGE_miniupnpd-nftables=y .config
grep -Fxq CONFIG_PACKAGE_luci-app-upnp=y .config
grep -Eq '^[[:space:]]*option[[:space:]]+enabled[[:space:]]+0[[:space:]]*$' feeds/packages/net/miniupnpd/files/upnpd.config
for p in kmod-nnp kmod-zte-nnp-wed nnp-firmware luci-app-zte-sqm luci-theme-argon luci-theme-lxinwrt kmod-wireguard wireguard-tools luci-proto-wireguard; do
  grep -Fxq "CONFIG_PACKAGE_$p=y" .config || { echo "Missing config: $p"; exit 1; }
done
echo "::notice::Configuration verified"
make -j4 download
df -h .
make -j"${JOBS:-2}" || make -j1 V=s
out=$PWD/../result
cd bin/targets/zte/zx279133
shopt -s nullglob
bin=(*-zte_g7615v2-squashfs-sysupgrade.bin)
ram=(*-zte_g7615v2-initramfs.itb)
mf=(*-zte_g7615v2.manifest)
[[ ${#bin[@]} == 1 && ${#ram[@]} == 1 && ${#mf[@]} == 1 ]]
test -s "$bin" && test -s "$ram" || exit 1
for p in flock kmod-leds-pwm zte-iptv-msd curl ca-bundle wpad-openssl zte-wlan-caldata kmod-zte-nnp-wed nnp-firmware luci-theme-argon luci-theme-lxinwrt kmod-wireguard wireguard-tools luci-proto-wireguard zte-pon-tools luci-app-zte-pon kmod-nnp kmod-mt7915e kmod-mt7916-firmware luci-app-zte-iptv zte-iptv-omcproxy firewall4 ppp-mod-pppoe odhcp6c ip-bridge luci-app-upnp miniupnpd-nftables; do
  grep -q "^$p " "$mf" || { echo "Missing $p"; exit 1; }
done
if grep -E '^(zmeshd|zmesh-agent|luci-app-prism|luci-app-zmesh|zte-iptv-epg-shanghai|haproxy|miniupnpd-iptables|luci-app-(passwall[^ ]*|store|openclash|fwupdate|zte-oc)) ' "$mf"; then exit 1; fi
for pkg in 'luci-app-zte-iptv - 2.0.0-r31' 'zte-iptv-msd - 1.0.0-r14' 'zte-pon-tools - 3.0-r41' 'luci-app-zte-sqm - 2.3.0-r13' 'sqm-npu-policy - 43'; do
  grep -Fxq "$pkg" "$mf" || { echo "Unexpected package version: $pkg"; exit 1; }
done
tar -xOf "$bin" sysupgrade-zte_g7615v2/root > ../cd-root.squashfs
for entry in "${overlay[@]}"; do
  read -r mode src dst <<< "$entry"
  unsquashfs -cat ../cd-root.squashfs "$dst" | cmp - "$project/$src"
done
unsquashfs -cat ../cd-root.squashfs etc/init.d/zte-iptv-msd > ../msd.check
grep -Fq '!cdiptv LAN only' ../msd.check
unsquashfs -cat ../cd-root.squashfs etc/config/zte_msd > ../msd.config
grep -Fq "option enabled '0'" ../msd.config
unsquashfs -cat ../cd-root.squashfs www/luci-static/resources/view/zte-pon/status.js > ../pon.check
grep -Fq 'g7615BaseHero' ../pon.check
for app in luci-app-zte-iptv luci-app-firewall; do
  unsquashfs -cat ../cd-root.squashfs "usr/share/luci/menu.d/$app.json" > "../$app.json"
done
python3 - <<'PY'
import json
for app, root, target in [('luci-app-zte-iptv','zte-iptv','zte-iptv/main'), ('luci-app-firewall','firewall','firewall/home')]:
    with open('../' + app + '.json') as f:
        menu = json.load(f)
    entry = menu['admin/network/' + root]
    assert menu[entry['action']['path']]['action']['path'] == target
PY
for resource in menu-lxinwrt view/lxinwrt/dashboard; do
  unsquashfs -cat ../cd-root.squashfs "www/luci-static/resources/$resource.js" | node -e "new Function(require('fs').readFileSync(0,'utf8'))"
done
mkdir "$out"
unsquashfs -ll ../cd-root.squashfs etc/rc.d > "$out/startup-links.txt"
grep -q '/etc/rc.d/S' "$out/startup-links.txt"
cp "$bin" "$ram" "$mf" "$out/"
cp "$project/source-zwrt/.config" "$out/build.config"
cp "$project/source-zwrt/feeds.conf.default" "$out/feeds.txt"
cd "$out"
echo "$ref" > upstream.txt
echo "$theme_ref" > lxinwrt.txt
printf '%s\n' "2.0.0-rc1" "${GITHUB_SHA:-local}" > build-version.txt
sha256sum *.bin *.itb *.manifest build.config feeds.txt lxinwrt.txt upstream.txt build-version.txt startup-links.txt > SHA256SUMS
sha256sum -c SHA256SUMS
grep -E '^kmod-mt7915e .*d51a5f8f-r10$' *.manifest
bin=zwrt-zte-zx279133-zte_g7615v2-squashfs-sysupgrade.bin
sha256sum "$bin" | tee BIN.sha256
stat -c %s "$bin"
grep -E '^(luci-app-(upnp|zte-iptv)|miniupnpd|kmod-nnp|zte-pon-tools|kmod-mt7915e|zte-iptv-omcproxy|odhcp6c|ppp-mod-pppoe|firewall4)' *.manifest
python3 - "$bin" <<'PY'
import sys,json,tarfile
data=open(sys.argv[1],'rb').read()
idx=data.rfind(b'FWx0')
assert idx>0
end=data.rfind(b'}',0,idx)
for off in range(end,max(0,end-65536),-1):
    if data[off]!=123: continue
    try: obj=json.loads(data[off:end+1])
    except ValueError: continue
    if 'supported_devices' in obj: break
else: raise ValueError('No metadata')
print(obj)
assert 'zte,g7615v2' in obj['supported_devices']
assert obj['version']['board']=='zte_g7615v2'
with tarfile.open(sys.argv[1]) as tf:
    sizes={m.name:m.size for m in tf}
    print(sizes)
    assert any(k.endswith('/kernel') and 0<v<=16777216 for k,v in sizes.items())
    assert any(k.endswith('/root') and 0<v<216*1048576 for k,v in sizes.items())
PY
