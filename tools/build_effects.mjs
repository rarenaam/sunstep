import { mkdirSync, writeFileSync } from 'node:fs';

const rate = 32000;
const output = new URL('../assets/audio/',import.meta.url);
mkdirSync(output,{recursive:true});
const tau = Math.PI * 2;
const damp = (t, attack, decay) => (1 - Math.exp(-t / attack)) * Math.exp(-t / decay);
const tone = (t, frequency, sweep = 0) => Math.sin(tau * (frequency * t + sweep * t * t * .5));

function noiseWithSeed(seed) {
  let state = seed;
  let bass = 0, mid = 0;
  return () => {
    state = (Math.imul(state,1664525) + 1013904223) >>> 0;
    const raw = state / 2147483648 - 1;
    bass += .017 * (raw-bass);
    mid += .23 * (raw-mid);
    return { low:bass*4, mid:(mid-bass)*2.1, high:(raw-mid)*.75 };
  };
}

function effect(name, seconds, seed, synth) {
  const samples = Math.ceil(rate * seconds);
  const wav = Buffer.alloc(44 + samples * 2);
  wav.write('RIFF',0); wav.writeUInt32LE(wav.length-8,4); wav.write('WAVEfmt ',8);
  wav.writeUInt32LE(16,16); wav.writeUInt16LE(1,20); wav.writeUInt16LE(1,22);
  wav.writeUInt32LE(rate,24); wav.writeUInt32LE(rate*2,28);
  wav.writeUInt16LE(2,32); wav.writeUInt16LE(16,34); wav.write('data',36);
  wav.writeUInt32LE(samples*2,40);
  const noise = noiseWithSeed(seed);
  for (let index = 0; index < samples; index++) {
    const t = index / rate;
    const amplitude = synth(t, noise()) * Math.min(1,(seconds-t)/.023);
    wav.writeInt16LE(Math.round(Math.min(.97,Math.max(-.97,amplitude))*32767),44+2*index);
  }
  writeFileSync(new URL(name+'.wav',output),wav);
}

effect('step_grass',.26,8231,(t,n)=>
  (.36*n.mid+.21*n.high+.12*n.low)*damp(t,.006,.056) + .17*tone(t,94,-185)*damp(t,.003,.026));
effect('step_trail',.23,4911,(t,n)=>
  (.44*n.mid+.17*n.high+.12*n.low)*damp(t,.002,.046) + .22*tone(t,106,-215)*damp(t,.002,.027));
effect('step_stone',.20,7017,(t,n)=>
  (.23*n.high+.37*n.mid)*damp(t,.0013,.032)+(.22*tone(t,132,-245)+.077*tone(t,474,-640))*damp(t,.002,.026));
effect('jump',.24,4506,(t,n)=>
  (.36*n.mid+.14*n.high)*damp(t,.012,.057)+.11*tone(t,152,267)*damp(t,.005,.046));
effect('land',.30,8274,(t,n)=>
  (.38*n.mid+.25*n.low+.11*n.high)*damp(t,.0025,.060)+.31*tone(t,88,-192)*damp(t,.002,.036));
effect('slide',.78,1482,(t,n)=>
  (.27*n.mid+.18*n.high+.23*n.low)*damp(t,.025,.315)*(.80+.18*tone(t,23,-14))+
  .13*tone(t,100,-77)*damp(t,.006,.082));
effect('ui',.14,912,(t,n)=>
  .105*tone(t,670,550)*damp(t,.001,.038)+.07*tone(t,1010,-760)*damp(t,.005,.032)+.045*n.high*damp(t,.001,.012));
effect('dash',.37,2205,(t,n)=>
  (.39*n.mid+.28*n.high+.12*n.low)*damp(t,.021,.083)+.075*tone(t,172,-301)*damp(t,.008,.077));
effect('air_pop',.26,4598,(t,n)=>
  .17*n.mid*damp(t,.002,.048)+.095*tone(t,280,1090)*damp(t,.008,.061));
effect('sun_pickup',.26,1886,(t,n)=>
  .087*tone(t,1247,92)*damp(t,.001,.087)+.055*tone(t,2063,-370)*damp(t,.002,.045)+.07*n.high*damp(t,.002,.025));
effect('reward',.41,7700,(t,n)=>
  .064*tone(t,795,230)*damp(t,.006,.136)+.05*tone(t,1217,140)*damp(t,.042,.093)+.046*n.mid*damp(t,.001,.035));

const swell = (t, start, attack, decay) => t < start ? 0 : damp(t-start,attack,decay);
effect('mark_wake',2.1,5120,(t,n)=>
  .085*tone(t,440)*swell(t,0,.030,.62)+.075*tone(t,659.3)*swell(t,.13,.022,.58)+
  .070*tone(t,880.6)*swell(t,.26,.018,.62)+.050*(tone(t,1108.7)+tone(t,1112.4))*swell(t,.40,.016,.66)+
  .030*tone(t,1760.8)*swell(t,.54,.012,.52)+.110*tone(t,110)*swell(t,0,.160,.52)+
  .060*n.high*swell(t,.05,.220,.30));
effect('anchor_echo',2.7,9407,(t,n)=>{
  const life = Math.sin(Math.PI*Math.min(1,t/1.9))*(t < 1.9 ? 1 : 0);
  return (.120*tone(t,73.4)+.085*tone(t,110.9)+.060*tone(t,146.1)*(.7+.3*tone(t,5.3))+
    .034*(tone(t,587.3)+tone(t,592.8))*(.5+.5*tone(t,3.1))+.16*n.low+.05*n.mid)*life+
    .150*tone(t-1.86,196,-150)*swell(t,1.86,.004,.22)+.10*n.mid*swell(t,1.86,.002,.11);
});
