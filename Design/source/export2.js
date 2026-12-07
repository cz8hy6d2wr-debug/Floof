const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch();
for(const f of fs.readdirSync('out2').filter(f=>f.endsWith('.svg'))){const svg=fs.readFileSync('out2/'+f,'utf8');const k=f.replace('.svg','');
 for(const sc of [2,3]){const pg=await b.newPage({deviceScaleFactor:sc,viewport:{width:64,height:64}});
  await pg.setContent('<style>html,body{margin:0;background:transparent}svg{display:block}</style>'+svg);await pg.waitForTimeout(80);
  await pg.screenshot({path:`out2/${k}@${sc}x.png`,omitBackground:true});await pg.close();}}
await b.close()})()
