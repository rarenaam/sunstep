import { mkdirSync, writeFileSync } from 'node:fs';

const rig = [
  ['Pelvis', -1, [0, .84, 0]],
  ['Spine', 0, [0, .97, 0]],
  ['Chest', 1, [0, 1.18, -.005]],
  ['Head', 2, [0, 1.40, -.012]],
  ['UpperArm.L', 2, [-.244, 1.26, 0]],
  ['Forearm.L', 4, [-.335, 1.04, 0]],
  ['Hand.L', 5, [-.369, .866, -.014]],
  ['UpperArm.R', 2, [.244, 1.26, 0]],
  ['Forearm.R', 7, [.335, 1.04, 0]],
  ['Hand.R', 8, [.369, .866, -.014]],
  ['Thigh.L', 0, [-.121, .84, 0]],
  ['Shin.L', 10, [-.121, .475, 0]],
  ['Foot.L', 11, [-.121, .130, 0]],
  ['Thigh.R', 0, [.121, .84, 0]],
  ['Shin.R', 13, [.121, .475, 0]],
  ['Foot.R', 14, [.121, .130, 0]],
];
const profiles = {
  runner:  { top:'348be8', seam:'66bcff', dark:'285eaf', pants:'2e465d', stripe:'678aa3', shoes:'fff4e6', accent:'ff9a50', skin:'ffd5b5', shade:'f4aa91', hair:'8b593a', locks:'b57745', kind:'hoodie' },
  trainer: { top:'d95742', seam:'f0815a', dark:'963d39', pants:'354557', stripe:'677787', shoes:'fff2d6', accent:'ffcb67', skin:'efba99', shade:'e99e80', hair:'634138', locks:'825741', kind:'coach' },
  keeper:  { top:'d99847', seam:'edbc71', dark:'99613b', pants:'394a4a', stripe:'687674', shoes:'694d47', accent:'72c4af', skin:'ffceb1', shade:'eea58b', hair:'ad623d', locks:'da9257', kind:'apron' },
  guide:   { top:'3c977b', seam:'8dcf9d', dark:'287164', pants:'4c4a60', stripe:'77738c', shoes:'ede3bc', accent:'f0bf5d', skin:'f8caaa', shade:'e89374', hair:'765041', locks:'946644', kind:'guide' },
};

const linear = value => value <= .04045 ? value / 12.92 : ((value + .055) / 1.055) ** 2.4;
const color = hex => [0, 2, 4].map(index => linear(Number.parseInt(hex.slice(index, index + 2), 16) / 255));
const subtract = (a, b) => a.map((value, i) => value - b[i]);
const signedPow = (value, exponent) => Math.sign(value) * Math.abs(value) ** exponent;

