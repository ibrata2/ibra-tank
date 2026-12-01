// المظهر: خامات الأرض PBR المولدة بالكود (قابلة للتكرار بدون حواف)، انعكاس السما الحقيقي (IBL)، وحدّة النسيج
import * as THREE from 'three';
import { rng } from './textures.js';

// ---------------------------------------------------------------- حدّة النسيج
// الأرض تنشاف بزاوية مايلة فتاخذ فلترة أعلى، والمجسمات أقل (الموبايل: بدون زيادة حتى الأداء يبقى مثل ما هو)
let ANISO = 4, ANISO_MODEL = 1;
export function setAnisotropy(n, model = 1) { ANISO = Math.max(1, n | 0); ANISO_MODEL = Math.max(1, model | 0); }
export function sharpen(tex) { if (tex && tex.anisotropy !== ANISO) { tex.anisotropy = ANISO; tex.needsUpdate = true; } return tex; }
const MAPS = ['map', 'normalMap', 'roughnessMap', 'metalnessMap', 'emissiveMap', 'aoMap'];
// يطبق الفلترة المتباينة على كل نسيج بالمجسم — يخلي التفاصيل حادة بالزوايا المايلة بدون كلفة تذكر
export function sharpenModel(root) {
  root.traverse((o) => {
    if (!o.isMesh || !o.material) return;
    for (const m of Array.isArray(o.material) ? o.material : [o.material]) for (const k of MAPS) if (m[k]) m[k].anisotropy = ANISO_MODEL;
  });
  return root;
}

// ---------------------------------------------------------------- ضجيج دوري (يتكرر بدون حواف)
function lattice(period, r) { const a = new Float32Array(period * period); for (let i = 0; i < a.length; i++) a[i] = r(); return a; }
function sampleLattice(a, p, x, y) {
  const x0 = Math.floor(x), y0 = Math.floor(y), fx = x - x0, fy = y - y0;
  const sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
  const i0 = ((x0 % p) + p) % p, i1 = (i0 + 1) % p, j0 = ((y0 % p) + p) % p, j1 = (j0 + 1) % p;
  const v00 = a[j0 * p + i0], v10 = a[j0 * p + i1], v01 = a[j1 * p + i0], v11 = a[j1 * p + i1];
  return (v00 + (v10 - v00) * sx) * (1 - sy) + (v01 + (v11 - v01) * sx) * sy;
}
function fbm(size, period, octaves, seed, gain = 0.5, ridged = false) {
  const r = rng(seed), out = new Float32Array(size * size);
  let amp = 1, norm = 0;
  for (let o = 0; o < octaves; o++) {
    const p = period << o; if (p > size / 2) break;
    const L = lattice(p, r);
    for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
      let v = sampleLattice(L, p, x / size * p, y / size * p);
      if (ridged) v = 1 - Math.abs(v * 2 - 1);
      out[y * size + x] += v * amp;
    }
    norm += amp; amp *= gain;
  }
  for (let i = 0; i < out.length; i++) out[i] /= norm;
  return out;
}

