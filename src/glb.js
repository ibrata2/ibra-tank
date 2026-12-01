// تحميل مجسمات GLB الاحترافية (من مجلد src/assets) وتقسيمها لقطع متحركة
import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { LITE } from './mobile.js';
import { sharpenModel } from './look.js';

export const GLB = {};
const pending = new Set();
const subs = new Set();
export const glbPending = () => pending.size > 0;
export const glbPendingKeys = () => [...pending];
let nTotal = 0, nDone = 0;
// نسبة تحميل المجسمات (0..1) لشاشة التحميل
export const glbProgress = () => (nTotal ? nDone / nTotal : 0);
export function onGLB(fn) { subs.add(fn); return () => subs.delete(fn); }

async function readAsset(name) {
  if (window.ibra && window.ibra.asset) {
    const u8 = await window.ibra.asset(name);
    if (u8) return u8.buffer.slice(u8.byteOffset, u8.byteOffset + u8.byteLength);
  }
  const r = await fetch('assets/' + name);
  if (!r.ok) throw new Error('missing ' + name);
  return r.arrayBuffer();
}

export function loadGLB(key, file) {
  pending.add(key); nTotal++;
  return readAsset(file)
    .then((buf) => new Promise((res, rej) => new GLTFLoader().parse(buf, '', res, rej)))
    .then((gltf) => { gltf.scene.userData.animations = gltf.animations || []; GLB[key] = sharpenModel(gltf.scene); })
    .catch((e) => console.warn('GLB', file, e && e.message))
    .finally(() => {
      pending.delete(key); nDone++;
      // نسخة الموبايل: النسخ البعيدة/الخفيفة (_far, _lod) هي نفس الأصلية (مخففة أصلاً)
      const al = LITE && GLB[key] ? ['_far', '_lod'].map((sfx) => key + sfx).filter((k) => GLB_FILES[k]) : [];
      for (const k of al) { GLB[k] = GLB[key]; pending.delete(k); }
      if (GLB[key]) for (const f of [...subs]) { f(key); for (const k of al) f(k); }
      if (!pending.size) subs.clear();
    });
}

// يدمج كل meshes المجسم (بعد تطبيق التحويلات) ويقسم المثلثات حسب دالة تصنيف
// classify(cx, cy, cz, boundingBox, maxEdge, u, v) => اسم القطعة (u,v = مركز المثلث على النسيج). يرجع { parts: {name: BufferGeometry}, material }
export function splitGLB(scene, classify, rotY = 0) {
  scene.updateMatrixWorld(true);
  let src = null, material = null;
  scene.traverse((o) => { if (o.isMesh && !src) { src = o; material = o.material; } });
  if (!src) return null;
  const g = src.geometry.clone(); g.applyMatrix4(src.matrixWorld); if (rotY) g.rotateY(rotY);
  const pos = g.attributes.position;
  g.computeBoundingBox(); const bb = g.boundingBox;
  const idx = g.index ? g.index.array : [...Array(pos.count).keys()];
  const uv = g.attributes.uv;
  const lists = {};
  for (let t = 0; t < idx.length; t += 3) {
    const a = idx[t], b = idx[t + 1], c = idx[t + 2];
    const cx = (pos.getX(a) + pos.getX(b) + pos.getX(c)) / 3;
    const cy = (pos.getY(a) + pos.getY(b) + pos.getY(c)) / 3;
    const cz = (pos.getZ(a) + pos.getZ(b) + pos.getZ(c)) / 3;
    const ax = pos.getX(a), ay = pos.getY(a), az = pos.getZ(a), bx = pos.getX(b), by = pos.getY(b), bz = pos.getZ(b), qx = pos.getX(c), qy = pos.getY(c), qz = pos.getZ(c);
    const ed = Math.max(Math.hypot(ax - bx, ay - by, az - bz), Math.hypot(bx - qx, by - qy, bz - qz), Math.hypot(qx - ax, qy - ay, qz - az));
    const k = classify(cx, cy, cz, bb, ed, uv ? (uv.getX(a) + uv.getX(b) + uv.getX(c)) / 3 : 0, uv ? (uv.getY(a) + uv.getY(b) + uv.getY(c)) / 3 : 0);
    (lists[k] || (lists[k] = [])).push(a, b, c);
  }
  const parts = {};
  for (const k in lists) {
    const pg = new THREE.BufferGeometry();
    for (const n in g.attributes) pg.setAttribute(n, g.attributes[n]);
    pg.setIndex(lists[k]);
    parts[k] = pg;
  }
  return { parts, material };
}

