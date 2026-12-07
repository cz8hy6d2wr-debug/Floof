const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch();const p=await b.newPage();
const fontCss='<link href="https://fonts.googleapis.com/css2?family=Fraunces:opsz,wght@9..144,600&display=swap" rel="stylesheet">';
for(const f of fs.readdirSync('out').filter(f=>f.endsWith('.svg'))){const svg=fs.readFileSync('out/'+f,'utf8');const k=f.replace('.svg','');
 for(const sc of [2,3]){await p.setViewportSize({width:64,height:64});
  await p.setContent(fontCss+'<style>html,body{margin:0;background:transparent}svg{display:block}</style>'+svg,{waitUntil:'networkidle'});
  const pg=await b.newPage({deviceScaleFactor:sc,viewport:{width:64,height:64}});await pg.setContent(fontCss+'<style>html,body{margin:0;background:transparent}svg{display:block}</style>'+svg,{waitUntil:'networkidle'});
  await pg.waitForTimeout(150);await pg.screenshot({path:`out/${k}@${sc}x.png`,omitBackground:true});await pg.close();}}
await b.close()})()