// ارتفاع السطح لكل نوع أرض — منه ينحسب البروز (normal) والخشونة وتظليل اللون
const GROUND = {
  // رمل: تموجات الريح + حبيبات
  sand(S) {
    const warp = fbm(S, 4, 3, 11), grain = fbm(S, 64, 2, 12), drift = fbm(S, 2, 2, 13), h = new Float32Array(S * S);
    for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
      const i = y * S + x;
      const ph = (y / S) * 14 + (x / S) * 3 + (warp[i] - 0.5) * 3.2;
      const rip = Math.pow(0.5 + 0.5 * Math.sin(ph * Math.PI * 2), 1.6);
      const patch = THREE.MathUtils.smoothstep(drift[i], 0.3, 0.68); // التموجات تطلع بقع بقع مو بكل مكان
      h[i] = 0.42 * rip * patch + 0.38 * drift[i] + 0.2 * grain[i];
    }
    return { h, strength: 1.9, rough: [0.86, 1.0], tone: 0.3 };
  },
  // تراب وعشب: كتل ناعمة + حبيبات
  soil(S) {
    const a = fbm(S, 8, 5, 21), g = fbm(S, 64, 2, 22), h = new Float32Array(S * S);
    for (let i = 0; i < h.length; i++) h[i] = 0.62 * a[i] + 0.38 * g[i] * g[i] * 1.6;
    return { h, strength: 1.5, rough: [0.82, 1.0], tone: 0.4 };
  },
  // شارع/أنقاض: حصى ناعم وتشققات
  gravel(S) {
    const a = fbm(S, 32, 3, 31), b = fbm(S, 4, 4, 32, 0.5, true), g = fbm(S, 128, 1, 33), h = new Float32Array(S * S);
    for (let i = 0; i < h.length; i++) { const crack = Math.pow(b[i], 6); h[i] = 0.5 * a[i] + 0.35 * g[i] + 0.15 - 0.35 * (crack > 0.55 ? (crack - 0.55) * 2.2 : 0); }
    return { h, strength: 1.9, rough: [0.7, 0.98], tone: 0.42 };
  },
  // صخر جبلي: نتوءات حادة
  rock(S) {
    const a = fbm(S, 4, 6, 41, 0.55, true), g = fbm(S, 64, 2, 42), h = new Float32Array(S * S);
    for (let i = 0; i < h.length; i++) h[i] = 0.72 * a[i] + 0.28 * g[i];
    return { h, strength: 1.9, rough: [0.78, 1.0], tone: 0.44 };
  },
  // ثلج: كثبان ناعمة ولمعة خفيفة
  snow(S) {
    const a = fbm(S, 4, 4, 51), g = fbm(S, 128, 1, 52), h = new Float32Array(S * S);
    for (let i = 0; i < h.length; i++) h[i] = 0.85 * a[i] + 0.15 * g[i];
    return { h, strength: 1.5, rough: [0.48, 0.78], tone: 0.2 };
  },
};
export const GROUND_KIND = { desert: 'sand', palms: 'sand', countryside: 'soil', marsh: 'soil', city: 'gravel', ruins: 'gravel', mountains: 'rock', ice: 'snow' };

function dataTex(data, S) {
  const t = new THREE.DataTexture(data, S, S, THREE.RGBAFormat);
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.magFilter = THREE.LinearFilter; t.minFilter = THREE.LinearMipmapLinearFilter; t.generateMipmaps = true;
  t.anisotropy = ANISO; t.needsUpdate = true;
  return t;
}
const groundCache = {};
// يرجع { map, normalMap } لنوع الأرض — من نفس حقل الارتفاع (النسيج ينبني أول ما ينطلب بس)
export function groundMaps(kind, size = 512) {
  const key = kind + size;
  if (groundCache[key]) return groundCache[key];
  const S = size, { h, strength, rough, tone } = (GROUND[kind] || GROUND.sand)(S);
  let lo = 1e9, hi = -1e9; for (let i = 0; i < h.length; i++) { if (h[i] < lo) lo = h[i]; if (h[i] > hi) hi = h[i]; }
  const k = 1 / Math.max(1e-5, hi - lo); for (let i = 0; i < h.length; i++) h[i] = (h[i] - lo) * k;
  const col = new Uint8Array(S * S * 4), nrm = new Uint8Array(S * S * 4);
  const H = (x, y) => h[((y + S) % S) * S + ((x + S) % S)];
  for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
    const i = (y * S + x) * 4, v = h[y * S + x];
    // Sobel دوري (يلف على الحواف)
    const dx = (H(x + 1, y - 1) + 2 * H(x + 1, y) + H(x + 1, y + 1)) - (H(x - 1, y - 1) + 2 * H(x - 1, y) + H(x - 1, y + 1));
    const dy = (H(x - 1, y + 1) + 2 * H(x, y + 1) + H(x + 1, y + 1)) - (H(x - 1, y - 1) + 2 * H(x, y - 1) + H(x + 1, y - 1));
    let nx = -dx * strength, ny = -dy * strength, nz = 1; const l = Math.hypot(nx, ny, nz); nx /= l; ny /= l; nz /= l;
    nrm[i] = (nx * 0.5 + 0.5) * 255; nrm[i + 1] = (ny * 0.5 + 0.5) * 255; nrm[i + 2] = (nz * 0.5 + 0.5) * 255; nrm[i + 3] = 255;
    // اللون (للأجهزة الخفيفة بدون خريطة بروز): رمادي حوالين 0.5 ينضرب بلون الأرض، والبروز مرسوم بيه كتظليل ثابت
    const c = THREE.MathUtils.clamp(0.5 + (v - 0.5) * tone + (nx * -0.55 + ny * 0.6) * 0.3, 0, 1) * 255;
    col[i] = col[i + 1] = col[i + 2] = c; col[i + 3] = 255;
  }
  let tm = null, tn = null;
  return (groundCache[key] = { get map() { return tm || (tm = dataTex(col, S)); }, get normalMap() { return tn || (tn = dataTex(nrm, S)); } });
}

