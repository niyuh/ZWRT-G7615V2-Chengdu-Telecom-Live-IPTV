const fs = require('node:fs'), assert = require('node:assert/strict');
const read = p => fs.readFileSync(p,'utf8');
const menu = JSON.parse(read('package/zte/luci-app-zte-iptv/root/usr/share/luci/menu.d/luci-app-zte-iptv.json'));
const cd = JSON.parse(read('../aptv/menu.json'));
const fw = JSON.parse(read('feeds/luci/applications/luci-app-firewall/root/usr/share/luci/menu.d/luci-app-firewall.json'));
const base = 'admin/network/zte-iptv';
assert.deepEqual(menu[base].depends.acl,['luci-app-zte-iptv']);
assert.equal(menu[menu[base].action.path].action.path,'zte-iptv/main');
assert.deepEqual(cd[base+'/chengdu'].depends.acl,['cdiptv']);
assert.equal(cd[base+'/chengdu'].action.path,'cdiptv');
assert(!cd['admin/network/cdiptv']);
assert.equal(fw[fw['admin/network/firewall'].action.path].action.path, 'firewall/home');
assert.deepEqual(fw['admin/network/firewall'].depends.acl,['luci-app-firewall']);
new Function(read('feeds/luci/applications/luci-app-firewall/htdocs/luci-static/resources/view/firewall/forwards.js'));
const view = {extend:x=>x}, L = {url:(...a)=>a.join('/')};
function E(tag,attrs={},children=[]) {
    return {tag,attrs,children,appendChild(x){this.children.push(x)},
        addEventListener(k,cb){this[k]=cb},get childElementCount(){return this.children.length}};
}
let rows = [];
const home = new Function('view','uci','L','E','document',read('../ui/home.js'))(
    view,{sections:()=>rows},L,E,{createTextNode:text=>({text})});
assert.match(JSON.stringify(home.render()), /暂无静态/);
rows = [{name:'NAS',src:'wan',src_dport:'97',dest_port:'8443',enabled:'0'}, {target:'SNAT',name:'omit'}];
const before = JSON.stringify(rows), html = JSON.stringify(home.render());
assert.match(html,/已停用/);
assert.match(html,/8443/);
assert.doesNotMatch(html,/omit/);
assert.equal(before,JSON.stringify(rows));
const nft = new Function('view','L','E','_',read('feeds/luci/modules/luci-mod-status/htdocs/luci-static/resources/view/status/nftables.js'))(view,L,E,s=>s);
let calls = 0;
nft.renderTable = () => { calls++; return E('table') };
const input = {nftables:[{table:{family:'inet',name:'fw4'}},{rule:{}}]};
const result = nft.render([input,'','']);
const details = result.children.find(c=>c.tag==='details');
assert.equal(calls,0);
details.open=true;
details.toggle();details.toggle();
assert.equal(calls,1);
assert.equal(nft.render([{},'','']).tag,'em');
console.log('UI menu, ACL, mapping and lazy display checks passed');
