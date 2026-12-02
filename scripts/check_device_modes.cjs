const fs=require('node:fs');
const vm=require('node:vm');
const assert=require('node:assert/strict');
const source=fs.readFileSync('site/assets/play-device.js','utf8');
const cases=[
 ['Windows mouse','Windows NT 10.0; Win64; x64','Win32',0,false,true,'',false],
 ['Windows touch laptop','Windows NT 10.0; Win64; x64','Win32',10,true,true,'',false],
 ['Windows tablet','Windows NT 10.0','Win32',10,true,false,'',false],
 ['small desktop window','X11; Linux x86_64','Linux x86_64',0,false,true,'',false],
 ['Mac mouse','Macintosh; Intel Mac OS X','MacIntel',0,false,true,'',false],
 ['Android phone','Linux; Android 14; Mobile','Linux armv8l',5,true,false,'',true],
 ['Android with mouse','Linux; Android 14','Linux armv8l',5,false,true,'',true],
 ['Android desktop site','X11; Linux x86_64','Linux armv8l',5,true,false,'',true],
 ['iPhone','iPhone; CPU iPhone OS','iPhone',5,true,false,'',true],
 ['iPad desktop UA','Macintosh; Intel Mac OS X','MacIntel',5,true,false,'',true],
 ['force keyboard on phone','Android Mobile','Linux armv8l',5,true,false,'?device=desktop&v=keep',false],
 ['force touch on desktop','Windows NT 10.0','Win32',0,false,true,'?device=mobile',true],
 ['invalid override ignored','Windows NT 10.0','Win32',10,true,true,'?device=bad',false],
];
for(const [name,ua,platform,touches,coarse,fine,search,expected] of cases){
 const link={}, classes={};let assigned;
 const context={URL,URLSearchParams,location:{search,href:'https://example.com/starworld/play/'+search,assign:u=>assigned=u},navigator:{userAgent:ua,platform,maxTouchPoints:touches},matchMedia:q=>({matches:q.includes('any-pointer')?fine:coarse}),document:{body:{classList:{toggle:(k,v)=>classes[k]=v}},getElementById:()=>link},window:{}};
 vm.runInNewContext(source,context);
 assert.equal(context.window.starworldMobile,expected,name);
 assert.equal(classes.mobile,expected,name+' shell and engine must agree');
 const url=new URL(link.href);assert.equal(url.searchParams.get('device'),expected?'desktop':'mobile');
 context.window.starworldSwitchDevice();assert.equal(assigned,link.href);
 if(search.includes('v=keep'))assert.equal(url.searchParams.get('v'),'keep');
}
console.log('DEVICE_MODES_PASS',cases.length,'desktop / phone / hybrid / manual modes');
