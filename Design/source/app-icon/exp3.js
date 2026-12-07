const {chromium}=require('playwright');const fs=require('fs');
(async()=>{const b=await chromium.launch();
async function shot(file,w,sc,out,bg){const p=await b.newPage({viewport:{width:w,height:w},deviceScaleFactor:sc});
await p.setContent('<style>html,body{margin:0;background:transparent}svg{display:block;width:'+w+'px;height:'+w+'px}</style>'+fs.readFileSync(file,'utf8'));await p.waitForTimeout(80);
await p.screenshot({path:out,omitBackground:!bg});await p.close();}
await shot('A_light.svg',1024,1,'A-AppIcon.png',true);await shot('A_dark.svg',1024,1,'A-AppIcon-Dark.png',true);await shot('A_tint.svg',1024,1,'A-AppIcon-Tinted.png',true);
for(const sc of [1,2,3]) await shot('A_mark.svg',64,sc,`A-Mark@${sc}x.png`,false);
await b.close()})()
