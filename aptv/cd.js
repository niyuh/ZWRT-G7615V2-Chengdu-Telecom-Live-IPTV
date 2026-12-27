'use strict';
'require view';
'require fs';
'require poll';

var css = `
#cdlive{--line:#dfe6e8;--ink:#21333e;--muted:#596c77;--paper:#fff;--wash:#f6f9fa;--accent:#237d70;color:var(--ink);font-size:14px;line-height:1.55}
#cdlive *{box-sizing:border-box}
#cdlive .cd-card{border:1px solid var(--line);border-radius:12px;background:var(--paper);padding:20px;min-width:0}
#cdlive .cd-row{display:flex;gap:10px;align-items:center;flex-wrap:wrap}
#cdlive .cd-title{font-weight:650;font-size:17px;letter-spacing:.01em;color:var(--ink)}
#cdlive .cd-end{margin-left:auto}
#cdlive .cd-stats,#cdlive .cd-grid{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:12px;margin:16px 0}
#cdlive .cd-grid{grid-template-columns:repeat(auto-fit,minmax(min(100%,365px),1fr));gap:16px}
#cdlive .cd-stat{background:var(--wash);border:1px solid var(--line);padding:11px 14px;border-radius:8px;min-width:0}
#cdlive .cd-small,#cdlive .cd-unit{font-size:13px;color:var(--muted);overflow-wrap:anywhere;font-weight:400}
#cdlive .cd-num{font-size:21px;line-height:1.6;font-weight:650;font-variant-numeric:tabular-nums}
#cdlive .cd-unit{margin-left:5px}
#cdlive .cd-badge{font-size:12px;border-radius:18px;padding:3px 10px;background:var(--wash);color:var(--muted)}
#cdlive .cd-badge.on{background:#e2f5ee;color:#116650}
#cdlive .cd-badge.on:before{content:"";display:inline-block;width:7px;height:7px;border-radius:50%;background:#1c9975;margin-right:6px}
#cdlive .cd-btn{font:inherit;font-size:13px;line-height:20px;border:1px solid var(--line);padding:7px 13px;border-radius:7px;background:var(--paper);color:var(--ink);margin:0;cursor:pointer;text-decoration:none;box-shadow:none;white-space:nowrap;min-height:36px}
#cdlive .cd-btn:hover{border-color:var(--accent);color:var(--accent)}
#cdlive .cd-primary{background:var(--accent);border-color:var(--accent);color:white}
#cdlive .cd-primary:hover{background:#196758;color:white}
#cdlive .cd-btn:disabled{opacity:.48;cursor:default}
#cdlive .cd-field{margin:0;width:100%;max-width:none;min-width:0;background:var(--wash);border:1px solid var(--line);border-radius:7px;color:var(--ink);font:inherit;padding:8px 11px;box-shadow:none}
#cdlive input.cd-field{flex:1 1 285px;height:38px}
#cdlive textarea.cd-field{display:block;resize:vertical;min-height:98px;font-family:ui-monospace,monospace;line-height:1.5}
#cdlive .cd-gap{margin-top:12px}
#cdlive .cd-sep{margin-top:16px;padding-top:15px;border-top:1px solid var(--line)}
#cdlive label{cursor:pointer;display:flex;align-items:center;gap:9px;color:inherit;font-size:14px}
#cdlive input[type=checkbox]{margin:0;accent-color:var(--accent);width:16px;height:16px}
#cdlive .cd-msg:not(:empty){margin-top:12px;padding:9px 12px;border-radius:7px;background:#e7f6ef;color:#116650;font-size:13px;overflow-wrap:anywhere}
#cdlive .cd-msg.bad:not(:empty){color:#8b4413;background:#fff1dd}
@media(max-width:760px){#cdlive .cd-stats{grid-template-columns:repeat(2,minmax(0,1fr));gap:8px}#cdlive .cd-card{padding:14px}#cdlive .cd-num{font-size:18px}#cdlive .cd-stat{padding:9px}#cdlive .cd-btn{padding:7px 10px}}
@media(prefers-color-scheme:dark){#cdlive{--line:#42535f;--paper:#202c36;--wash:#17232d;--ink:#f1f5f8;--muted:#b5c5cd}}
`;
return view.extend({
 handleSave:null,handleSaveApply:null,handleReset:null,
 render:function(){
  var url='',selected='auto',prefs='/etc/cdiptv/preferences';
  function el(tag,c,items){return E(tag,{'class':c},items||[]);}
  function div(c,items){return el('div',c,items);}
  function small(t){return div('cd-small cd-gap',[t]);}
  function title(t){return div('cd-title',[t]);}
  function message(){return E('div',{'class':'cd-msg',role:'status','aria-live':'polite'});}
  function tell(box,text,bad){box.className='cd-msg'+(bad?' bad':'');box.textContent=text;}
  function error(e){return String(e.message||e).trim().replace(/^Error:\s*/,'');}
  function call(op){return fs.exec('/usr/sbin/cdiptv',[op]).then(function(res){
   if(res.code)throw new Error(res.stdout||res.stderr||'操作失败');
   return (res.stdout||'').trim();
  });}
  var top=message(),maint=message(),edit=message(),busy=false,known=false,on=false,prev=false,hasOlder=false,initial=null,serial=0;
  var badge=el('span','cd-badge',['读取中']),date=small('读取频道版本…'),nums=[];
  var weekly=E('input',{type:'checkbox'}),names=E('textarea',{'class':'cd-field',rows:4,'aria-label':'频道排序与隐藏',placeholder:'+CCTV5\n+CCTV1\n-CCTV2'});
  var address=E('input',{'class':'cd-field',readonly:'readonly','aria-label':'APTV 订阅地址',value:url});
  var download=E('a',{'class':'cd-btn',download:'aptv.m3u'},['下载订阅']);
  var bridge=E('select',{'class':'cd-field','aria-label':'IPTV 网桥'},[E('option',{value:'auto'},['自动识别 IPTV 网桥'])]);
  function btn(text,fn,primary){return E('button',{type:'button','class':'cd-btn'+(primary?' cd-primary':''),click:fn},[text]);}
  function stat(label,unit){var n=el('span','cd-num',['—']);nums.push(n);return div('cd-stat',[div('cd-small',[label]),div('',[n,el('span','cd-unit',[unit])])]);}
  function update(){
   toggle.disabled=busy||!known;live.disabled=busy||!known||!on;
   check.disabled=sync.disabled=busy;older.disabled=busy||!hasOlder;back.disabled=busy||!prev;
   copy.disabled=!url;bridge.disabled=weekly.disabled=names.disabled=save.disabled=busy||initial===null;
  }
  function refresh(){
   if(busy)return;
   var seq=++serial;
   return call('status').then(function(v){
    if(seq!==serial)return;
    var a=v.split('\n'),s=JSON.parse(a.slice(6).join('\n'));
    if(!/^[01]$/.test(a[1])||!/^\d+$/.test(a[0]))throw new Error('状态格式异常');
    known=true;on=a[1]==='1';prev=a[3]==='1';hasOlder=a[4]==='1';
    var ready=on&&s.active_clients!=null;
    badge.textContent=!on?'转发已关闭':ready?(s.active_clients>0?'播放中':'转发已开启'):'等待服务就绪';
    badge.className='cd-badge'+(ready?' on':'');
    toggle.textContent=on?'关闭转发':'开启转发';
    nums[0].textContent=a[0];nums[1].textContent=ready?s.active_clients:'—';
    nums[2].textContent=ready&&s.total_kbps!=null?(s.total_kbps/1000).toFixed(2):'—';
    nums[3].textContent=ready&&Number(a[5])>0?(Number(a[5])/1024).toFixed(1):'—';
    date.textContent='本地频道版本　'+(a[2]||'—');update();
   }).catch(function(){if(seq!==serial)return;known=prev=hasOlder=false;badge.className='cd-badge';badge.textContent='状态读取失败';date.textContent='暂时无法读取版本';nums.forEach(function(x){x.textContent='—';});update();});
  }
  function run(box,job){
   if(busy)return;busy=true;serial++;update();tell(box,'正在处理…');
   return Promise.resolve().then(job).then(function(m){tell(box,m||'操作完成');})
    .catch(function(e){tell(box,error(e),true);}).finally(function(){busy=false;update();return refresh();});
  }
  function action(label,op,ask,primary){return btn(label,function(){
   if(ask&&!window.confirm(ask))return;
   return run(maint,function(){return call(op);});
  },primary);}
  var check=action('检查更新','check'),sync=action('立即更新','update',null,true),
   back=action('恢复上一版','restore','恢复上一版频道列表？'),older=action('恢复上上版','older','恢复上上版频道列表？');
  var toggle=btn('读取中',function(){
   if(!known||!window.confirm(on?'关闭转发将中断当前直播，确定关闭？':'开启家庭局域网直播转发？'))return;
   var op=on?'disable':'enable';return run(top,function(){return call(op);});
  });
  var live=btn('检测直播',function(){return run(top,function(){return call('live').then(function(){return '测试频道已收到数据，请在 APTV 确认画面。';});});});
  var copy=btn('复制地址',function(){
   address.focus();address.select();
   try{if(document.execCommand('copy')){tell(top,'订阅地址已复制');return;}}catch(e){}
   tell(top,'地址已选中，请手动复制。');
  },true);
  var save=btn('保存设置',function(){
   if(initial===null||busy)return;
   var rows=names.value.split(/\r?\n/).map(function(x){return x.trim();}).filter(Boolean);
   if(rows.length>500||rows.some(function(x){return !/^[+-].+/.test(x);}))return tell(edit,'每行请用 + 或 - 开头，最多 500 行。',true);
   var val='0 0 '+(weekly.checked?'1':'0')+(rows.length?'\n'+rows.join('\n'):'');
   if(val===initial&&bridge.value===selected)return tell(edit,'设置未变化。');
   if(!window.confirm('保存并重新生成订阅？更换网桥时直播会短暂重启。'))return;
   return run(edit,function(){return fs.read(prefs).then(function(v){
    if(v.trim()!==initial)throw new Error('设置已在其他位置修改，请刷新后重试。');
    return fs.write('/tmp/cdiptv-settings',bridge.value+'\n'+val+'\n');
   }).then(function(){return call('save');}).then(function(m){initial=val;selected=bridge.value;return m;});});
  },true);
  var root=div('',[E('style',{},[css]),E('h2',{},['成都电信 IPTV']),
   div('cd-card',[
    div('cd-row',[title('APTV 直播'),badge,div('cd-row cd-end',[live,toggle])]),
    div('cd-stats',[stat('频道地址','条'),stat('播放连接','个'),stat('实时流量','Mbps'),stat('转发内存','MiB')]),
    div('cd-row',[address,copy,download]),
    small('首次使用请先点击“立即更新”，再开启转发。在家庭局域网内用 APTV 添加订阅。'),top]),
   div('cd-grid',[
    div('cd-card',[title('频道维护'),date,
     div('cd-row cd-gap',[sync,check]),maint,
     div('cd-row cd-sep',[back,older]),
     small('来源　songshupine/iptv-cd-telecom'),small('更新或恢复后，请在 APTV 中刷新订阅。')]),
    div('cd-card',[title('订阅设置'),div('cd-gap',[bridge]),el('label','cd-gap',[weekly,'每周三 04:00 自动更新（光猫本地时间）']),
     small('转发开启时执行自动更新。每行一个频道，+ 置顶，- 隐藏。'),
     div('cd-gap',[names]),div('cd-row cd-gap',[save]),edit])])]);
  root.id='cdlive';update();
  Promise.all([fs.read(prefs),call('info')]).then(function(data){
   var v=data[0], info=data[1].split('\n'),ip=info.shift();
   if(!/^\d{1,3}(\.\d{1,3}){3}$/.test(ip))throw new Error('LAN 地址不可用');
   url='http://'+ip+'/iptv/aptv.m3u';address.value=url;download.href=url;
   selected=info.shift()||'auto';
   if(selected!=='auto'&&info.indexOf(selected)<0)bridge.appendChild(E('option',{value:selected},[selected+'（未就绪）']));
   info.forEach(function(b){bridge.appendChild(E('option',{value:b},[b]));});
   bridge.value=selected;
   var lines=v.trim().split('\n'),flags=lines.shift();
   if(!/^[01] [01] [01]$/.test(flags))throw new Error('设置格式不匹配');
   initial=v.trim();weekly.checked=flags[4]==='1';names.value=lines.join('\n');update();
  }).catch(function(e){tell(edit,error(e),true);});
  poll.add(refresh,10);refresh();return root;
 }
});
