// تفاصيل الدبابة السينمائية: خامة حديد عسكري مطفي (غبار، خدوش، صدا على الحواف)، علم مرسوم على الجنب،
// أنتينات تهتز، فوهة إلها سُمك، ونوابض للعجلات والجنزير.
import * as THREE from 'three';
import { DecalGeometry } from 'three/examples/jsm/geometries/DecalGeometry.js';
import { drawIraqFlagCanvas } from './textures.js';

// ---------------------------------------------------------------- الخامة
const NOISE = `
float tfH(vec3 p){ p=fract(p*0.3183099+0.1); p*=17.0; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
float tfN(vec3 x){ vec3 i=floor(x), f=fract(x); f=f*f*(3.0-2.0*f);
  return mix(mix(mix(tfH(i),tfH(i+vec3(1,0,0)),f.x),mix(tfH(i+vec3(0,1,0)),tfH(i+vec3(1,1,0)),f.x),f.y),
             mix(mix(tfH(i+vec3(0,0,1)),tfH(i+vec3(1,0,1)),f.x),mix(tfH(i+vec3(0,1,1)),tfH(i+vec3(1,1,1)),f.x),f.y),f.z); }
float tfF(vec3 p){ return 0.55*tfN(p)+0.3*tfN(p*2.03)+0.15*tfN(p*4.1); }
`;
// يضيف للشيدر: غبار فوق السطوح المستوية وعلى الأجزاء الواطية، خدوش لماعة على الحواف، صدا خفيف بالزوايا
// sc = كم وحدة من المجسم تساوي متر (حتى حجم الغبار يبقى ثابت بكل الدبابات)
export function applyGrime(sh, opts) {
  const u = sh.uniforms;
  u.uGrimeSc = { value: opts.sc || 1 };
  u.uGrimeLow = { value: opts.low ?? 0.1 };
  u.uDust = { value: new THREE.Color(opts.dust || '#b49a72') };
  u.uGrimeK = opts.k || { value: 1 };
  sh.vertexShader = 'varying vec3 vGrP; varying vec3 vGrN;\n' + sh.vertexShader.replace('#include <begin_vertex>', '#include <begin_vertex>\n vGrP = position; vGrN = normal;');
  sh.fragmentShader = 'uniform float uGrimeSc; uniform float uGrimeLow; uniform vec3 uDust; uniform float uGrimeK; varying vec3 vGrP; varying vec3 vGrN;\n' + NOISE +
    sh.fragmentShader
      .replace('#include <map_fragment>', `#include <map_fragment>
  vec3 gP = vGrP * uGrimeSc; vec3 gN = normalize(vGrN);
  float gEdge = clamp(length(fwidth(gN)) * 3.2, 0.0, 1.0);           // حواف وزوايا
  float gBig = tfF(gP * 1.6), gFine = tfN(gP * 38.0);
  float gTop = smoothstep(0.45, 0.95, gN.y);                           // سطوح فوق يتجمع عليها غبار
  float gLow = 1.0 - smoothstep(uGrimeLow, uGrimeLow + 0.9, gP.y); // الجزء الواطي (العجلات والبدن التحتاني) بالمتر
  float dust = clamp((gTop * 0.55 + gLow * 0.65) * smoothstep(0.25, 0.75, gBig + gFine * 0.25), 0.0, 0.85) * uGrimeK;
  float lum = dot(diffuseColor.rgb, vec3(0.3, 0.59, 0.11));
  diffuseColor.rgb = mix(diffuseColor.rgb, uDust * (0.55 + lum * 0.6), dust * 0.62);
  // خدوش: خطوط رفيعة بالطول، أكثر على الحواف — حديد مكشوف فاتح
  float scr = smoothstep(0.86, 0.93, tfN(gP * vec3(9.0, 120.0, 9.0) + gBig * 3.0)) * (0.35 + gEdge) * uGrimeK;
  diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.52, 0.5, 0.46), clamp(scr, 0.0, 1.0) * 0.55);
  // صدا خفيف بالحواف والزوايا الواطية
  float rust = gEdge * smoothstep(0.55, 0.8, tfF(gP * 5.0 + 7.3)) * (0.6 + gLow * 0.6) * uGrimeK;
  diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.33, 0.17, 0.08), clamp(rust, 0.0, 1.0) * 0.5);
  float gBare = clamp(scr, 0.0, 1.0); float gDust = dust;`)
      .replace('#include <roughnessmap_fragment>', `#include <roughnessmap_fragment>
  roughnessFactor = clamp(mix(0.74, 0.93, gDust) - gBare * 0.35 + (gFine - 0.5) * 0.08, 0.2, 1.0);`)
      .replace('#include <metalnessmap_fragment>', `#include <metalnessmap_fragment>
  metalnessFactor = clamp(0.32 * (1.0 - gDust) + gBare * 0.5, 0.0, 1.0);`);
}

