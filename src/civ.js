// الناس المدنيين بالشوارع والريف (مجسمات مكتبة IBRA): يمشون على الرصيف، يحيّون الجيش العراقي من تمر الدبابة،
// ومن يقترب العدو أو يصير ضرب يهربون بعيد عن الخطر. ما ينضربون — هم ناسنا اللي ندافع عنهم.
import { buildCivilianGLB } from './models_hd.js';

const KEYS = ['civ_abujasim', 'civ_noor', 'civ_murtadha', 'civ_saif', 'civ_hero'];
const lerp = (a, b, k) => a + (b - a) * k;

export class Civilians {
  constructor(scene) { this.scene = scene; this.list = []; this.timer = 0; this.on = false; }
  // يتنادى بعد بناء كل مرحلة
  setup(world, enabled) {
    this.clear(); this.world = world;
    const b = world.biome && world.biome.id;
    this.on = enabled && (world.street || b === 'countryside' || b === 'palms' || b === 'city' || b === 'ruins');
    this.max = world.street ? 7 : 4;
    this.timer = 0;
  }
  clear() { for (const c of this.list) this.scene.remove(c.m.root); this.list = []; }
  spawn(x) {
    const key = KEYS[Math.floor(Math.random() * KEYS.length)];
    const m = buildCivilianGLB(key, key === 'civ_noor' ? 1.64 : 1.72 + Math.random() * 0.08);
    if (!m) return;
    const W = this.world;
    // الرصيف القريب من الكاميرا بالشارع (البيوت لاصگة بالرصيف الثاني)، وبالريف على طرفين الطريق
    const z = W.street ? 3.2 + Math.random() * 1.1 : (Math.random() < 0.5 ? 3.4 + Math.random() * 1.5 : -5.5 - Math.random() * 2.5);
    if (W.inRiver && W.inRiver(x)) return;
    if (W.water && W.groundY(x, z) < W.waterY + 0.3) return;
    const c = { m, x, z, dir: Math.random() < 0.5 ? -1 : 1, speed: 1.0 + Math.random() * 0.5, phase: Math.random() * 6, state: 'walk', t: 0, waved: false };
    m.root.position.set(x, W.groundY(x, z), z);
    this.scene.add(m.root); this.list.push(c);
  }
  // danger(x) => أقرب خطر { x, d } أو null · tank = { x, vehicle }
  update(dt, camX, tank, danger) {
    if (!this.on) return;
    const W = this.world;
    this.timer -= dt;
    if (this.timer <= 0 && this.list.length < this.max) {
      this.timer = 1.2 + Math.random() * 2.5;
      const side = Math.random() < 0.75 ? 1 : -1; // أغلبهم گدام الدبابة
      const x = camX + side * (38 + Math.random() * 30);
      if (!danger(x) || Math.random() < 0.2) this.spawn(x);
    }
    for (let i = this.list.length - 1; i >= 0; i--) {
      const c = this.list[i], m = c.m; c.t += dt;
      const dz = danger(c.x);
      if (dz && c.state !== 'flee') { c.state = 'flee'; c.dir = Math.sign(c.x - dz.x) || 1; c.speed = 4.2 + Math.random() * 1.2; }
      const near = tank && Math.abs(tank.x - c.x) < 9 && tank.vehicle === 'tank';
      if (c.state === 'walk' && near && !c.waved && !dz) { c.state = 'wave'; c.t = 0; c.waved = true; }
      if (c.state === 'wave' && (c.t > 2.4 || dz)) { c.state = dz ? 'flee' : 'walk'; if (dz) { c.dir = Math.sign(c.x - dz.x) || 1; c.speed = 4.5; } }
      if (c.state === 'flee' && !dz && c.t > 6) { c.state = 'walk'; c.speed = 1.2; c.t = 0; }
      let v = c.state === 'wave' ? 0 : c.speed * c.dir;
      // ما يعبرون من خلال الدبابة
      if (tank && Math.abs(tank.x - (c.x + v * dt)) < 4.2 && Math.abs(c.z) < 3 ) v = 0;
      c.x += v * dt;
      const run = c.state === 'flee', moving = Math.abs(v) > 0.05;
      c.phase += dt * (run ? 11 : 6.2) * (moving ? 1 : 0);
      const s = Math.sin(c.phase), amp = run ? 0.75 : 0.42;
      m.hipL.rotation.z = moving ? s * amp : lerp(m.hipL.rotation.z, 0, dt * 8);
      m.hipR.rotation.z = moving ? -s * amp : lerp(m.hipR.rotation.z, 0, dt * 8);
      m.kneeL.rotation.z = moving ? -Math.max(0, -s) * amp * 1.4 - 0.05 : 0;
      m.kneeR.rotation.z = moving ? -Math.max(0, s) * amp * 1.4 - 0.05 : 0;
      if (c.state === 'wave') {
        // يحيّي الجيش: يلتفت للدبابة ويرفع إيده
        m.root.rotation.y = lerp(m.root.rotation.y, Math.sign(tank.x - c.x) > 0 ? -0.5 : Math.PI + 0.5, dt * 6);
        m.armR.rotation.z = lerp(m.armR.rotation.z, 2.75 + Math.sin(c.t * 11) * 0.28, dt * 10);
        m.armL.rotation.z = lerp(m.armL.rotation.z, 0.1, dt * 8);
      } else {
        m.root.rotation.y = c.dir > 0 ? 0 : Math.PI;
        // يركض وإيده تتحرك بقوة، أو يمشي هادي
        m.armR.rotation.z = (run ? 0.35 : 0.1) - s * (run ? 0.9 : 0.35);
        m.armL.rotation.z = (run ? 0.35 : 0.1) + s * (run ? 0.9 : 0.35);
      }
      if (m.body) m.body.position.y = moving ? Math.abs(Math.cos(c.phase)) * (run ? 0.07 : 0.03) : 0;
      m.root.position.set(c.x, W.groundY(c.x, c.z), c.z);
      if (Math.abs(c.x - camX) > 85) { this.scene.remove(m.root); this.list.splice(i, 1); }
    }
  }
}
