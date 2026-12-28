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

// A rift: air drawn in, a deep pull across, and light settling on the far side.
effect('rift_open',.95,6607,(t,n)=>{
  const pull = Math.pow(Math.min(1,t/.42),2)*(t < .42 ? 1 : Math.exp(-(t-.42)/.16));
  return (.22*n.mid+.12*n.high)*pull+.13*tone(t,62,96)*pull+
    .055*(tone(t,392,210)+tone(t,395.5,214))*pull*(.7+.3*tone(t,11,9))+
    .05*chime(t,.10,1568,.16)+.045*chime(t,.23,2093,.15)+.04*chime(t,.34,2637,.18);
});
effect('rift_cross',1.25,2963,(t,n)=>
  .27*tone(t,58,-22)*damp(t,.012,.30)+(.30*n.low+.16*n.mid)*damp(t,.030,.26)+
  .060*(tone(t,293.7,-60)+tone(t,441.2,-88))*damp(t,.020,.34)*(.75+.25*tone(t,7.3))+
  .035*(tone(t,1174.7,-190)+tone(t,1180.5,-190))*damp(t,.05,.26));
effect('rift_arrive',1.5,7219,(t,n)=>
  .15*n.high*damp(t,.004,.085)+.15*tone(t,96,-60)*damp(t,.004,.12)+
  .060*chime(t,.02,880,.42)+.050*chime(t,.09,1318.5,.40)+.040*chime(t,.17,1760,.38)+.028*chime(t,.27,2637,.34)+
  .030*n.mid*swell(t,.05,.20,.30));
effect('voice_greet',1.1,5531,(t,n)=>{
  // A warm chord, plucked from low to high.
  const pluck = (at,f,a) => a*(chime(t,at,f,.30)+.35*chime(t,at,f*2.003,.14));
  return pluck(0,220,.105)+pluck(.07,329.6,.080)+pluck(.15,440,.062)+.05*n.low*damp(t,.02,.12);
});
effect('voice_reply',.55,1277,(t,n)=>
  .085*(chime(t,0,329.6,.16)+.4*chime(t,0,660.5,.08))+.055*chime(t,.055,493.9,.17)+.018*n.high*damp(t,.001,.014));
effect('voice_part',.85,3511,(t,n)=>
  .080*(chime(t,0,329.6,.24)+.3*chime(t,0,660,.1))+.085*chime(t,.09,220,.30)+.03*n.low*damp(t,.02,.1));
effect('hint',.75,4159,(t,n)=>
  .060*chime(t,0,987.8,.20)+.048*chime(t,.075,1318.5,.24)+.016*n.high*damp(t,.001,.02));
effect('hint_done',.8,6373,(t,n)=>
  .055*chime(t,0,1318.5,.16)+.055*chime(t,.07,1568,.18)+.045*chime(t,.14,1975.5,.26));
effect('hop',.22,8713,(t,n)=>
  (.20*n.mid+.10*n.high)*damp(t,.004,.040)+.075*tone(t,330,620)*damp(t,.004,.050));
effect('vault',.34,2087,(t,n)=>
  (.30*n.mid+.10*n.low)*damp(t,.045,.075)+.17*tone(t,120,-210)*damp(t,.002,.030));
effect('page',.30,3881,(t,n)=>
  (.13*n.high+.10*n.mid)*damp(t,.022,.055)+.035*chime(t,.015,740,.09));
effect('ui_hover',.09,2237,(t,n)=>
  .070*tone(t,1180,-900)*damp(t,.001,.018)+.02*n.high*damp(t,.001,.008));
