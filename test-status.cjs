const fs = require('node:fs'), assert = require('node:assert/strict');
const status = new Function('baseclass','rpc','pon','E',fs.readFileSync('15_g7615.js','utf8'))(
    {extend:x=>x},{declare:()=>()=>{}},{flagOn:Boolean},(tag,attrs,children)=>children);
const s = {driver:{present:true, initialized:true}, optical:{calibrated:true,
    a2_status:'raw',rx_power_dbm:-20.4,tx_power_dbm:2}};
const read = () => status.render([{tempinfo:'CPU: 57.5°C'},s]).map(row=>row[1][0]);
assert.deepEqual(read(),['57.5 °C','-20.40 dBm / 2.00 dBm']);
for (const invalid of [{ddm_valid:false},{calib_busy:true},{calibrated:false}]) {
    const copy = {...s,optical:{...s.optical,...invalid}};
    assert.equal(status.render([{},copy])[1][1][0],'—');
}
assert.equal(status.render(null)[0][1][0],'—');
