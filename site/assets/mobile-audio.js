/* Phone-only long-form audio. Media elements stream AAC without decoding whole
 * songs into Godot/WASM and again into Web Audio buffers. Short effects keep the
 * existing native sample backend. All output still uses the page audio gate. */
(()=>{
 'use strict';
 if(!window.starworldMobile)return;
 const base=new URL('./mobile-audio/',document.currentScript.src);
 const durations=[137.142857,68.571429,68.571429];
 const names=['day','dusk','night'];
 let ctx,enabled=false,state=null,clock=0,pausedAt=null,restarts=0,lastError='',needsGesture=false;
 const voices=[];
 const clamp=n=>Math.max(0,Math.min(1,Number(n)||0));
 const foreground=()=>document.visibilityState!=='hidden'&&document.hasFocus();
 const transport=()=>ctx?Math.max(0,(pausedAt===null?ctx.currentTime:pausedAt)-clock):0;
 function ensure(){
  if(ctx)return;
  ctx=new (window.AudioContext||window.webkitAudioContext)();
  clock=ctx.currentTime;
  for(const kind of ['music','music','amb','amb','fountain']){
   const audio=document.createElement('audio');
   audio.preload='none';audio.loop=true;audio.crossOrigin='anonymous';audio.hidden=true;
   audio.setAttribute('aria-hidden','true');document.body.appendChild(audio);
   const gain=ctx.createGain();gain.gain.value=0;
   const source=ctx.createMediaElementSource(audio);source.connect(gain);
   const pan=kind==='fountain'&&ctx.createStereoPanner?ctx.createStereoPanner():null;
   if(pan){gain.connect(pan);pan.connect(ctx.destination);}else gain.connect(ctx.destination);
   const voice={kind,audio,gain,pan,key:null,index:-1,wanted:0,pendingSeek:null,pendingPlay:false};
   audio.addEventListener('loadedmetadata',()=>{
    if(voice.pendingSeek!==null){
     const seek=voice.pendingSeek===-1?transport()%audio.duration:voice.pendingSeek;
     try{audio.currentTime=seek;}catch{}
     voice.pendingSeek=null;
    }
   });
   audio.addEventListener('playing',()=>{needsGesture=false;lastError='';report();});
   audio.addEventListener('error',()=>{if(voice.key){lastError='音乐连接中，点开启声音可重试';report();}});
   voices.push(voice);
  }
 }
 function play(v){
  if(!enabled||!foreground()||v.wanted<=.003||v.pendingPlay)return;
  if(!v.audio.paused)return;
  v.pendingPlay=true;
  v.audio.play().then(()=>{needsGesture=false;lastError='';}).catch(e=>{
   if(e.name==='NotAllowedError')needsGesture=true;
   else if(e.name!=='AbortError')lastError='音乐连接中，点开启声音可重试';
  }).finally(()=>{v.pendingPlay=false;report();});
 }
 function volume(v,n){
  v.wanted=clamp(n);
  const param=v.gain.gain;
  param.cancelScheduledValues(ctx.currentTime);
  param.setValueAtTime(param.value,ctx.currentTime);
  param.linearRampToValueAtTime(foreground()?v.wanted:0,ctx.currentTime+.12);
  if(v.wanted<=.003){v.audio.pause();return;}
  play(v);
 }
 function cue(v,key,index,zero=false){
  if(v.key===key)return;
  v.audio.pause();v.key=key;v.index=index;
  v.pendingSeek=zero?0:-1;
  v.audio.src=new URL(key+'.m4a',base).href;
  v.audio.load();
 }
 function group(kind,level){
  const pool=voices.filter(v=>v.kind===kind);
  const wanted=names.map((n,i)=>({index:i,gain:clamp(state.gains[i])*level}))
   .filter(x=>x.gain>.003).sort((a,b)=>b.gain-a.gain).slice(0,2);
  for(const item of wanted){
   const key=kind+'_'+names[item.index];
   const v=pool.find(v=>v.key===key)||pool.find(v=>!wanted.some(w=>v.key===kind+'_'+names[w.index]));
   if(v){cue(v,key,item.index);volume(v,item.gain);}
  }
  for(const v of pool)if(!wanted.some(w=>v.key===kind+'_'+names[w.index])){
   volume(v,0);
   if(v.key){v.audio.removeAttribute('src');v.audio.load();v.key=null;v.index=-1;}
  }
 }
 function refresh(){
  if(!ctx||!state)return;
  if(!enabled){report();return;}
  const s=state.settings,muted=!!s.muted;
  group('music',muted?0:clamp(s.music)*Math.pow(10,-4*clamp(state.duck)/20));
  group('amb',muted?0:clamp(s.ambience));
  const f=voices.find(v=>v.kind==='fountain');
  const level=muted?0:clamp(s.ambience)*clamp(state.fountain);
  if(level>.003)cue(f,'amb_fountain',-1);
  volume(f,level);
  if(f.pan)f.pan.pan.setTargetAtTime(Math.max(-1,Math.min(1,state.pan||0)),ctx.currentTime,.08);
  if(level<=.003&&f.key){f.audio.removeAttribute('src');f.audio.load();f.key=null;}
  report();
 }
 function report(){
  const music=names.map((_,i)=>voices.find(v=>v.kind==='music'&&v.index===i));
  window.starworldAudioStatus={
   backend:'mobile_streams',started:enabled,
   musicPlaying:music.map(v=>!!v&&!v.audio.paused&&v.audio.readyState>=2),
   musicPositions:music.map(v=>v?v.audio.currentTime:0),musicLengths:durations,
   registered:[false,false,false],gains:state?.gains||[0,0,1],
   streamedVoices:voices.filter(v=>v.key).length,longDecodedBuffers:0,
   needsGesture,error:lastError,restarts,
  };
 }
 function unlock(){
  ensure();ctx.resume().catch(()=>{});
  for(const v of voices)if(v.audio.error&&v.key)v.audio.load();
  refresh();
 }
 window.starworldMobileAudio={
  update(data){state=data;if(enabled){ensure();refresh();}else report();},
  enable(){if(!enabled){ensure();clock=ctx.currentTime;pausedAt=foreground()?null:ctx.currentTime;}enabled=true;unlock();},
  restartForOpening(){
   if(!state)return;
   ensure();clock=ctx.currentTime;pausedAt=foreground()?null:ctx.currentTime;restarts++;
   state={...state,gains:[0,0,1]};refresh();
   for(const v of voices.filter(v=>v.kind!=='fountain'&&v.key)){
    if(v.audio.readyState>=1){try{v.audio.currentTime=0;}catch{v.pendingSeek=0;}}
    else v.pendingSeek=0;
   }
   report();
  },
  stats:()=>({enabled,transportSeconds:transport(),voices:voices.filter(v=>v.key).map(v=>({
   key:v.key,playing:!v.audio.paused,time:v.audio.currentTime,ready:v.audio.readyState,
   buffered:v.audio.buffered.length?v.audio.buffered.end(v.audio.buffered.length-1)-v.audio.buffered.start(0):0,
  })),needsGesture,error:lastError,restarts}),
 };
 addEventListener('pointerdown',unlock,{capture:true});
 addEventListener('keydown',unlock,{capture:true});
 function visibility(){
  if(!ctx)return;
  if(!foreground()){
   if(pausedAt===null)pausedAt=ctx.currentTime;
   for(const v of voices){v.audio.pause();v.gain.gain.cancelScheduledValues(ctx.currentTime);v.gain.gain.setValueAtTime(0,ctx.currentTime);}
  }else{
   if(pausedAt!==null){clock+=ctx.currentTime-pausedAt;pausedAt=null;}
   if(enabled)unlock();
  }
 }
 addEventListener('blur',visibility);addEventListener('focus',visibility);
 document.addEventListener('visibilitychange',visibility);
 setInterval(report,500);
})();
