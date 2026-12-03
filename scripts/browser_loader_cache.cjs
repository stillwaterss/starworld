// Verify cache-backed delivery, warm resume, eviction and quota fallback byte-for-byte.
const {chromium}=require('playwright');
const fs=require('node:fs'),zlib=require('node:zlib'),crypto=require('node:crypto');
const assert=require('node:assert/strict');
(async()=>{
 const files={},payloads={},parts={},manifest={version:'cache-regression',wasm_name:'index.wasm',pck_name:'index.fixture.pck',mirrors:[],files};
 const digest=b=>crypto.createHash('sha256').update(b).digest('hex');
 for(const [kind,name] of [['wasm',manifest.wasm_name],['pck',manifest.pck_name]]){
  const raw=crypto.randomBytes(1400000),zip=zlib.gzipSync(raw),list=[];
  payloads[name]=digest(raw);
  for(let i=0;i<zip.length;i+=262144){
   const name='parts/'+kind+'-'+i,body=zip.subarray(i,i+262144);
   parts[name]=body;list.push({name,size:body.length});
  }
  files[kind]={raw:raw.length,parts:list};
 }
 const browser=await chromium.launch({channel:'chrome',headless:true});
 const context=await browser.newContext(),base='http://127.0.0.1:8793/';
 let partRequests=0;
 await context.route('http://127.0.0.1:8793/**',async route=>{
  const name=new URL(route.request().url()).pathname.slice(1);
  if(name==='loader.js')return route.fulfill({contentType:'application/javascript',body:fs.readFileSync('site/assets/star-loader-v37.js','utf8')});
  if(name==='starworld_manifest.json')return route.fulfill({json:manifest});
  if(parts[name]){partRequests++;return route.fulfill({body:parts[name],contentType:'application/octet-stream'});}
  return route.fulfill({contentType:'text/html',body:'<!doctype html><script>window.starworldMobile=true</script><script src="/loader.js"></script>'});
 });
 async function load(page,evict=false){
  await page.goto(base);
  return page.evaluate(async({names,evict})=>{
   StarLoader.prefetch();await StarLoader.ready();const stats=StarLoader.stats();
   if(evict)for(const k of await caches.keys()){
    const cache=await caches.open(k);
    for(const request of await cache.keys())await cache.delete(request);
   }
   StarLoader.serve();const hashes={};
   for(const name of names){
    const response=await fetch(name),bytes=await response.arrayBuffer();
    hashes[name]=[...new Uint8Array(await crypto.subtle.digest('SHA-256',bytes))].map(n=>n.toString(16).padStart(2,'0')).join('');
   }
   return {stats,hashes};
  },{names:Object.keys(payloads),evict});
 }
 try{
  const page=await context.newPage(),cold=await load(page);
  assert.deepEqual(cold.hashes,payloads);assert.equal(cold.stats.retainedDownloadBytes,0);assert(cold.stats.cacheBackedStartup);
  const before=partRequests,warm=await load(page);
  assert.deepEqual(warm.hashes,payloads);assert.equal(partRequests,before,'Warm resume must use cached parts');
  const evicted=await load(page,true);assert.deepEqual(evicted.hashes,payloads);assert(partRequests>before,'Evicted parts must be recovered from the network');
  await context.addInitScript(()=>{CacheStorage.prototype.open=async()=>{throw new DOMException('quota','QuotaExceededError')};});
  const quotaPage=await context.newPage(),quota=await load(quotaPage);
  assert.deepEqual(quota.hashes,payloads);assert.equal(quota.stats.cacheBackedStartup,false);assert(quota.stats.retainedDownloadBytes>0);
  fs.mkdirSync('browser-evidence',{recursive:true});
  fs.writeFileSync('browser-evidence/loader-cache.json',JSON.stringify({cold:cold.stats,warm:warm.stats,evictionRecovered:true,quotaFallback:quota.stats},null,2));
  console.log('LOADER_CACHE_PASS cold / warm / eviction / quota');
 }finally{await browser.close();}
})().catch(e=>{console.error(e);process.exitCode=1;});
