// جنود بعظام وحركات حقيقية (GLB rigged) — يشتغل تلقائياً لأي مجسم جندي بيه هيكل عظمي.
// الحركة عبر HumanoidRigController (Apache-2.0، من مستودع nexu-io/opengame — الرخصة بمجلد vendor).
// المجسمات بدون عظام تبقى على النظام القديم (قطع مفصلية) لحد ما تنرفع نسخها المجهزة.
import * as THREE from 'three';
import { createHumanoidRig } from './vendor/HumanoidRigController.js';

export function isRigged(scene) {
  if (!scene) return false;
  if (scene.userData.rigged === undefined) { let s = false; scene.traverse((o) => { if (o.isSkinnedMesh) s = true; }); scene.userData.rigged = s; }
  return scene.userData.rigged;
}

// أسماء الحركات تختلف من أداة لأداة (Mixamo, Tripo, Meshy, KayKit…) — نطابقها بالكلمات
const CLIP_WORDS = {
  idle: ['idle', 'stand', 'breath'],
  walk: ['walk'],
  run: ['run', 'sprint', 'jog'],
  shoot: ['shoot', 'fire', 'firing', 'ranged', 'attack', 'slash', 'punch'],
  hit: ['hit', 'hurt', 'react', 'damage', 'impact'],
  death: ['death', 'die', 'dying', 'fall', 'defeat'],
  sit: ['sit', 'crouch', 'kneel'],
  wave: ['wave', 'cheer', 'salute', 'victory'],
  throw: ['throw', 'toss', 'cast'],
};
function mapClips(rig) {
  const out = {}, names = rig.clipNames;
  for (const key in CLIP_WORDS) {
    for (const w of CLIP_WORDS[key]) { const n = names.find((c) => c.toLowerCase().includes(w)); if (n) { out[key] = n; break; } }
  }
  if (!out.walk && out.run) out.walk = out.run;
  if (!out.run && out.walk) out.run = out.walk;
  return out;
}

// مسكة السلاح على عظم اليد اليمنى — قيم افتراضية لهيكل Mixamo، وتتعدل لكل ملف من RIG_CFG
const GRIP = {
  rifle: { position: [0.02, 0.09, 0.03], rotation: [0, -Math.PI / 2, -Math.PI / 2] },
  rpg: { position: [0.02, 0.1, 0.06], rotation: [0, -Math.PI / 2, -Math.PI / 2] },
  pistol: { position: [0.01, 0.08, 0.02], rotation: [0, -Math.PI / 2, -Math.PI / 2] },
};
export const RIG_CFG = {}; // { sold0: { grip: {...}, height: 1.86, yaw: 0 }, ... }

const live = new Set();
const _p = new THREE.Vector3();

// يبني جندي بعظام بنفس واجهة الجندي القديم (root, body, legL, legR, armL, armR, head, weapon, muzzle, pose)
// حتى كل كود اللعبة يشتغل بدون تغيير — وأوامر المفاصل القديمة تتحول لاختيار حركة.
export function buildRiggedSoldier(key, scene, { weapon, muzzle, weaponKind = 'rifle', type = 'rifleman', clipSource = null }) {
  const cfg = RIG_CFG[key] || {};
  const rig = createHumanoidRig({ scene, animations: scene.userData.animations || [] }, { height: cfg.height || 1.86, name: key });
  if (!rig.hasNativeClips && clipSource) rig.retargetClipsFrom({ scene: clipSource, animations: clipSource.userData.animations || [] });
  const clips = mapClips(rig);
  const root = new THREE.Group(), body = new THREE.Group(); body.name = 'body'; root.add(body);
  rig.root.rotation.y = Math.PI / 2 + (cfg.yaw || 0); // الهيكل يواجه +Z واللعبة تمشي على +X
  body.add(rig.root);
  rig.model.traverse((o) => { if (o.isMesh) { o.castShadow = true; o.receiveShadow = true; o.userData.keep = true; } });
  // مفاصل وهمية: كود اللعبة يكتب عليها زوايا، واحنا نقراها ونختار الحركة المناسبة
  const mk = (n) => { const o = new THREE.Object3D(); o.name = n; return o; };
  const legL = mk('hipL'), legR = mk('hipR'), armL = mk('armL'), armR = mk('armR'), head = mk('head');
  const grip = cfg.grip || GRIP[weaponKind === 'rpg' ? 'rpg' : weaponKind === 'pistol' ? 'pistol' : 'rifle'];
  if (weapon) { weapon.position.set(0, 0, 0); if (!rig.attachToBone('RightHand', weapon, grip)) body.add(weapon); }
  const st = { rig, clips, sit: false, cur: null, busy: 0, dead: false, moveT: 0, lastLeg: 0 };
  const play = (name, fade = 0.18) => { const c = clips[name]; if (c && st.cur !== name) { rig.playClip(c, { fade }); st.cur = name; } };
  const m = {
    root, body, legL, legR, armL, armR, head, weapon, muzzle, height: 1.92, type, rigged: true, rig,
    pose(sit = false) { st.sit = sit; },
    // أفعال مباشرة من اللعبة: رمي، إصابة، موت
    act(name) {
      if (st.dead) return;
      const c = clips[name]; if (!c) return;
      if (name === 'shoot' && st.cur === 'shoot' && st.busy > 0.1) return; // رشاش: ما نعيد الحركة بكل طلقة
      if (name === 'death') { st.dead = true; rig.playOnce(c, { holdEnd: true, fade: 0.1 }); st.cur = 'death'; return; }
      rig.playOnce(c, { fade: 0.08, returnFade: 0.18 }); st.cur = name; st.busy = name === 'hit' ? 0.35 : 0.3;
    },
    tick(dt) {
      if (!st.dead) {
        if (st.busy > 0) st.busy -= dt;
        else {
          // ساق تتحرك = يمشي/يركض · قاعد · ملوّح · واقف
          const sw = Math.abs(legL.rotation.z - st.lastLeg) / Math.max(dt, 1e-3); st.lastLeg = legL.rotation.z;
          st.moveT = sw > 0.4 ? 0.2 : st.moveT - dt;
          if (st.sit && clips.sit) play('sit');
          else if (armR.rotation.z > 2.6 && armL.rotation.z < 2 && clips.throw) play('throw');
          else if ((armL.rotation.z > 2.4 || armR.rotation.z > 2.4) && clips.wave) play('wave');
          else if (st.moveT > 0) play(sw > 4.2 || !clips.walk ? 'run' : 'walk');
          else play('idle', 0.22);
        }
        const hb = rig.bones.Head; if (hb && head.rotation.y) hb.rotation.y += head.rotation.y * 0.6; // لفتة الراس
      }
      rig.syncTransform(0, 0, 0, rig.root.rotation.y, dt, { immediate: true });
      rig.update(dt);
    },
    telemetry: () => rig.getTelemetry(),
  };
  play('idle', 0);
  live.add(m);
  return m;
}

// يتنادى كل إطار: يحدّث الهياكل القريبة من الكاميرا بس، ويشيل اللي انحذفوا من المشهد
export function updateRigs(dt, camX, sceneRoot) {
  for (const m of live) {
    let top = m.root; while (top.parent) top = top.parent;
    if (top !== sceneRoot) { m.gone = (m.gone || 0) + dt; if (m.gone > 3) { m.rig.dispose(); live.delete(m); } continue; }
    m.gone = 0;
    if (Math.abs(m.root.getWorldPosition(_p).x - camX) > 70) continue;
    m.tick(dt);
  }
}
export const rigCount = () => live.size;
export const rigTelemetry = () => [...live].slice(0, 4).map((m) => m.telemetry());
