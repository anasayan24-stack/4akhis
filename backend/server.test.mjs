import { test } from 'node:test';
import assert from 'node:assert/strict';
import {createServer,parseWav,makeProvider} from './server.mjs';
function wav(silent=false,seconds=1){
  const rate=16000,n=Math.round(rate*seconds),b=Buffer.alloc(44+2*n);
  b.write('RIFF');b.writeUInt32LE(b.length-8,4);b.write('WAVEfmt ',8);
  b.writeUInt32LE(16,16);b.writeUInt16LE(1,20);b.writeUInt16LE(1,22);b.writeUInt32LE(rate,24);b.writeUInt32LE(rate*2,28);b.writeUInt16LE(2,32);b.writeUInt16LE(16,34);b.write('data',36);b.writeUInt32LE(2*n,40);
  if(!silent)for(let i=0;i<n;i++)b.writeInt16LE(Math.round(1000*Math.sin(i/15)),44+i*2);
  return b;
}
test('PCM parser validates duration, format and silence',()=>{
  assert.equal(parseWav(wav()).seconds,1);assert.equal(parseWav(wav(true)).silent,true);
  assert.throws(()=>parseWav(Buffer.alloc(100)));assert.equal(parseWav(wav(false,12)).seconds,12);assert.throws(()=>parseWav(wav(false,13)));
});
test('HTTP auth, supported languages, silence, limits, translation and privacy',async()=>{
  const token='test-only-credential-0123456789';
  let calls=0;
  const server=createServer({token,dailySeconds:1,provider:async(audio,lang)=>{calls++;assert.equal(lang,'tr');return {original:'Sabır',german:'Geduld'}}});
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  const root='http://127.0.0.1:'+server.address().port;
  const post=(body,code='tr',auth=token)=>fetch(root+'/v1/translate?language='+code,{method:'POST',body,headers:{'content-type':'audio/wav',authorization:'Bearer '+auth}});
  try{
    assert.equal((await fetch(root+'/health')).status,200);
    assert.equal((await post(wav(),'tr','bad')).status,401);
    assert.equal((await post(wav(),'xx')).status,400);
    assert.equal((await post(Buffer.alloc(100))).status,400);
    assert.deepEqual(await (await post(wav(true))).json(),{original:'',german:''});assert.equal(calls,0);
    const response=await post(wav());assert.equal(response.status,200);assert.equal(response.headers.get('cache-control'),'no-store');
    assert.deepEqual(await response.json(),{original:'Sabır',german:'Geduld'});
    assert.equal((await post(wav())).status,429);assert.equal(calls,1);
  }finally{server.close();server.closeAllConnections();}
});
test('provider adapter sends source audio then translates transcript; never stores response',async()=>{
  const calls=[];
  const provider=makeProvider({apiKey:'private',fetcher:async(url,options)=>{
    calls.push({url,options});
    return new Response(JSON.stringify(calls.length===1?{text:'Sabır'}:{status:'completed',output:[{type:'message',content:[{type:'output_text',text:'Geduld'}]}]}),{status:200});
  }});
  assert.deepEqual(await provider(wav(),'tr'),{original:'Sabır',german:'Geduld'});
  assert.equal(calls[0].options.body.get('model'),'whisper-1');
  assert.match(calls[0].options.body.get('prompt'),/Turkish/);
  const payload=JSON.parse(calls[1].options.body);
  assert.equal(payload.store,false);assert.equal(payload.input,'Sabır');
  assert.equal(calls[0].options.headers.authorization,'Bearer private');
});
test('all ten configured language selectors are routed without silently substituting languages',async()=>{
  const token='test-only-credential-0123456789';
  const seen=[];
  const server=createServer({token,provider:async(audio,lang)=>{seen.push(lang);return {original:'Original',german:'Deutsch'}}});
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  const root='http://127.0.0.1:'+server.address().port;
  const codes=['ar','tr','bs','sq','ur','fa','prs','ps','kmr','so'];
  try {
    for(const code of codes){
      const res=await fetch(root+'/v1/translate?language='+code,{method:'POST',body:wav(),headers:{'content-type':'audio/wav',authorization:'Bearer '+token}});
      assert.equal(res.status,200);await res.json();
    }
    assert.deepEqual(seen,codes);
  } finally {server.close();server.closeAllConnections();}
});
test('upstream error returns generic response rather than leaking exception or transcript',async()=>{
  const token='test-only-credential-0123456789';
  const server=createServer({token,provider:async()=>{throw new Error('private upstream details')}});
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  try{
    const res=await fetch('http://127.0.0.1:'+server.address().port+'/v1/translate?language=ar',{method:'POST',body:wav(),headers:{'content-type':'audio/wav',authorization:'Bearer '+token}});
    assert.equal(res.status,502);assert.deepEqual(await res.json(),{error:'translation_unavailable'});
  }finally{server.close();server.closeAllConnections();}
});
test('summary evidence and context stay bound to client input',async()=>{
 let payload,index=0;
 const provider=makeProvider({apiKey:'mock',fetcher:async(url,options)=>{
   if(url.endsWith('transcriptions'))return Response.json({text:'Şimdi'});
   payload=JSON.parse(options.body);
   return Response.json({status:'completed',output:[{type:'message',content:[{type:'output_text',text:payload.text?JSON.stringify({points:[{index,text:'Geduld hilft.'}]}):'Jetzt'}]}]});
 }});
 await provider(wav(),'tr','Önce');
 assert.deepEqual(JSON.parse(payload.input),{previous:'Önce',current:'Şimdi'});
 const token='only-for-testing-123456789';
 const s=createServer({token,provider});
 await new Promise(resolve=>s.listen(0,'127.0.0.1',resolve));
 const post=passages=>fetch('http://127.0.0.1:'+s.address().port+'/v1/summary',{method:'POST',headers:{authorization:'Bearer '+token,'content-type':'application/json'},body:JSON.stringify({passages})});
 try{
 assert.equal((await post([])).status,400);
 assert.deepEqual(await (await post(['Geduld hilft uns.'])).json(),{points:[{index:0,text:'Geduld hilft.'}]});
 assert.equal(payload.store,false);
 index=8;assert.equal((await post(['Geduld hilft uns.'])).status,502);
 }finally{s.close();s.closeAllConnections()}
});
test('Text route validates input, forwards context and consumes quota without audio',async()=>{
 const token='x'.repeat(32);
 const provider=async()=>{throw Error('audio not expected')};
 provider.text=async(original,lang,ctx)=>({original,german:lang+ctx});
 const s=createServer({token,provider,dailySeconds:12});
 await new Promise(resolve=>s.listen(0,'127.0.0.1',resolve));
 const post=data=>fetch('http://127.0.0.1:'+s.address().port+'/v1/text',{method:'POST',headers:{authorization:'Bearer '+token,'content-type':'application/json'},body:JSON.stringify(data)});
 try{
  assert.equal((await post({language:'ar',text:''})).status,400);
  const arg={language:'ar',text:'سلام',context:'test'};
  assert.deepEqual(await (await post(arg)).json(),{original:'سلام',german:'artest'});
  assert.equal((await post(arg)).status,429);
 }finally{s.closeAllConnections();s.close()}
});
