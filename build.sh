#!/usr/bin/env bash
set -euo pipefail
umask 022
test "$(uname -s)" = Linux && test "$(uname -m)" = x86_64 && test "$(id -u)" != 0 || { echo 'Use an unprivileged Ubuntu 24.04 x86_64 user'; exit 1; }
case "$PWD" in *" "*) exit 2;; esac
export LC_ALL=C
ref=b3bbdd69ff3f9d1de95e8ab4d20d217a054fbe67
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
src-git luci https://github.com/fxfall/luci.git^f912581d5a20b29a852572510c97b9ea853e8d51
src-git routing https://github.com/openwrt/routing.git^bfe1c696846e6c5bf69df97d155f639879cf9729
src-git telephony https://github.com/openwrt/telephony.git^c58ec5a6703966dcccb53d0919698c8aba3a9ef5
END_FEEDS
diff -u ../expected-feeds <(sed -e '/^$/d' feeds.conf.default)
./scripts/feeds update -a
while read -r type name spec; do
  test "$(git -C "feeds/$name" rev-parse HEAD)" = "${spec##*^}"
done < ../expected-feeds
./scripts/feeds install -a
grep -Fxq 'PKG_RELEASE:=14' package/network/services/hostapd/Makefile
test ! -f package/network/services/hostapd/patches/050-Fix-OpenWrt-13156.patch
grep -Fxq 'PKG_RELEASE:=9' package/kernel/mt76/Makefile
git apply --check ../epon.patch
git apply ../epon.patch
node -e "new Function(require('fs').readFileSync('package/zte/luci-app-zte-pon/htdocs/luci-static/resources/view/zte-pon/status.js','utf8'))"
python3 ../aptv/guard.py
busybox ash -n package/zte/zte-iptv-msd/files/zte-iptv-msd.init
install -Dm644 ../15_g7615.js files/www/luci-static/resources/view/status/include/15_g7615.js
install -Dm755 ../aptv/95-cdiptv files/etc/uci-defaults/95-cdiptv
install -Dm644 ../aptv/render.awk files/usr/share/cdiptv/render.awk
install -Dm644 ../aptv/start.m3u files/etc/cdiptv/all.m3u
install -Dm644 ../aptv/default.prefs files/etc/cdiptv/preferences
install -Dm755 ../aptv/cdiptv files/usr/sbin/cdiptv
install -Dm644 ../aptv/channels.awk files/usr/share/cdiptv/channels.awk
install -Dm644 ../aptv/cd.js files/www/luci-static/resources/view/cdiptv.js
install -Dm644 ../aptv/menu.json files/usr/share/luci/menu.d/cdiptv.json
install -Dm644 ../aptv/acl.json files/usr/share/rpcd/acl.d/cdiptv.json
install -Dm644 ../aptv/start.m3u files/www/iptv/aptv.m3u
mkdir -p files/etc/cdiptv files/lib/upgrade/keep.d
printf '%s\n' /etc/cdiptv/ /www/iptv/aptv.m3u > files/lib/upgrade/keep.d/cdiptv
cat > .config <<'CONFIG'
CONFIG_TARGET_zte=y
CONFIG_TARGET_zte_zx279133=y
CONFIG_TARGET_zte_zx279133_DEVICE_zte_g7615v2=y
CONFIG_TARGET_ROOTFS_INITRAMFS=y
CONFIG_TARGET_ROOTFS_SQUASHFS=y
CONFIG_PACKAGE_luci-app-zte-iptv=y
CONFIG_PACKAGE_zte-iptv-msd=y
CONFIG_PACKAGE_curl=y
CONFIG_PACKAGE_ca-bundle=y
CONFIG_PACKAGE_zte-iptv-omcproxy=y
CONFIG_PACKAGE_luci-app-zte-pon=y
CONFIG_PACKAGE_kmod-zte-npu=y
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
for p in zte-iptv-msd curl ca-bundle wpad-openssl zte-wlan-caldata kmod-zte-npu-pon zte-pon-tools luci-app-zte-pon kmod-zte-npu kmod-mt7915e kmod-mt7916-firmware luci-app-zte-iptv zte-iptv-omcproxy firewall4 ppp-mod-pppoe odhcp6c ip-bridge luci-app-upnp miniupnpd-nftables; do
  grep -q "^$p " "$mf" || { echo "Missing $p"; exit 1; }
done
if grep -E '^(haproxy|miniupnpd-iptables|luci-app-(passwall[^ ]*|store|openclash|fwupdate|zte-oc)) ' "$mf"; then exit 1; fi
tar -xOf "$bin" sysupgrade-zte_g7615v2/root > ../cd-root.squashfs
unsquashfs -cat ../cd-root.squashfs www/iptv/aptv.m3u | cmp - ../../../../../aptv/start.m3u
unsquashfs -cat ../cd-root.squashfs usr/share/cdiptv/channels.awk | cmp - ../../../../../aptv/channels.awk
unsquashfs -cat ../cd-root.squashfs etc/cdiptv/preferences | cmp - ../../../../../aptv/default.prefs
unsquashfs -cat ../cd-root.squashfs etc/cdiptv/all.m3u | cmp - ../../../../../aptv/start.m3u
unsquashfs -cat ../cd-root.squashfs usr/sbin/cdiptv | cmp - ../../../../../aptv/cdiptv
unsquashfs -cat ../cd-root.squashfs www/luci-static/resources/view/status/include/15_g7615.js | cmp - ../../../../../15_g7615.js
unsquashfs -cat ../cd-root.squashfs etc/init.d/zte-iptv-msd > ../msd.check
grep -Fq '!cdiptv LAN only' ../msd.check
unsquashfs -cat ../cd-root.squashfs etc/config/zte_msd > ../msd.config
grep -Fq "option enabled '0'" ../msd.config
unsquashfs -cat ../cd-root.squashfs etc/uci-defaults/95-cdiptv | cmp - ../../../../../aptv/95-cdiptv
unsquashfs -cat ../cd-root.squashfs www/luci-static/resources/view/cdiptv.js | cmp - ../../../../../aptv/cd.js
unsquashfs -cat ../cd-root.squashfs usr/share/cdiptv/render.awk | cmp - ../../../../../aptv/render.awk
unsquashfs -cat ../cd-root.squashfs www/luci-static/resources/view/zte-pon/status.js > ../pon.check
grep -Fq 'g7615BaseHero' ../pon.check
mkdir "$out"
cp "$bin" "$ram" "$mf" "$out/"
cp ../../../../.config "$out/build.config"
cp ../../../../feeds.conf.default "$out/feeds.txt"
cd "$out"
echo "$ref" > upstream.txt
sha256sum *.bin *.itb *.manifest build.config feeds.txt upstream.txt > SHA256SUMS
sha256sum -c SHA256SUMS
test "$(cat upstream.txt)" = b3bbdd69ff3f9d1de95e8ab4d20d217a054fbe67
grep -E '^kmod-mt7915e .*be5ce791-r9$' *.manifest
bin=zwrt-zte-zx279133-zte_g7615v2-squashfs-sysupgrade.bin
sha256sum "$bin" | tee BIN.sha256
stat -c %s "$bin"
grep -E '^(luci-app-(upnp|zte-iptv)|miniupnpd|kmod-zte-npu|zte-pon-tools|kmod-mt7915e|zte-iptv-omcproxy|odhcp6c|ppp-mod-pppoe|firewall4)' *.manifest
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