// ---------------------------------------------------------------- العلم المرسوم
let flagTex = null;
function paintedFlagTexture() {
  if (flagTex) return flagTex;
  const c = document.createElement('canvas'); c.width = 384; c.height = 256; const g = c.getContext('2d');
  drawIraqFlagCanvas(g, c.width, c.height);
  // صبغ مستهلك: خدوش وتقشير بالحواف وغبار
  g.globalCompositeOperation = 'destination-out';
  for (let i = 0; i < 260; i++) {
    const x = Math.random() * c.width, y = Math.random() * c.height, edge = Math.min(x, y, c.width - x, c.height - y) < 26;
    g.globalAlpha = edge ? 0.9 : 0.35 + Math.random() * 0.4;
    if (Math.random() < 0.6) { g.lineWidth = 0.6 + Math.random() * 1.6; g.beginPath(); g.moveTo(x, y); g.lineTo(x + (Math.random() - 0.5) * 50, y + (Math.random() - 0.5) * 8); g.stroke(); }
    else { g.beginPath(); g.arc(x, y, (edge ? 3 : 1) + Math.random() * (edge ? 9 : 3), 0, 7); g.fill(); }
  }
  g.globalCompositeOperation = 'source-atop'; g.globalAlpha = 0.22; g.fillStyle = '#a58c66';
  for (let i = 0; i < 40; i++) { g.beginPath(); g.ellipse(Math.random() * c.width, c.height * (0.6 + Math.random() * 0.5), 30 + Math.random() * 60, 10 + Math.random() * 20, 0, 0, 7); g.fill(); }
  flagTex = new THREE.CanvasTexture(c); flagTex.colorSpace = THREE.SRGBColorSpace; flagTex.anisotropy = 4;
  return flagTex;
}
// يرسم العلم على جنب البدن (يلتصق على شكل الحديد نفسه)
export function paintFlag(hullMesh, parent, at, size) {
  const mat = new THREE.MeshStandardMaterial({ map: paintedFlagTexture(), transparent: true, roughness: 0.86, metalness: 0.05, polygonOffset: true, polygonOffsetFactor: -4, depthWrite: false });
  hullMesh.updateMatrixWorld(true);
  const ray = new THREE.Raycaster(), out = [];
  for (const side of [1, -1]) {
    // نلگى سطح الجنب بشعاع من برّا
    const from = new THREE.Vector3(at.x, at.y, side * 20).applyMatrix4(parent.matrixWorld);
    const dir = new THREE.Vector3(0, 0, -side).transformDirection(parent.matrixWorld);
    ray.set(from, dir); const hit = ray.intersectObject(hullMesh, false)[0];
    if (!hit) continue;
    const n = hit.face.normal.clone().transformDirection(hullMesh.matrixWorld);
    const q = new THREE.Object3D(); q.position.copy(hit.point); q.lookAt(hit.point.clone().add(n));
    if (side < 0) q.rotateZ(0); // الاتجاه يبقى من اليمين لليسار بالجهتين
    const dg = new DecalGeometry(hullMesh, hit.point, q.rotation, new THREE.Vector3(size.x, size.y, 0.8));
    const d = new THREE.Mesh(dg, mat); d.renderOrder = 2; d.userData.keep = true;
    // الديكال بإحداثيات العالم — نرجعه لإحداثيات الأب
    parent.updateMatrixWorld(true); const inv = parent.matrixWorld.clone().invert(); dg.applyMatrix4(inv);
    parent.add(d); out.push(d);
  }
  return out;
}