// قائمة المجسمات المتوفرة باللعبة — كل ما يوصل مجسم جديد يضاف هنا
// يقرا لون نسيج المادة عند (u,v) — حتى نفصل القطع حسب لونها (مثل الأجزاء الصفرة بمضخة النفط)
export function texSampler(material, size = 256) {
  const img = material && material.map && material.map.image; if (!img) return null;
  try {
    const c = document.createElement('canvas'); c.width = c.height = size;
    const x = c.getContext('2d', { willReadFrequently: true }); x.drawImage(img, 0, 0, size, size);
    const d = x.getImageData(0, 0, size, size).data;
    return (u, v) => { const px = Math.min(size - 1, Math.max(0, Math.floor((u - Math.floor(u)) * size))), py = Math.min(size - 1, Math.max(0, Math.floor((v - Math.floor(v)) * size))); const i = (py * size + px) * 4; return [d[i] / 255, d[i + 1] / 255, d[i + 2] / 255]; };
  } catch (e) { return null; }
}

export const GLB_FILES = { tank0: 'tank_t62.glb', tank1: 'tank_abrams.glb', tank2: 'tank_t90.glb', tank3: 'tank_sep.glb', tank4: 'tank_future.glb', heli0: 'heli_blackhawk.glb', heli1: 'heli_attack.glb', heli2: 'heli_stealth.glb', truck: 'car_truck.glb', suv: 'car_suv.glb', apc: 'car_apc.glb', taxi: 'car_taxi.glb', kia: 'car_minibus.glb', b_fishing: 'boat_mashoof.glb', b_rhib: 'boat_rhib.glb', b_patrol: 'boat_patrol.glb', b_warship: 'boat_warship.glb', b_stealth: 'boat_stealth.glb', b_frigate: 'boat_frigate.glb', sold0: 'soldier_iq_1.glb', sold1: 'soldier_iq_2.glb', sold2: 'soldier_iq_3.glb', sold3: 'soldier_iq_4.glb', sold4: 'soldier_iq_5.glb', en_fighter: 'enemy_fighter.glb', en_heavy: 'enemy_heavy.glb', en_sniper: 'enemy_sniper.glb', en_officer: 'enemy_officer.glb', w_rifle: 'weapon_rifle.glb', w_mg: 'weapon_mg.glb', w_rpg: 'weapon_rpg.glb', w_sniper: 'weapon_sniper.glb', drone: 'weapon_drone.glb', t_euc: 'tree_eucalyptus.glb', t_pine: 'tree_pine.glb', n_rock: 'rocks_set.glb', n_shrub: 'plant_shrub.glb', b_shan: 'bld_shanasheel.glb', b_shops: 'bld_shops.glb', b_shan_far: 'bld_shanasheel_far.glb', b_shops_far: 'bld_shops_far.glb', b_house: 'bld_house.glb', b_house_far: 'bld_house_far.glb', taxi_lod: 'car_taxi_lod.glb', kia_lod: 'car_minibus_lod.glb', b_rural: 'bld_rural.glb', b_rural_far: 'bld_rural_far.glb', b_office: 'bld_office.glb', b_office_far: 'bld_office_far.glb', b_mudhif: 'bld_mudhif.glb', b_checkpoint: 'bld_checkpoint.glb', lm_ziggurat: 'lm_ziggurat.glb', lm_malwiya: 'lm_malwiya.glb', lm_hadba: 'lm_hadba.glb', lm_ishtar: 'lm_ishtar.glb', lm_citadel: 'lm_citadel.glb', lm_tower: 'lm_tower.glb', lm_freedom: 'lm_freedom.glb', lm_dalal: 'lm_dalal.glb', oil_pump: 'oil_pump.glb', oil_tank: 'oil_tank.glb', st_generator: 'st_generator.glb', st_sandbags: 'st_sandbags.glb', st_twall: 'st_twall.glb', st_pole: 'st_pole.glb',
  // مكتبة IBRA: ناس مدنيين وسيارات الشارع
  civ_hero: 'civ_hero.glb', civ_abujasim: 'civ_abujasim.glb', civ_noor: 'civ_noor.glb', civ_murtadha: 'civ_murtadha.glb', civ_saif: 'civ_saif.glb', sold_hassan: 'sold_hassan.glb',
  veh_bike: 'veh_bike.glb', veh_stuta: 'veh_stuta.glb', veh_kia_pickup: 'veh_kia_pickup.glb', veh_saipa_taxi: 'veh_saipa_taxi.glb', veh_armored: 'veh_armored.glb', veh_wreck_car: 'veh_wreck_car.glb', veh_wreck_pickup: 'veh_wreck_pickup.glb',
  park_jeep: 'park_jeep.glb', park_saipa: 'park_saipa.glb', park_yellow: 'park_yellow.glb', park_blue_ev: 'park_blue_ev.glb', park_silver: 'park_silver.glb', park_blue_old: 'park_blue_old.glb' };
export function loadAllGLB() {
  const list = Object.entries(GLB_FILES);
  if (!LITE) return Promise.all(list.map(([k, f]) => loadGLB(k, f)));
  // الموبايل: 4 ملفات بوقت واحد حتى الذاكرة ما تنضغط على الأجهزة الضعيفة
  list.forEach(([k]) => pending.add(k));
  const queue = list.filter(([k]) => !/_(far|lod)$/.test(k));
  const worker = async () => { while (queue.length) { const [k, f] = queue.shift(); await loadGLB(k, f); } };
  return Promise.all([0, 1, 2, 3].map(worker));
}

