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

function effect(name, seconds, seed, synth, fades = true) {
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
    const amplitude = synth(t, noise()) * (fades ? Math.min(1,(seconds-t)/.023) : 1);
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

// The Hollow: splintering glass over a hollow thud.
const chime = (t, start, frequency, decay) => t < start ? 0 : Math.sin(tau*frequency*(t-start))*damp(t-start,.0008,decay);
effect('hollow_fall',.55,3317,(t,n)=>
  .30*n.high*damp(t,.001,.050)+.26*n.mid*damp(t,.003,.085)+.30*tone(t,238,-420)*damp(t,.002,.085)+
  .10*chime(t,.004,1873,.075)+.08*chime(t,.030,2517,.060)+.06*chime(t,.062,3121,.050)+
  .055*tone(t,466,900)*swell(t,.10,.050,.120));
effect('crystal_break',1.25,6121,(t,n)=>
  .34*n.high*damp(t,.001,.075)+.30*n.mid*damp(t,.002,.150)+.42*tone(t,82,-36)*damp(t,.003,.220)+
  .12*chime(t,.002,1409,.210)+.10*chime(t,.045,1997,.170)+.085*chime(t,.095,2637,.150)+.07*chime(t,.170,3301,.120)+
  .05*chime(t,.260,4217,.090)+.16*n.high*swell(t,.10,.030,.140)+
  .060*(tone(t,587.3)+tone(t,880.6))*swell(t,.22,.090,.300));
effect('hollow_hurt',.50,2741,(t,n)=>{
  const growl = tone(t,71,-34)+.6*tone(t,107,-61)+.4*tone(t,151,-90);
  return Math.tanh(2.2*growl)*.26*damp(t,.003,.120)+.26*n.mid*damp(t,.002,.055)+.05*(tone(t,311,-260)+tone(t,329,-270))*damp(t,.010,.120);
});
effect('hollow_call',2.0,8089,(t,n)=>{
  const life = Math.sin(Math.PI*Math.min(1,t/2.0)) ** .7;
  const bend = 58+9*Math.sin(tau*.55*t);
  const voice = tone(t,bend)+.7*tone(t,bend*1.503)+.5*tone(t,bend*2.01)+.34*Math.sin(tau*(bend*3.02*t+.8*Math.sin(tau*5.1*t)));
  return life*(Math.tanh(1.7*voice)*.26+.20*n.mid*(.5+.5*tone(t,6.7))+.10*n.low);
});
effect('well_dry',2.4,1229,(t,n)=>
  .095*tone(t,392,-46)*swell(t,0,.030,.60)+.090*tone(t,311.1,-38)*swell(t,.34,.030,.62)+
  .095*tone(t,233.1,-30)*swell(t,.70,.030,.72)+.16*tone(t,58.3,-6)*swell(t,.05,.300,.80)+
  .10*n.mid*swell(t,.10,.500,.50));
effect('isle_saved',4.2,4451,(t,n)=>{
  const notes = [[0,261.6],[.15,329.6],[.30,392],[.45,523.3],[.62,659.3],[.80,784],[1.02,1046.5]];
  let sum = 0;
  for (const [start,f] of notes) sum += (.056*tone(t-start,f)+.018*tone(t-start,f*2.003))*swell(t,start,.014,.95);
  return sum+.12*tone(t,65.4)*swell(t,0,.200,1.10)+.050*(tone(t,523.3)+tone(t,525.9))*swell(t,1.02,.300,1.00)+
    .075*n.high*swell(t,.95,.300,.45);
});

// Runs in a loop: every part fits a whole number of times into two seconds.
effect('hollow_drink',2.0,1,t=>{
  const gulp = .55+.45*Math.sin(tau*3*t)*Math.sin(tau*1*t+.6);
  const purr = Math.sin(tau*52*t)+.55*Math.sin(tau*78.5*t+1.1*Math.sin(tau*2*t))+.32*Math.sin(tau*131*t+1.6*Math.sin(tau*3*t));
  const wet = Math.sin(tau*(417*t)+3.2*Math.sin(tau*4*t)+1.4*Math.sin(tau*7*t));
  return .20*purr*gulp+.030*wet*(.5+.5*Math.sin(tau*2*t+1.2));
},false);