let waterN = null;
// موج المي: خريطة بروز دورية تتحرك وقت اللعب
export function waterNormal(size = 256) {
  if (waterN) return waterN;
  const S = size, a = fbm(S, 8, 4, 71), b = fbm(S, 16, 3, 72, 0.5, true), h = new Float32Array(S * S);
  for (let i = 0; i < h.length; i++) h[i] = 0.6 * a[i] + 0.4 * b[i];
  const nrm = new Uint8Array(S * S * 4), H = (x, y) => h[((y + S) % S) * S + ((x + S) % S)];
  for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
    const i = (y * S + x) * 4;
    let nx = -(H(x + 1, y) - H(x - 1, y)) * 5, ny = -(H(x, y + 1) - H(x, y - 1)) * 5, nz = 1; const l = Math.hypot(nx, ny, nz);
    nrm[i] = (nx / l * 0.5 + 0.5) * 255; nrm[i + 1] = (ny / l * 0.5 + 0.5) * 255; nrm[i + 2] = (nz / l * 0.5 + 0.5) * 255; nrm[i + 3] = 255;
  }
  return (waterN = dataTex(nrm, S));
}

// ---------------------------------------------------------------- المي الواقعي (صور نسيج حقيقية)
// assets/tex: water_river / water_marsh / water_sea (لون)، water_n (موج)، water_foam (رغوة)، shore_mud (طين الجرف)
const texCache = {};
export function photoTex(name, color = true) {
  if (texCache[name]) return texCache[name];
  const t = new THREE.TextureLoader().load('assets/tex/' + (name.includes('.') ? name : name + '.jpg'));
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  if (color) t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = ANISO;
  return (texCache[name] = t);
}
// ساعة المي المشتركة: طبقتين موج تمشي باتجاهين مختلفين بنفس خريطة البروز
export const WATER_T = { value: 0 };
const twoLayer = (src) => src.split('texture2D( normalMap, vNormalMapUv )').join(
  '( ( texture2D( normalMap, vNormalMapUv + vec2( uWT * 0.019, uWT * 0.011 ) ) + texture2D( normalMap, vNormalMapUv * 0.53 + vec2( -uWT * 0.014, uWT * 0.021 ) ) ) * 0.5 )');