// ---------------------------------------------------------------- أنتين يهتز (سلسلة قطع بنابض)
export function whipAntenna(len = 2.4, segs = 7) {
  const root = new THREE.Group(), mat = new THREE.MeshStandardMaterial({ color: '#2a2b26', roughness: 0.6, metalness: 0.5 });
  const base = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.08, 0.14, 10), mat); base.position.y = 0.07; root.add(base);
  const sl = len / segs, nodes = []; let p = root, y = 0.14;
  for (let i = 0; i < segs; i++) {
    const n = new THREE.Group(); n.position.y = y; p.add(n); y = sl; p = n;
    const r0 = 0.013 * (1 - i / segs) + 0.004, r1 = 0.013 * (1 - (i + 1) / segs) + 0.004;
    const m = new THREE.Mesh(new THREE.CylinderGeometry(r1, r0, sl, 5), mat); m.position.y = sl / 2; m.castShadow = true; n.add(m);
    nodes.push(n);
  }
  const tip = new THREE.Mesh(new THREE.SphereGeometry(0.02, 6, 4), mat); tip.position.y = sl; p.add(tip);
  // نابض لكل محور: الانحناء يتوزع على القطع (القمة تتحرك أكثر)
  const st = { a: 0, v: 0, b: 0, w: 0 };
  root.userData.antenna = {
    // push: تسارع البدن بالاتجاه الطولي (م/ث²) ، bump: هزة عمودية
    step(dt, push, bump, t) {
      const k = 55, c = 3.2;
      st.v += (-k * st.a - c * st.v - push * 0.045) * dt; st.a += st.v * dt;
      st.w += (-k * 0.8 * st.b - c * st.w - bump * 0.04) * dt; st.b += st.w * dt;
      const sway = Math.sin(t * 2.1) * 0.012; // نسمة هوا
      nodes.forEach((n, i) => { const f = (i + 1) / nodes.length; n.rotation.z = (st.a + sway) * f * 0.55; n.rotation.x = st.b * f * 0.35; });
    },
  };
  return root;
}

// ---------------------------------------------------------------- فوهة السبطانة (فتحة غامقة وحافة إلها سُمك)
export function muzzleCrown(r) {
  const g = new THREE.Group(), steel = new THREE.MeshStandardMaterial({ color: '#3b3d36', roughness: 0.55, metalness: 0.6 });
  const ring = new THREE.Mesh(new THREE.TorusGeometry(r * 0.78, r * 0.22, 8, 20), steel); ring.rotation.y = Math.PI / 2; g.add(ring);
  const bore = new THREE.Mesh(new THREE.CircleGeometry(r * 0.62, 18), new THREE.MeshBasicMaterial({ color: '#050505' })); bore.rotation.y = Math.PI / 2; bore.position.x = -0.02; g.add(bore);
  return g;
}

// ---------------------------------------------------------------- النوابض (لكل عجلة نابض + مخمّد)
// wheels: [{piv, y0, x}] بإحداثيات الدبابة · يرجع إزاحات العجلات (حتى الجنزير التحتاني ينحني وياها)
export function makeSuspension(wheels) {
  const s = wheels.map((w) => ({ ...w, o: 0, v: 0 }));
  return {
    list: s,
    // gAt(dx) = فرق ارتفاع الأرض تحت العجلة عن خط البدن (+ = مطب يدفع العجلة لفوگ)
    step(dt, gAt) {
      const k = 260, c = 18; dt = Math.min(dt, 1 / 30);
      for (const w of s) {
        const target = THREE.MathUtils.clamp(gAt(w.x), -0.12, 0.2);
        w.v += (k * (target - w.o) - c * w.v) * dt; w.o += w.v * dt;
        w.o = THREE.MathUtils.clamp(w.o, -0.14, 0.24);
        w.piv.position.y = w.y0 + w.o;
      }
    },
  };
}
