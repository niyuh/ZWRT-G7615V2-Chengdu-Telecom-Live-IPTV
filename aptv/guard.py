"""Apply scoped live-only settings to the pinned upstream init script."""
from pathlib import Path

path = Path('package/zte/zte-iptv-msd/files/zte-iptv-msd.init')
source = path.read_text()

def insert(anchor, addition):
    global source
    if source.count(anchor) != 1:
        raise RuntimeError('Upstream init changed: ' + anchor)
    source = source.replace(anchor, anchor + addition)

insert('# Managed by zte-iptv-msd (pure fw4)\n\tEOF\n', r'''	if [ "${cd_live:-0}" = 1 ]; then
		printf '%s\n' 'iifname != { "br-lan", "lo" } tcp dport 4022 counter drop comment "!cdiptv LAN only"' >> "$tmp_in"
	fi
''')
insert('config_get_bool en_rtsp main enable_rtsp 1\n', '''	local cd_live
	config_get_bool cd_live main cd_live 0
	if [ "$cd_live" = 1 ]; then
		bind_scope=lan
		port=4022
		en_fcc=0
		en_rtsp=0
		def_fcc=""
	fi
''')
path.write_text(source)
