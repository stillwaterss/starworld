// Exercise streamed phone music, settings and tab focus without loading a 3D scene.
const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const fs=require('node:fs');
(async()=>{
 const base=process.env.STARWORLD_TEST_URL||'http://127.0.0.1:8765/';
 const browser=await chromium.launch({channel:'chrome',headless:true});
 const context=await browser.newContext({hasTouch:true,isMobile:true});
 context.on('page',async p=>{
  const cdp=await context.newCDPSession(p);
  await cdp.send('Emulation.setFocusEmulationEnabled',{enabled:false});
 });
 const page=await context.newPage(),errors=[];
 page.on('pageerror',e=>errors.push(e.message));
 await context.route('**/__phone-audio-check',r=>r.fulfill({contentType:'text/html',body:`<!doctype html>
 <button id="begin">Start</button><canvas id="canvas" tabindex="0"></canvas>
 <button id="sound"></button><div id="audio-note"></div>
 <script>window.starworldMobile=true;</script>
 <script src="assets/web-audio-v172.js"></script><script src="assets/mobile-audio.js"></script>
 <script>
 window.mix={gains:[0,0,1],settings:{music:.8,ambience:.7,muted:false},duck:0,fountain:0,pan:0};
 starworldEnableSound=()=>starworldMobileAudio.enable();
 begin.onclick=()=>{starworldRequestSound();starworldMobileAudio.update(mix);starworldStartAudio();};
 </script>`}));
 const wait=f=>page.waitForFunction(f,null,{timeout:20000});
 try{
  await page.goto(new URL('__phone-audio-check',base).href);
  assert.equal(await page.locator('audio').count(),0,'No media allocation before the gesture');
  await page.locator('#begin').tap();
  await wait(()=>starworldAudioStatus.musicPlaying[2]&&starworldDiagnostics().peakRms>.00002);
  await wait(()=>starworldAudioStatus.musicPositions[2]>.4);
  await page.evaluate(()=>starworldMobileAudio.restartForOpening());
  assert(await page.evaluate(()=>starworldAudioStatus.musicPositions[2]<.3));
  await page.evaluate(()=>{mix.gains=[.7,0,.7];starworldMobileAudio.update(mix);});
  await wait(()=>starworldAudioStatus.musicPlaying[0]&&starworldAudioStatus.musicPlaying[2]);
  await page.evaluate(()=>{mix.settings.muted=true;starworldMobileAudio.update(mix);});
  await wait(()=>[...document.querySelectorAll('audio')].every(a=>a.paused&&!a.getAttribute('src')));
  await page.evaluate(()=>{mix.settings.muted=false;mix.gains=[0,0,1];starworldMobileAudio.update(mix);});
  await wait(()=>starworldAudioStatus.musicPlaying[2]);
  const away=await context.newPage();await away.goto('about:blank');await away.bringToFront();
  await wait(()=>starworldDiagnostics().outputGains.every(g=>g===0)&&[...document.querySelectorAll('audio')].every(a=>a.paused));
  await new Promise(resolve=>setTimeout(resolve,1500));
  await page.bringToFront();await wait(()=>starworldAudioStatus.musicPlaying[2]&&starworldDiagnostics().outputGains[0]>.99);
  assert(await page.evaluate(()=>{
   const s=starworldMobileAudio.stats(),night=s.voices.find(v=>v.key==='music_night');
   return Math.abs(s.transportSeconds-night.time)<.6;
  }),'Returning from the trailer must keep weather tracks on the resumed music clock');
  await away.close();
  assert.equal(await page.locator('audio').count(),5);
  assert.deepEqual(errors,[]);
  fs.mkdirSync('browser-evidence',{recursive:true});
  fs.writeFileSync('browser-evidence/mobile-stream-audio.json',JSON.stringify({restartAtZero:true,mutePreserved:true,crossfade:true,tabPauseResume:true,stats:await page.evaluate(()=>starworldMobileAudio.stats()),errors},null,2));
  console.log('MOBILE_STREAM_AUDIO_PASS');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