function buildCharacter(profile) {
  const pos = [], normal = [], rgba = [], joints = [], weights = [], idx = [];
  const rigid = bone => [bone, bone, 1];
  function vertex(point, direction, tint, binding) {
    const length = Math.hypot(...direction) || 1;
    pos.push(...point);
    normal.push(...direction.map(value => value / length));
    rgba.push(...tint, 1);
    joints.push(binding[0], binding[1], 0, 0);
    weights.push(binding[2], 1 - binding[2], 0, 0);
  }
  function connect(start, rows, columns) {
    for (let row = 0; row < rows - 1; row++) {
      for (let segment = 0; segment < columns; segment++) {
        const a = start + row * columns + segment;
        const b = start + row * columns + (segment + 1) % columns;
        idx.push(a, b, a + columns, b, b + columns, a + columns);
      }
    }
  }
  function ellipsoid(center, size, tint, bone, segments = 16, stacks = 10, shape = 1) {
    const start = pos.length / 3;
    const c = color(tint);
    for (let stack = 0; stack <= stacks; stack++) {
      const polar = Math.PI * Math.max(.001, Math.min(.999, stack / stacks));
      for (let segment = 0; segment < segments; segment++) {
        const angle = 2 * Math.PI * segment / segments;
        const basis = [Math.sin(polar) * Math.cos(angle), Math.cos(polar), Math.sin(polar) * Math.sin(angle)];
        const coords = basis.map(v => signedPow(v, shape));
        const point = coords.map((v, i) => center[i] + v * size[i]);
        vertex(point, basis.map((v, i) => signedPow(v, 2 - shape) / size[i]), c, rigid(bone));
      }
    }
    connect(start, stacks + 1, segments);
  }
  // Descending cross sections keep fabric continuous over the weighted joints.
  function garment(rings, tint, segments = 16) {
    const start = pos.length / 3;
    const c = color(tint);
    rings.forEach(([x, y, z, width, depth, binding], row) => {
      const before = rings[Math.max(0, row - 1)];
      const after = rings[Math.min(rings.length - 1, row + 1)];
      for (let segment = 0; segment < segments; segment++) {
        const angle = segment * Math.PI * 2 / segments;
        const along = Math.cos(angle), across = Math.sin(angle);
        const point = [x + width * along, y, z + depth * across];
        const dy = before[1] - after[1];
        const dr = (after[3] - before[3]) * along ** 2 + (after[4] - before[4]) * across ** 2;
        vertex(point, [along * dy, dr, across * dy], c, binding);
      }
    });
    connect(start, rings.length, segments);
  }
  function pill(a, b, radius, tint, bone) {
    const c = color(tint);
    const start = pos.length / 3;
    const axis = subtract(a, b);
    const length = Math.hypot(...axis);
    const up = axis.map(v => v / length);
    const guide = Math.abs(up[1]) > .9 ? [1, 0, 0] : [0, 1, 0];
    const cross = (u, v) => [u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]];
    const tangent = cross(guide, up);
    const right = tangent.map(v => v / Math.hypot(...tangent));
    const forward = cross(right, up);
    const rings = [[a,.06,1],[a,.94,.33],[a,1,0],[b,1,0],[b,.94,-.33],[b,.06,-1]];
    for (const [center,rise,cap] of rings) {
      for (let slice = 0; slice < 8; slice++) {
        const angle = Math.PI * 2 * slice / 8;
        const radial = right.map((v,i) => v * Math.cos(angle) + forward[i] * Math.sin(angle));
        const point = center.map((v,i) => v + radius * (radial[i]*rise + up[i]*cap));
        vertex(point, radial.map((v,i) => v*rise + up[i]*cap), c, rigid(bone));
      }
    }
    connect(start, rings.length, 8);
  }

  garment([
    [0,1.412,0,.065,.060,rigid(2)],
    [0,1.355,.008,.158,.099,rigid(2)],
    [0,1.285,.006,.274,.155,rigid(2)],
    [0,1.19,.009,.239,.162,rigid(2)],
    [0,1.08,.017,.214,.157,[2,1,.43]],
    [0,.987,.015,.202,.147,rigid(1)],
    [0,.91,.012,.205,.135,[1,0,.25]],
    [0,.881,.013,.185,.126,rigid(0)],
    [0,.877,.013,.005,.005,rigid(0)],
  ], profile.top, 24);
  ellipsoid([0,.916,.015],[.195,.044,.137],profile.dark,0,20,8,.70);
  ellipsoid([0,.817,.012],[.221,.105,.133],profile.pants,0);
  ellipsoid([0,1.401,-.013],[.098,.089,.092],profile.skin,3);

  for (const side of [-1, 1]) {
    const arm = side === -1 ? 4 : 7;
    const knee = side === -1 ? 11 : 14;
    const x = value => value * side;
    garment([
      [x(.229),1.327,0,.014,.026,rigid(arm)],
      [x(.255),1.29,0,.092,.096,rigid(arm)],
      [x(.291),1.207,0,.092,.088,rigid(arm)],
      [x(.326),1.096,0,.075,.078,[arm,arm+1,.78]],
      [x(.335),1.035,-.004,.074,.071,[arm,arm+1,.48]],
      [x(.351),.972,-.012,.067,.067,[arm,arm+1,.15]],
      [x(.368),.897,-.015,.057,.063,rigid(arm+1)],
      [x(.368),.884,-.015,.021,.022,rigid(arm+1)],
    ], profile.top);
    ellipsoid([x(.366),.899,-.01],[.057,.032,.064],profile.dark,arm+1,12,8,.72);
    ellipsoid([x(.374),.831,-.012],[.052,.064,.049],profile.skin,arm+2);
    ellipsoid([x(.344),.847,-.047],[.028,.034,.027],profile.skin,arm+2,12,8);

    garment([
      [x(.116),.903,.016,.081,.090,[0,knee-1,.60]],
      [x(.121),.828,.018,.112,.120,[0,knee-1,.28]],
      [x(.121),.700,.013,.097,.100,rigid(knee-1)],
      [x(.121),.557,.006,.077,.080,[knee-1,knee,.82]],
      [x(.121),.474,.008,.073,.077,[knee-1,knee,.5]],
      [x(.121),.413,.011,.068,.071,[knee-1,knee,.10]],
      [x(.121),.293,.009,.055,.061,rigid(knee)],
      [x(.121),.164,.004,.046,.054,rigid(knee)],
      [x(.121),.152,.004,.015,.019,rigid(knee)],
    ], profile.pants);
    pill([x(.217),.793,.018],[x(.193),.603,.018],.010,profile.stripe,knee-1);
    pill([x(.179),.408,.015],[x(.166),.210,.009],.008,profile.stripe,knee);
    ellipsoid([x(.121),.168,.004],[.051,.032,.058],profile.stripe,knee,12,8,.7);
    ellipsoid([x(.121),.053,-.061],[.078,.031,.149],'e4dfc6',knee+1,18,8,.56);
    ellipsoid([x(.121),.092,-.069],[.075,.055,.143],profile.shoes,knee+1,18,10,.64);
    ellipsoid([x(.121),.097,.043],[.076,.048,.045],profile.accent,knee+1,12,8,.72);
    for (let lace = 0; lace < 3; lace++) {
      const z = -.078 - lace * .022;
      pill([x(.096),.141,z],[x(.146),.141,z],.005,'fff1d2',knee+1);
    }
  }

  ellipsoid([0,1.565,-.026],[.174,.178,.150],profile.skin,3,24,16,.91);
  ellipsoid([0,1.489,-.068],[.138,.096,.112],profile.skin,3,20,12,.77);
  ellipsoid([0,1.541,-.171],[.036,.038,.038],profile.skin,3);
  for (const side of [-1,1]) {
    ellipsoid([side*.171,1.556,-.003],[.034,.046,.028],profile.skin,3);
    ellipsoid([side*.067,1.574,-.153],[.030,.028,.022],'fff2db',3,14,10);
    ellipsoid([side*.067,1.575,-.171],[.014,.019,.008],'292f3a',3,12,10);
    ellipsoid([side*.066-.004,1.583,-.177],[.004,.005,.003],'fff3cf',3,8,6);
    pill([side*.039,1.614,-.167],[side*.094,1.625,-.151],.010,profile.hair,3);
    ellipsoid([side*.156,1.617,.002],[.028,.076,.059],profile.hair,3,12,8,.77);
    ellipsoid([side*.107,1.524,-.140],[.031,.016,.010],profile.shade,3,12,7);
  }
  pill([-.029,1.483,-.179],[.021,1.482,-.179],.0045,'93534a',3);
  pill([.021,1.482,-.179],[.036,1.490,-.176],.0045,'93534a',3);
  ellipsoid([0,1.632,.005],[.176,.126,.136],profile.hair,3,20,12);
  const swept = profile.kind === 'hoodie' || profile.kind === 'apron';
  for (let strand = 0; strand < 7; strand++) {
    const x = (strand - 3)*.043;
    const y = (swept ? 1.705 : 1.664) + Math.cos(strand*.9)*.018;
    ellipsoid([x,y,-.095 + Math.abs(x)*.26],[.058,.061,.071],profile.hair,3,13,9);
    if (swept) {
      pill([x,y-.027,-.13 + Math.abs(x)*.24],[x+.037,y+.043,-.102],.031,
        strand%3 === 1 ? profile.locks : profile.hair,3);
    }
  }
  ellipsoid([0,1.598,.084],[.168,.113,.079],profile.hair,3,18,10,.83);
  for (let i=-3;i<=3;i++) {
    ellipsoid([.040*i,1.565+Math.abs(i)*.01,.144-.007*i*i],[.035,.059,.022],profile.hair,3,10,7);
  }
  if (profile.kind === 'coach' || profile.kind === 'apron') {
    for (const side of [-1,1]) {
      pill([side*.143,1.552,-.064],[side*.111,1.453,-.113],.024,profile.hair,3);
      pill([side*.111,1.453,-.113],[side*.039,1.435,-.149],.030,profile.hair,3);
      pill([side*.013,1.509,-.186],[side*.070,1.491,-.163],.014,profile.hair,3);
    }
    ellipsoid([0,1.435,-.144],[.086,.041,.039],profile.hair,3,16,9,.77);
  }

  if (profile.kind === 'hoodie') {
    ellipsoid([0,1.315,.138],[.174,.112,.097],profile.dark,2,20,12,.79);
    ellipsoid([0,1.343,.163],[.136,.091,.075],profile.seam,2,20,12);
    ellipsoid([0,1.365,.179],[.107,.046,.066],profile.top,2,20,10);
    ellipsoid([0,1.012,-.123],[.116,.065,.037],profile.dark,1,20,8,.70);
    ellipsoid([0,1.018,-.146],[.104,.054,.025],profile.top,1,20,8,.73);
    for (const side of [-1,1]) {
      pill([side*.058,1.337,-.104],[side*.082,1.192,-.153],.007,'fcdaa8',2);
      ellipsoid([side*.082,1.190,-.154],[.009,.013,.009],profile.accent,2,10,6);
      ellipsoid([side*.177,1.571,.012],[.047,.082,.062],'23354c',3,20,12,.78);
      ellipsoid([side*.207,1.572,.014],[.031,.066,.052],profile.accent,3,18,10,.76);
      ellipsoid([side*.228,1.571,.014],[.013,.044,.037],'ffc674',3,16,9,.78);
    }
    for (let piece=0;piece<12;piece++) {
      const arc = i => [Math.cos(Math.PI*i/12)*.191,1.586+Math.sin(Math.PI*i/12)*.198,.031];
      pill(arc(piece),arc(piece+1),.019,'23354c',3);
    }
    // The ridge and rising sun echo the enamel pins on the trail.
    for (const side of [-1,1]) {
      pill([side*.075,1.135,.173],[0,1.19,.184],.009,'fff1d2',2);
      pill([side*.045,1.117,.175],[side*.073,1.117,.171],.006,profile.seam,2);
      const arm = side === -1 ? 4 : 7;
      pill([side*.334,1.283,.028],[side*.366,1.190,.032],.012,profile.seam,arm);
      ellipsoid([side*.237,1.571,.012],[.009,.030,.025],'365474',3,14,9);
    }
    ellipsoid([.064,1.180,.171],[.021,.021,.006],profile.accent,2,14,9);
  } else if (profile.kind === 'coach') {
    ellipsoid([0,1.69,-.014],[.185,.070,.144],profile.top,3,18,10,.68);
    ellipsoid([0,1.655,-.139],[.165,.019,.118],profile.accent,3,20,8,.72);
    for (const side of [-1,1]) {
      pill([side*.12,1.28,-.109],[side*.16,1.12,-.115],.012,profile.seam,2);
      ellipsoid([side*.365,.878,-.013],[.064,.033,.062],profile.accent,side<0?5:8);
    }
    ellipsoid([.102,1.215,-.146],[.044,.045,.009],profile.accent,2,12,8);
  } else if (profile.kind === 'apron') {
    ellipsoid([0,1.045,-.145],[.148,.233,.025],profile.dark,1,20,12,.54);
    ellipsoid([0,1.021,-.171],[.100,.063,.016],profile.accent,1,16,8,.62);
    pill([-.104,1.30,-.113],[-.077,1.15,-.158],.014,profile.accent,2);
    pill([.104,1.30,-.113],[.077,1.15,-.158],.014,profile.accent,2);
    for (const side of [-1,1]) {
      for (let piece=0;piece<12;piece++) {
        const rim = i => [side*.067+.044*Math.cos(Math.PI*i/6),1.574+.036*Math.sin(Math.PI*i/6),-.185];
        pill(rim(piece),rim(piece+1),.004,'604835',3);
      }
    }
    pill([-.024,1.582,-.185],[.024,1.582,-.185],.004,'604835',3);
  } else {
    ellipsoid([0,1.708,-.012],[.184,.093,.149],profile.dark,3,20,12,.70);
    ellipsoid([0,1.652,-.021],[.231,.024,.185],profile.seam,3,24,8,.68);
    ellipsoid([0,1.678,-.012],[.188,.024,.154],profile.accent,3,20,8,.76);
    ellipsoid([0,1.130,.149],[.164,.208,.104],profile.dark,2,18,12,.65);
    ellipsoid([0,1.148,.230],[.137,.152,.040],profile.seam,2,18,10,.68);
    ellipsoid([.093,1.225,-.139],[.047,.050,.016],profile.accent,2,12,8);
  }

  const bufferViews = [], accessors = [], binary = [];
  let length = 0;
  function encode(values, type, componentType, components, TypedArray, bounds = false, target) {
    const data = Buffer.from(TypedArray.from(values).buffer);
    const padding = (4 - (data.length % 4)) % 4;
    const view = {buffer:0, byteOffset:length, byteLength:data.length};
    if (target) view.target = target;
    const accessor = {bufferView:bufferViews.length, componentType, count:values.length/components, type};
    if (bounds) {
      accessor.min = Array(components).fill(Infinity);
      accessor.max = Array(components).fill(-Infinity);
      values.forEach((value,i) => {
        const axis = i % components;
        accessor.min[axis] = Math.min(accessor.min[axis],value);
        accessor.max[axis] = Math.max(accessor.max[axis],value);
      });
    }
    binary.push(data,Buffer.alloc(padding));
    length += data.length + padding;
    bufferViews.push(view);
    accessors.push(accessor);
    return accessors.length - 1;
  }
  const attributes = {
    POSITION: encode(pos,'VEC3',5126,3,Float32Array,true,34962),
    NORMAL: encode(normal,'VEC3',5126,3,Float32Array,false,34962),
    COLOR_0: encode(rgba,'VEC4',5126,4,Float32Array,false,34962),
    JOINTS_0: encode(joints,'VEC4',5123,4,Uint16Array,false,34962),
    WEIGHTS_0: encode(weights,'VEC4',5126,4,Float32Array,false,34962),
  };
  const indices = encode(idx,'SCALAR',5123,1,Uint16Array,false,34963);
  const inverse = rig.flatMap(([, , [x,y,z]]) => [1,0,0,0,0,1,0,0,0,0,1,0,-x,-y,-z,1]);
  const matrices = encode(inverse,'MAT4',5126,16,Float32Array);
  const nodes = rig.map(([name,parent,point],id) => {
    const children = rig.flatMap(([, parentId],i) => parentId === id ? [i] : []);
    const translation = parent < 0 ? point : subtract(point,rig[parent][2]);
    return children.length ? {name,translation,children} : {name,translation};
  });
  const meshNode = nodes.push({name:'Outfit',mesh:0,skin:0}) - 1;
  const manifest = {
    asset:{version:'2.0',generator:'Sunskip character workshop'},
    scene:0,scenes:[{nodes:[0,meshNode]}],nodes,
    meshes:[{name:'Clothing and accessories',primitives:[{attributes,indices,material:0}]}],
    materials:[{name:'Dyed fabric and trim',pbrMetallicRoughness:{metallicFactor:0,roughnessFactor:.83}}],
    skins:[{name:'Locomotion rig',skeleton:0,joints:rig.map((_,i)=>i),inverseBindMatrices:matrices}],
    buffers:[{byteLength:length}],bufferViews,accessors,
  };
  const json = Buffer.from(JSON.stringify(manifest));
  const padded = Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,0x20)]);
  const header = Buffer.alloc(20), binHeader = Buffer.alloc(8);
  header.writeUInt32LE(0x46546c67,0);
  header.writeUInt32LE(2,4);
  header.writeUInt32LE(header.length+padded.length+binHeader.length+length,8);
  header.writeUInt32LE(padded.length,12);
  header.writeUInt32LE(0x4e4f534a,16);
  binHeader.writeUInt32LE(length,0);
  binHeader.writeUInt32LE(0x004e4942,4);
  return Buffer.concat([header,padded,binHeader,...binary]);
}

const output = new URL('../assets/characters/',import.meta.url);
mkdirSync(output,{recursive:true});
for (const [name, profile] of Object.entries(profiles)) {
  writeFileSync(new URL(name + '.glb',output),buildCharacter(profile));
}
