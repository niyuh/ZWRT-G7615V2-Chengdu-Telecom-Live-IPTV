'use strict';
'require view';
'require uci';

return view.extend({
    load: function() {
        return uci.load('firewall');
    },

    render: function() {
        function link(page, title) {
            return E('a', {
                'class': 'btn cbi-button cbi-button-action',
                'href': L.url('admin', 'network', 'firewall', page)
            }, [title]);
        }
        function field(value, fallback) {
            if (Array.isArray(value)) value = value.join('、');
            return document.createTextNode(String(value || fallback));
        }
        var rules = uci.sections('firewall', 'redirect').filter(function(r) {
            return (r.target || 'DNAT').toUpperCase() === 'DNAT';
        });
        var rows = rules.map(function(r) {
            var off = /^(0|no|off|false|disabled)$/i.test(r.enabled);
            return E('tr', {'class':'tr'}, [
                E('td', {'class':'td'}, [field(r.name, '未命名')]),
                E('td', {'class':'td'}, [field(r.src, '未指定'), ' · ', field(r.src_dport, '未限定')]),
                E('td', {'class':'td'}, [field(r.dest_ip, '未指定'), ' · ', field(r.dest_port, '原端口')]),
                E('td', {'class':'td'}, [off ? '已停用' : '已启用'])
            ]);
        });
        var table = E('table', {'class':'table'}, [
            E('tr', {'class':'tr'}, ['名称','来源区域 · 外部端口','目标设备 · 内部端口','配置'].map(function(s) {
                return E('th', {'class':'th'}, [s]);
            }))
        ].concat(rows));
        return E('div', {}, [
            E('h2', {}, ['防火墙']),
            E('section', {'class':'cbi-section'}, [
                E('h3', {}, ['端口映射']),
                E('p', {}, ['把指定端口的请求转到内网设备。这里只列出静态映射，启用不代表公网可达。']),
                rows.length ? E('div', {style:'overflow-x:auto'}, [table]) : E('p', {}, ['暂无静态端口映射。']),
                link('forwards', '管理端口映射')
            ]),
            E('section', {'class':'cbi-section'}, [
                E('h3', {}, ['访问控制']),
                E('p', {}, ['允许或阻止指定设备、协议或端口的通信。修改前请确认不会阻断当前管理连接。']),
                link('rules', '管理访问规则')
            ]),
            E('details', {'class':'cbi-section'}, [
                E('summary', {style:'cursor:pointer'}, ['高级设置说明']),
                E('p', {}, ['“区域与转发”用于管理内外网之间的通信和硬件加速。“地址转换”用于修改出站地址。“IP 集合”用于批量匹配地址。'])
            ])
        ]);
    },
    handleSave: null, handleSaveApply: null, handleReset: null
});
