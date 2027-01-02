import {test} from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import {readFileSync} from 'node:fs';
const flush = () => new Promise(resolve=>setImmediate(resolve));
function load() {
  const events = [];
  let script, listener, failures = 0;
  const game = Object.fromEntries(['loadingStart','loadingStop','gameplayStart','gameplayStop'].map(k=>[k,async()=>{
    events.push(k);
    if(k==='loadingStop' && failures>0){failures--;throw Error('transport');}
  }]));
  const window = {ZokoGames:{SDK:{init:async()=>events.push('init'),game}}};
  window.parent=window;
  const context={window, document:{head:{appendChild(s){script=s;}},createElement:()=>({}), addEventListener(k,f){if(k==='load')listener=f;},removeEventListener(){}},console:{warn(){}},setTimeout:f=>f()};
  vm.runInNewContext(readFileSync(new URL('../mobile/web/zoko-preview.js',import.meta.url),'utf8'),context);
  return {context,events,fail:n=>failures=n,init:()=>script.onload(),ready:()=>window.chessverseZokoEvent('loadingStop'),start:()=>window.chessverseZokoEvent('gameplayStart'),stop:()=>window.chessverseZokoEvent('gameplayStop')};
}
test('real ready, play, stop in order, no duplicate ready',async()=>{
  const a=load();a.init();await flush();a.ready();a.ready();a.start();a.stop();await flush();
  assert.deepEqual(a.events,['init','loadingStart','loadingStop','gameplayStart','gameplayStop']);
});
test('direct entry before SDK resolves',async()=>{
  const a=load();a.start();a.init();await flush();a.ready();a.stop();await flush();
  assert.deepEqual(a.events.filter(k=>k!=='loadingStart'),['init','loadingStop','gameplayStart','gameplayStop']);
});
for(const n of [1,2]) test('readiness failure does not lose start '+n,async()=>{
  const a=load();a.fail(n);a.init();await flush();a.ready();a.start();a.stop();await flush();
  assert.deepEqual(a.events.slice(-4),['loadingStop','loadingStop','gameplayStart','gameplayStop']);
});
test('retry transient CanvasKit failure once only',async()=>{
  for(const status of [503,404,200]){
    const a=load();let count=0;
    a.context.fetch=async()=>({status:++count===1?status:200,ok:status===200||count>1});
    const result=await a.context.window.chessverseFetchCanvasKit('canvaskit.wasm');
    assert.equal(count,status===503?2:1);
    assert.equal(result.ok,status!==404);
  }
});