// غرض ثابت من GLB (صبّة، أكياس رمل، عمود كهرباء…): القاعدة على الأرض ومتوسّط بالعرض والعمق.
// opts: { h: الارتفاع بالمتر | w: العرض | s: مقياس مباشر, rotY }. يرجع Group (أو null إذا المجسم ما وصل)
const propCache = {};
export function glbStatic(key, opts = {}) {
  if (!GLB[key]) return null;
  const ck = key + '|' + (opts.rotY || 0);
  let P = propCache[ck];
  if (!P) { const sp = splitGLB(GLB[key], () => 'all', opts.rotY || 0); if (!sp) return null; sp.parts.all.computeBoundingBox(); P = propCache[ck] = { geom: sp.parts.all, material: sp.material, bb: sp.parts.all.boundingBox }; }
  const bb = P.bb, S = opts.s || (opts.w ? opts.w / (bb.max.x - bb.min.x) : (opts.h || 1) / (bb.max.y - bb.min.y));
  const g = new THREE.Group(), me = new THREE.Mesh(P.geom, P.material);
  me.scale.setScalar(S); me.position.set(-(bb.min.x + bb.max.x) / 2 * S, -bb.min.y * S, -(bb.min.z + bb.max.z) / 2 * S);
  me.castShadow = me.receiveShadow = true; me.userData.keep = true; g.add(me);
  g.userData.size = new THREE.Vector3((bb.max.x - bb.min.x) * S, (bb.max.y - bb.min.y) * S, (bb.max.z - bb.min.z) * S);
  g.userData.bb = bb; g.userData.S = S;
  return g;
}

// مركبة بعجلات (شاحنة، سيارة…) — يضيف الجسم ويفصل العجلات حتى تدور
// cfg: { s, rotY, wheels: [[x, y, r], ...], wz: نسبة |z| الدنيا للعجلات, oy: إزاحة عمودية }
const vehCache = {}, vehTint = {};
export function glbVehicle(key, cfg, parent, tint, opts = {}) {
  if (!GLB[key]) return null;
  const sp = vehCache[key] || (vehCache[key] = splitGLB(GLB[key], (x, y, z, bb) => {
    const zmax = Math.max(-bb.min.z, bb.max.z);
    if (cfg.gun && x > cfg.gun[0] && Math.abs(y - cfg.gun[1]) < cfg.gun[2] && Math.abs(z) < cfg.gun[3]) return 'gun';
    if (Math.abs(z) > (cfg.wz || 0.5) * zmax) for (let i = 0; i < cfg.wheels.length; i++) { const w = cfg.wheels[i]; if (Math.hypot(x - w[0], y - w[1]) < w[2]) return 'w' + i; }
    return 'body';
  }, cfg.rotY || 0));
  if (!sp) return null;
  let m = sp.material;
  if (opts.burnt) m = vehTint[key + 'burnt'] || (vehTint[key + 'burnt'] = (() => { const q = m.clone(); q.color = new THREE.Color(0.17, 0.15, 0.14); q.roughness = 1; return q; })());
  else if (tint) m = vehTint[key + tint] || (vehTint[key + tint] = (() => { const q = m.clone(); q.color = new THREE.Color(1, 1, 1).lerp(new THREE.Color(tint), 0.6).multiplyScalar(1.2); return q; })());
  const S = cfg.s, oy = cfg.oy || 0;
  const mk = (g) => { const mm = new THREE.Mesh(g, m); mm.scale.setScalar(S); mm.castShadow = mm.receiveShadow = true; mm.userData.keep = true; return mm; };
  const bodyMesh = mk(sp.parts.body); bodyMesh.position.y = oy; parent.add(bodyMesh);
  const wheels = [];
  cfg.wheels.forEach((w, i) => {
    if (!sp.parts['w' + i]) return;
    const piv = new THREE.Group(); piv.position.set(w[0] * S, w[1] * S + oy, 0); piv.userData.r = w[2] * S; parent.add(piv);
    const mm = mk(sp.parts['w' + i]); mm.position.set(-w[0] * S, -w[1] * S, 0); piv.add(mm); wheels.push(piv);
  });
  let gun = null;
  if (sp.parts.gun) { // مدفع ينرفع وينزل
    gun = mk(sp.parts.gun);
    if (opts.gunPivot) { opts.gunPivot.position.set(cfg.gun[0] * S, cfg.gun[1] * S + oy, 0); gun.position.set(-cfg.gun[0] * S, -cfg.gun[1] * S, 0); opts.gunPivot.add(gun); }
    else { gun.position.y = oy; parent.add(gun); }
  }
  return { mesh: bodyMesh, wheels, gun };
}