export function waterMaterial(kind, night, opacity = 0.92) {
  const map = photoTex('water_' + kind), n = photoTex('water_n', false);
  n.repeat.set(3, 3);
  const m = new THREE.MeshStandardMaterial({
    map, color: night ? '#5d6c82' : '#d8d8d8',
    // إشعاع خفيف من نفس الصورة: لون المي يبقى واضح بالغروب، والانعكاس فوقه
    emissiveMap: map, emissive: night ? '#2a3a50' : '#ffffff', emissiveIntensity: night ? 0.5 : 0.42,
    roughness: kind === 'marsh' ? 0.3 : 0.2, metalness: 0.04, transparent: true, opacity,
    normalMap: n, normalScale: new THREE.Vector2(kind === 'sea' ? 0.7 : kind === 'marsh' ? 0.25 : 0.45, kind === 'sea' ? 0.7 : kind === 'marsh' ? 0.25 : 0.45),
    envMapIntensity: kind === 'sea' ? 0.38 : 0.24,
  });
  m.onBeforeCompile = (sh) => {
    sh.uniforms.uWT = WATER_T;
    sh.fragmentShader = 'uniform float uWT;\n' + sh.fragmentShader.replace('#include <normal_fragment_maps>', twoLayer(THREE.ShaderChunk.normal_fragment_maps));
  };
  m.customProgramCacheKey = () => 'water2';
  return m;
}
// إحداثيات نسيج بالعالم (متر) حتى الحجم يبقى ثابت مهما كان طول القطعة
export function worldUV(geo, ox, oz, tile) {
  const p = geo.attributes.position, uv = geo.attributes.uv;
  for (let i = 0; i < p.count; i++) uv.setXY(i, (p.getX(i) + ox) / tile, -(p.getZ(i) + oz) / tile);
  uv.needsUpdate = true;
}
// شريط على حافة المي: رغوة (جهة المي) أو طين مبلول (جهة اليابسة) — يتلاشى بالعرض
export function shoreStrip(pts, width, rows, yAt, tex, tile, opts = {}) {
  const n = pts.length; if (n < 2) return null;
  const pos = new Float32Array(n * rows * 3), col = new Float32Array(n * rows * 4), uv = new Float32Array(n * rows * 2), idx = [];
  for (let i = 0; i < n; i++) {
    const [x, z, dx, dz] = pts[i];
    for (let j = 0; j < rows; j++) {
      const f = j / (rows - 1), px = x + dx * width * f, pz = z + dz * width * f, k = i * rows + j;
      pos.set([px, yAt(px, pz), pz], k * 3);
      const a = (opts.fade ? opts.fade(f) : 1 - f);
      col.set([1, 1, 1, a], k * 4);
      uv.set([px / tile, pz / tile], k * 2);
      if (i && j) { const a0 = (i - 1) * rows + j - 1, b0 = a0 + 1, c0 = k - 1, d0 = k; idx.push(a0, c0, b0, b0, c0, d0); }
    }
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  g.setAttribute('color', new THREE.BufferAttribute(col, 4));
  g.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
  g.setIndex(idx); g.computeVertexNormals();
  // الاتجاه يختلف حسب جهة الشريط — نخلي الوجهين مرسومين
  const m = new THREE.MeshStandardMaterial({ vertexColors: true, transparent: true, depthWrite: false, side: THREE.DoubleSide, roughness: opts.rough ?? 0.5, metalness: 0, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2, ...(opts.alphaMap ? { alphaMap: tex, color: opts.color || '#ffffff' } : { map: tex }), opacity: opts.opacity ?? 1 });
  const mesh = new THREE.Mesh(g, m); mesh.receiveShadow = true; mesh.renderOrder = opts.order || 1;
  return mesh;
}

// ---------------------------------------------------------------- انعكاس السما (IBL)
// يبني قبة سما من ألوان وقت المرحلة + قرص الشمس/القمر، ويحولها لخريطة إضاءة محيطية.
// النتيجة: المعدن والمي يعكسون سما المرحلة نفسها، والظل ياخذ لون السما بدل رمادي ثابت.
let pmrem = null, envRT = null, envKey = '';
export function skyEnvironment(renderer, scene, time, groundHex) {
  const key = time.name + groundHex;
  if (key === envKey && envRT) return;
  if (!pmrem) pmrem = new THREE.PMREMGenerator(renderer);
  const sc = new THREE.Scene();
  const geo = new THREE.SphereGeometry(60, 32, 24);
  const top = new THREE.Color(time.skyTop), mid = new THREE.Color(time.skyMid), bot = new THREE.Color(time.skyBottom);
  const gnd = new THREE.Color(groundHex).multiplyScalar(time.night ? 0.12 : 0.55);
  const low = time.sunPos[1] < 30; // شمس واطية (فجر/غروب): السما أغمق فنقويها حتى الأرض ما تظلم
  const gain = time.night ? 1.5 : low ? 1.5 : 1.1; // السما أسطع من لونها المرسوم (مصدر نور)
  const pos = geo.attributes.position, cols = new Float32Array(pos.count * 3), c = new THREE.Color();
  for (let i = 0; i < pos.count; i++) {
    const e = pos.getY(i) / 60; // -1..1
    if (e >= 0) { if (e < 0.35) c.copy(bot).lerp(mid, e / 0.35); else c.copy(mid).lerp(top, (e - 0.35) / 0.65); c.multiplyScalar(gain); }
    else c.copy(bot).multiplyScalar(gain).lerp(gnd, Math.min(1, -e * 6));
    // نخفف تشبع لون السما بالإضاءة المحيطية حتى الغروب ما يصبغ كل شي أحمر
    const l = c.r * 0.3 + c.g * 0.55 + c.b * 0.15; const ds = low ? 0.6 : 0.4; c.r += (l - c.r) * ds; c.g += (l - c.g) * ds; c.b += (l - c.b) * ds;
    cols[i * 3] = c.r; cols[i * 3 + 1] = c.g; cols[i * 3 + 2] = c.b;
  }
  geo.setAttribute('color', new THREE.BufferAttribute(cols, 3));
  sc.add(new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ vertexColors: true, side: THREE.BackSide, toneMapped: false, fog: false })));
  // قرص الشمس/القمر بنفس اتجاه الضوء — يعطي لمعة حقيقية على المعدن
  const dir = new THREE.Vector3(...time.sunPos).normalize();
  const sunC = new THREE.Color(time.sunColor).multiplyScalar(time.night ? 3 : 7);
  const sun = new THREE.Mesh(new THREE.SphereGeometry(time.night ? 2.5 : 3.5, 16, 12), new THREE.MeshBasicMaterial({ color: sunC, toneMapped: false, fog: false }));
  sun.position.copy(dir).multiplyScalar(52); sc.add(sun);
  const rt = pmrem.fromScene(sc, 0.035);
  geo.dispose(); sun.geometry.dispose();
  if (envRT) envRT.dispose();
  envRT = rt; envKey = key;
  scene.environment = rt.texture;
}
