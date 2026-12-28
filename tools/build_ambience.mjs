import { mkdirSync, writeFileSync } from 'node:fs';

const rate = 24000;
const assetDir = new URL('../assets/audio/',import.meta.url);
mkdirSync(assetDir,{recursive:true});

function writeLoop(name, duration, seed, synth) {
  const size = rate * duration;
  const overlap = Math.round(rate * .52);
  const samples = new Float32Array(size + overlap);
  let state = seed;
  let bass = 0, body = 0, spray = 0;
  for (let i=0;i<samples.length;i++) {
    state = (Math.imul(state,1664525) + 1013904223) >>> 0;
    const raw = state / 2147483648 - 1;
    bass += .004 * (raw-bass);
    body += .039 * (raw-body);
    spray += .27 * (raw-spray);
    samples[i] = synth(i/rate,bass,body,spray);
  }
  const wav = Buffer.alloc(44+size*2);
  wav.write('RIFF',0);wav.writeUInt32LE(wav.length-8,4);wav.write('WAVEfmt ',8);
  wav.writeUInt32LE(16,16);wav.writeUInt16LE(1,20);wav.writeUInt16LE(1,22);
  wav.writeUInt32LE(rate,24);wav.writeUInt32LE(rate*2,28);
  wav.writeUInt16LE(2,32);wav.writeUInt16LE(16,34);wav.write('data',36);
  wav.writeUInt32LE(size*2,40);
  for (let i=0;i<size;i++) {
    const mix = i < overlap ? (.5-.5*Math.cos(Math.PI*i/overlap)) : 1;
    const value = samples[i]*mix + (i<overlap?samples[size+i]*(1-mix):0);
    wav.writeInt16LE(Math.round(32767*Math.min(.97,Math.max(-.97,value))),44+i*2);
  }
  writeFileSync(new URL(name+'.wav',assetDir),wav);
}

const wave = (time, hz) => Math.sin(time*hz*2*Math.PI);
writeLoop('meadow_breeze',14,28190,(t,bass,body,spray)=>{
  const gust = .81 + .16*wave(t,.17) + .11*wave(t,.43);
  const base = (bass*1.72 + body*.63 + spray*.10)*gust;
  let call = 0;
  for (const [start,baseHz] of [[2.3,1780],[2.66,2010],[6.44,1520],[10.51,2110],[10.83,1860]]) {
    const age=t-start;
    if(age>0 && age<.19) {
      const bell=Math.sin(Math.PI*age/.19)**2;
      call += bell*(wave(age,baseHz+400*age)*.016 + wave(age,baseHz*1.7)*.003);
    }
  }
  return base + call;
});
writeLoop('brook_current',12,54394,(t,bass,body,spray)=>{
  const eddies = .84 + .12*wave(t,1.31) + .09*wave(t,2.77);
  const lapping = (.66 + .11*wave(t,5.51) + .080*wave(t,8.17)) * (spray-body);
  return (.53*bass + .53*body + .50*lapping) * eddies + .015*body*wave(t,36.1);
});
