"""Only edit LuCI menus, labels and rendering in the pinned checkout."""
import json
from pathlib import Path

luci = Path('feeds/luci')
iptv = Path('package/zte/luci-app-zte-iptv/root/usr/share/luci/menu.d/luci-app-zte-iptv.json')
firewall = luci / 'applications/luci-app-firewall/root/usr/share/luci/menu.d/luci-app-firewall.json'
status = luci / 'modules/luci-mod-status/htdocs/luci-static/resources/view/status/nftables.js'
forwards = luci / 'applications/luci-app-firewall/htdocs/luci-static/resources/view/firewall/forwards.js'

def save(path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + '\n')

def replace_once(src, old, new):
    if src.count(old) != 1:
        raise RuntimeError('Review changed LuCI source: ' + old[:60])
    return src.replace(old, new)

root = 'admin/network/zte-iptv'
menu = json.loads(iptv.read_text())
parent = menu[root]
assert parent['action'] == {'type': 'view', 'path': 'zte-iptv/main'}
menu[root + '/setup'] = dict(title='专网设置', order=10, action=parent['action'])
parent['action'] = dict(type='alias', path=root + '/setup')
save(iptv, menu)

root = 'admin/network/firewall'
menu = json.loads(firewall.read_text())
assert menu[root]['action']['path'] == root + '/zones'
menu[root]['action']['path'] = root + '/home'
menu[root + '/home'] = dict(title='常用功能', order=1, action=dict(type='view', path='firewall/home'))
for key, title, order in [('forwards','端口映射',10), ('rules','访问规则',20),
                          ('zones','区域与转发',30), ('snats','地址转换',40), ('ipsets','IP 集合',45)]:
    menu[root + '/' + key].update(title=title, order=order)
save(firewall, menu)

s = forwards.read_text()
for old, new in [
    ('Firewall - Port Forwards', '防火墙 · 端口映射'),
    ('Port Forwards', '端口映射'),
    ('Port forwarding allows remote computers on the Internet to connect to a specific computer or service within the private LAN.',
     '点“添加”，选择协议和来源区域，填写外部端口、目标设备和内部端口。确认后保存并应用。只开放必要端口。'),
    ('Source zone', '来源区域（外网通常为 wan）'),
    ('Internal zone', '目标区域（内网通常为 lan）'),
    ('External port', '外部端口'),
    ('Internal IP address', '目标设备 IP'),
    ('Internal port', '设备服务端口'),
    ('Match incoming traffic directed at the given destination port or port range on this host', '从外部连接时使用的端口。'),
    ('Redirect matched incoming traffic to the specified internal host', '选择接收请求的设备，建议为它固定局域网 IP。'),
    ('Redirect matched incoming traffic to the given port on the internal host', '填写设备实际监听的端口。留空表示沿用外部端口。')
]:
    s = replace_once(s, "_('" + old + "')", json.dumps(new, ensure_ascii=False))
forwards.write_text(s)

s = status.read_text()
start = s.index('\t\tfor (let t of nft.nftables)', s.index('render([nft, ipt, ipt6])'))
end = s.index('\t\treturn view;', start)
s = s[:start] + """        const list = nft.nftables;
        const tables = list.filter(t => t.table);
        const rules = list.filter(t => t.rule);
        const chains = list.filter(t => t.chain && t.chain.table === 'fw4' && t.chain.family === 'inet');
        const fw4 = tables.some(t => t.table.family === 'inet' && t.table.name === 'fw4');
        const details = E('details', { 'class': 'cbi-section' }, [
            E('summary', { style: 'cursor:pointer' }, ['查看完整规则（高级）'])
        ]);
        details.addEventListener('toggle', () => {
            if (!details.open || details.childElementCount > 1) return;
            for (const t of tables)
                details.appendChild(this.renderTable(list, t.table));
        });
        view.appendChild(E('h2', {}, ['防火墙状态']));
        view.appendChild(E('section', {'class':'cbi-section'}, [
            E('h3', {}, [fw4 ? '已加载系统防火墙规则表' : '未检测到系统防火墙规则表']),
            E('p', {}, ['当前共 ' + tables.length + ' 张规则表，' + rules.length + ' 条规则。']),
            E('p', {}, [chains.some(t => t.chain.hook === 'input') && chains.some(t => t.chain.hook === 'forward')
                ? '已检测到访问光猫和转发流量的处理链。具体放行范围取决于各条规则。'
                : '未检测到完整的输入和转发链，请核对防火墙配置。']),
            E('a', {'class':'btn cbi-button', href:L.url('admin','network','firewall')}, ['管理防火墙'])
        ]));
        view.appendChild(details);
""" + s[end:]
status.write_text(replace_once(s, "_('No nftables ruleset loaded.')", "'未能读取防火墙规则，请检查服务状态和查看权限。'"))
