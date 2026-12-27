const assert=require('assert'),f=require('fs'),js=f.readFileSync('aptv/cd.js','utf8');
const els=[],E=(tag,p={},items=[])=>{const e={tag,...p,items,appendChild(x){items.push(x)}};els.push(e);return e};
let prefs='0 0 1\n+CCTV1\n',out,ops=[],refresh;
const fs={exec:async(_, [op])=>{ops.push(op);return {code:op==='check'?1:0,stdout:op==='info'?'192.0.2.1\nauto\nbr-pon-43':op==='status'?'165\n1\n预置 2026-12-25\n0\n0\n1126\n{"active_clients":0,"total_kbps":0}':'下载超时'}},read:async()=>prefs,write:async(_,v)=>out=v};
let v=new Function('view','poll','fs','E','window',js)({extend:x=>x},{add:f=>refresh=f},fs,E,{confirm:()=>true});
v.render();
setImmediate(async()=>{
const find=t=>els.find(e=>e.items[0]===t);
assert.equal(els.filter(e=>e.type==='checkbox').length,1);
assert(!/回看|时移|FCC|快速换台/.test(js));
assert(els.find(e=>e.type==='checkbox').checked);
els.find(e=>e.type==='checkbox').checked=false;
await find('保存设置').click();assert.equal(out,'auto\n0 0 0\n+CCTV1\n');assert(ops.includes('save'));assert(els.some(e=>e.href==='http://192.0.2.1/iptv/aptv.m3u'));
await find('检查更新').click();assert(els.some(e=>e.className==='cd-msg bad'&&e.textContent==='下载超时'));
await find('检测直播').click();assert(els.some(e=>/已收到数据/.test(e.textContent)));
assert(find('恢复上一版').disabled);
console.log('UI logic passed')});
