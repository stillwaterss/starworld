const fs=require('node:fs');
const {execFile}=require('node:child_process');
async function installAudioAudit(context){
 await context.addInitScript(()=>{
  window.starworldAudioAllocation={buffers:0,bytes:0,longBuffers:0,longBytes:0};
  const original=BaseAudioContext.prototype.createBuffer;
  BaseAudioContext.prototype.createBuffer=function(channels,length,rate){
   const result=Reflect.apply(original,this,arguments),a=window.starworldAudioAllocation;
   a.buffers++;a.bytes+=channels*length*4;
   if(length/rate>30){a.longBuffers++;a.longBytes+=channels*length*4;}
   return result;
  };
 });
}
async function readMemory(browser,context,page){
 const target=await context.newCDPSession(page);
 const heap=await target.send('Runtime.getHeapUsage');await target.detach();
 const root=await browser.newBrowserCDPSession();
 const processes=(await root.send('SystemInfo.getProcessInfo')).processInfo;
 await root.detach();
 const ids=processes.filter(p=>['renderer','gpu'].includes(p.type.toLowerCase())).map(p=>Number(p.id)).filter(Number.isSafeInteger);
 let rows=[];
 if(process.platform==='win32'&&ids.length){
  const command='$taskProcessIds='+ids.join(',')+'; Get-Process -Id $taskProcessIds -ErrorAction SilentlyContinue | Select-Object Id,WorkingSet64,PeakWorkingSet64,PrivateMemorySize64 | ConvertTo-Json -Compress';
  const output=await new Promise((resolve,reject)=>execFile('powershell.exe',['-NoProfile','-NonInteractive','-Command',command],{windowsHide:true,timeout:15000},(e,out)=>e?reject(e):resolve(out)));
  const parsed=JSON.parse(output.trim()||'[]');rows=Array.isArray(parsed)?parsed:[parsed];
 }else if(process.platform==='linux'){
  for(const id of ids){
   try{
    const s=fs.readFileSync('/proc/'+id+'/status','utf8');
    rows.push({Id:id,WorkingSet64:Number(s.match(/^VmRSS:\s+(\d+)/m)?.[1]||0)*1024,PeakWorkingSet64:Number(s.match(/^VmHWM:\s+(\d+)/m)?.[1]||0)*1024});
   }catch{}
  }
 }
 const renderIds=processes.filter(p=>p.type==='renderer').map(p=>Number(p.id));
 const renderer=rows.filter(p=>renderIds.includes(p.Id));
 return {scope:'desktop Chrome process with phone touch emulation',heap,
  rendererPeakBytes:Math.max(0,...renderer.map(p=>p.PeakWorkingSet64)),
  rendererResidentBytes:renderer.reduce((n,p)=>n+p.WorkingSet64,0),
  audio:await page.evaluate(()=>window.starworldAudioAllocation),
 };
}
module.exports={installAudioAudit,readMemory};
