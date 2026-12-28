'use strict';
'require baseclass';
'require rpc';
'require tools.statuscache as cache';
'require zte-pon.api as pon';

var temperature = rpc.declare({ object: 'luci', method: 'getTempInfo' });

function power(s) {
    var o = s.optical || {}, d = s.driver || {};
    var calibrated = typeof o.calibrated === 'boolean' ? o.calibrated :
        o.calib_status === 'applied' || o.calib_status === 'already_calibrated';
    if (!d.present || !pon.flagOn(d.initialized) || d.init_stage === 'disabled' ||
        (s.master_switch?.enabled === false && !pon.flagOn(d.tx_enabled)) ||
        !calibrated || o.calib_busy || o.ddm_valid === false || o.a2_status !== 'raw')
        return '—';
    return [o.rx_power_dbm, o.tx_power_dbm].map(function(v) {
        return Number.isFinite(v) ? v.toFixed(2) + ' dBm' : '—';
    }).join(' / ');
}

return baseclass.extend({
    title: '硬件状态 · 成都电信版 1.0.0-rc3 · 770b9f0c',
    load: function() {
        return Promise.all([
            L.resolveDefault(cache.get('g7615.temp', temperature, 15000), {}),
            L.resolveDefault(cache.get('g7615.pon', function() {
                return pon.execMgrJson('status-json', {});
            }, 30000), {})
        ]);
    },
    render: function(data) {
        var temp = String(data?.[0]?.tempinfo || '').match(/(-?\d+(?:\.\d+)?)\s*°C/);
        return E('table', { 'class': 'table' }, [
            ['CPU 温度', temp ? temp[1] + ' °C' : '—'],
            ['光功率（接收 / 发送）', power(data?.[1] || {})]
        ].map(function(row) {
            return E('tr', { 'class': 'tr' }, [
                E('td', { 'class': 'td left', width: '33%' }, [row[0]]),
                E('td', { 'class': 'td left' }, [row[1]])
            ]);
        }));
    }
});
