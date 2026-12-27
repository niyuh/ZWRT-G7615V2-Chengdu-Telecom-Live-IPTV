#!/usr/bin/env bash
# Run the installed script against temporary paths and offline substitutes.
set -euo pipefail
export T=$1
mkdir -p "$T"/{bin,config,net/br-lan,net/br-pon-43/{bridge,brif/pon.43,brif/pon.3990}}
cp start.m3u "$T/all.m3u"
cp start.m3u "$T/aptv.m3u"
cp default.prefs "$T/preferences"
echo 'disabled' > "$T/config/zte_msd"
sed -e "s|/etc/cdiptv|$T|g;s|/www/iptv/|$T/|g;s|/tmp/cdiptv|$T/cdiptv|g;s|/usr/share/cdiptv|$PWD|g;s|/sys/class/net|$T/net|g;s|/etc/config|$T/config|g;s|/etc/init.d/zte-iptv-msd|$T/bin/service|g" cdiptv > "$T/backend"
cat > "$T/bin/uci" <<'MOCK'
#!/bin/sh
case "$*" in
    *network.lan.ipaddr) echo 192.0.2.9 ;;
    *network.lan.device) echo br-lan ;;
    *zte_msd.main.enabled) echo "${ACTIVE:-0}" ;;
    *zte_msd.main.cd_live) echo "${OWN:-0}" ;;
    *before_msd.main.enabled) echo 0 ;;
    *batch) cat > "$T/uci.calls" ;;
esac
MOCK
cat > "$T/bin/curl" <<'MOCK'
#!/bin/sh
while [ "$#" -gt 1 ]; do
    if [ "$1" = -o ]; then cp "$T/feed" "$2"; exit; fi
    shift
done
exit 1
MOCK
printf '%s\n' '#!/bin/sh' 'echo "inet 192.0.2.9/24"' > "$T/bin/ip"
printf '%s\n' '#!/bin/sh' 'echo "$1" >> "$T/service.calls"' > "$T/bin/service"
chmod +x "$T"/bin/*
export PATH="$T/bin:$PATH"
run_backend() { busybox ash "$T/backend" "$@"; }
cp "$T/input" "$T/feed"
run_backend info | grep -Fx br-pon-43
if run_backend enable; then exit 1; fi
run_backend check
cmp start.m3u "$T/aptv.m3u"
run_backend update
cmp "$T/list" "$T/all.m3u"
printf 'auto\n0 0 1\n+Station5\n-Station1\n' > "$T/cdiptv-settings"
run_backend save
cmp "$T/live" "$T/aptv.m3u"
if ACTIVE=1 run_backend enable; then exit 1; fi
test ! -f "$T/service.calls"
run_backend enable
grep -Fx "set zte_msd.main.mcast_iface='br-pon-43'" "$T/uci.calls"
grep -Fx "set zte_msd.main.enable_rtsp='0'" "$T/uci.calls"
grep -Fx "set zte_msd.main.enable_fcc='0'" "$T/uci.calls"
cp "$T/bad" "$T/feed"
if run_backend update; then exit 1; fi
cmp "$T/live" "$T/aptv.m3u"
sed 's/239.0.0./239.0.1./g' "$T/input" > "$T/feed"
run_backend update
run_backend restore
cmp "$T/live" "$T/aptv.m3u"
ACTIVE=1 OWN=1 run_backend disable
grep -Fx stop "$T/service.calls"
echo 'Offline service tests passed'
