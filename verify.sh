#!/usr/bin/env bash
set -euo pipefail
bash -n build.sh
busybox ash -n aptv/cdiptv
busybox ash -n aptv/95-cdiptv
node test-status.cjs
node test-ui.cjs
python3 - <<'PY'
import json, pathlib
for path in pathlib.Path('aptv').glob('*.json'):
    json.loads(path.read_text())
assert pathlib.Path('aptv/start.m3u').read_text() == '#EXTM3U\n'
assert pathlib.Path('aptv/default.prefs').read_text().strip() == '0 0 1'
PY
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
cd aptv
busybox awk 'BEGIN{
    print "#EXTM3U"
    for(i=1;i<=100;i++){
        printf "#EXTINF:-1 tvg-name=\"Station%d\",Station%d\n",i,i
        printf "http://192.168.100.1:4022/udp/239.0.0.%d:5000\n",i
    }
}' > "$d/input"
busybox awk -f channels.awk "$d/input" > "$d/list"
printf '0 0 1\n+Station5\n-Station1\n' > "$d/prefs"
busybox awk -v lan=192.0.2.9 -f render.awk "$d/prefs" "$d/list" > "$d/live"
test "$(grep -c '^#EXTINF' "$d/live")" = 99
test "$(sed -n '3p' "$d/live")" = 'http://192.0.2.9:4022/udp/239.0.0.5:5000'
if grep -E 'catchup|rtsp|relay.invalid|,Station1$' "$d/live"; then exit 1; fi
for rule in '3s/239/127/' '3s/5000/65536/' '3s/239/239.999/' '3s/udp/rtsp/' '10,$d'; do
    sed "$rule" "$d/input" > "$d/bad"
    if busybox awk -f channels.awk "$d/bad" >/dev/null; then exit 1; fi
done
echo 'Live playlist checks passed'
bash ../test-relay.sh "$d"
