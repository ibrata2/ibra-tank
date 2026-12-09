// شظايا بفيزياء Jolt حقيقية (JoltPhysics.js — MIT): تتدحرج على الأرض، تصطدم ببعضها، وتستقر بشكل واقعي.
// يشتغل على الحاسبة فقط؛ إذا ما اشتغل لأي سبب، FX يرجع للشظايا القديمة تلقائياً.
import initJolt from 'jolt-physics/wasm-compat';

const L_STATIC = 0, L_MOVING = 1;
const SEG = 1.0;          // طول قطعة الأرض
const SPAN = 90;          // عدد قطع الأرض حول الكاميرا
const GROUND_HALF_Z = 40; // عرض الأرض بالعمق

export class JoltDebris {
  static async create() {
    const Jolt = await initJolt();
    return new JoltDebris(Jolt);
  }

  constructor(J) {
    this.J = J;
    const settings = new J.JoltSettings();
    const pair = new J.ObjectLayerPairFilterTable(2);
    pair.EnableCollision(L_STATIC, L_MOVING);
    pair.EnableCollision(L_MOVING, L_MOVING);
    const bpStatic = new J.BroadPhaseLayer(0), bpMoving = new J.BroadPhaseLayer(1);
    const bp = new J.BroadPhaseLayerInterfaceTable(2, 2);
    bp.MapObjectToBroadPhaseLayer(L_STATIC, bpStatic);
    bp.MapObjectToBroadPhaseLayer(L_MOVING, bpMoving);
    settings.mObjectLayerPairFilter = pair;
    settings.mBroadPhaseLayerInterface = bp;
    settings.mObjectVsBroadPhaseLayerFilter = new J.ObjectVsBroadPhaseLayerFilterTable(bp, 2, pair, 2);
    this.jolt = new J.JoltInterface(settings);
    J.destroy(settings);
    this.ps = this.jolt.GetPhysicsSystem();
    this.ps.SetGravity(new J.Vec3(0, -22, 0)); // نفس جاذبية اللعبة القديمة حتى الإحساس ما يتغير
    this.bi = this.ps.GetBodyInterface();
    this.tmpV = new J.Vec3(0, 0, 0);
    this.tmpR = new J.RVec3(0, 0, 0);
    this.tmpQ = new J.Quat(0, 0, 0, 1);
    // الأرض: قطع رفيعة مايلة حسب التضاريس، تتحرك ويه الكاميرا
    const gshape = new J.BoxShape(new J.Vec3(SEG * 0.5 + 0.02, 0.5, GROUND_HALF_Z), 0.02, null);
    this.ground = [];
    for (let i = 0; i < SPAN; i++) {
      const cs = new J.BodyCreationSettings(gshape, new J.RVec3(i * SEG, -50, 0), new J.Quat(0, 0, 0, 1), J.EMotionType_Static, L_STATIC);
      cs.mFriction = 0.85; cs.mRestitution = 0.15;
      const b = this.bi.CreateBody(cs); J.destroy(cs);
      this.bi.AddBody(b.GetID(), J.EActivation_DontActivate);
      this.ground.push({ id: b.GetID(), x: NaN });
    }
    this.pieces = [];
  }

  /** يرتب قطع الأرض حول x الكاميرا حسب دالة الارتفاع */
  syncGround(cx, groundAt) {
    const J = this.J;
    const x0 = Math.floor(cx / SEG) * SEG - (SPAN / 2) * SEG;
    for (let i = 0; i < SPAN; i++) {
      const xa = x0 + i * SEG;
      const slot = ((Math.round(xa / SEG) % SPAN) + SPAN) % SPAN;
      const g = this.ground[slot];
      if (g.x === xa) continue;
      g.x = xa;
      const ya = groundAt(xa), yb = groundAt(xa + SEG);
      const ang = Math.atan2(yb - ya, SEG);
      const mx = xa + SEG * 0.5, my = (ya + yb) * 0.5;
      // مركز الصندوق تحت السطح بنص سمكه، باتجاه عمودي على الميلان
      this.tmpR.Set(mx + Math.sin(ang) * 0.5, my - Math.cos(ang) * 0.5, 0);
      this.tmpQ.Set(0, 0, Math.sin(ang / 2), Math.cos(ang / 2));
      this.bi.SetPositionAndRotation(g.id, this.tmpR, this.tmpQ, J.EActivation_DontActivate);
    }
  }

  /** قطعة شظية جديدة؛ m = Mesh من three.js (scale يحدد الحجم) */
  spawn(m, base, vx, vy, vz, wx, wy, wz) {
    const J = this.J;
    const hx = Math.max(0.03, base.x * m.scale.x * 0.5), hy = Math.max(0.03, base.y * m.scale.y * 0.5), hz = Math.max(0.03, base.z * m.scale.z * 0.5);
    const shape = new J.BoxShape(new J.Vec3(hx, hy, hz), Math.min(0.02, hx * 0.3, hy * 0.3, hz * 0.3), null);
    const q = m.quaternion;
    const cs = new J.BodyCreationSettings(shape, new J.RVec3(m.position.x, m.position.y, m.position.z), new J.Quat(q.x, q.y, q.z, q.w), J.EMotionType_Dynamic, L_MOVING);
    cs.mFriction = 0.7; cs.mRestitution = 0.25; cs.mLinearDamping = 0.05; cs.mAngularDamping = 0.15;
    const b = this.bi.CreateBody(cs); J.destroy(cs);
    const id = b.GetID();
    this.bi.AddBody(id, J.EActivation_Activate);
    this.tmpV.Set(vx, vy, vz); this.bi.SetLinearVelocity(id, this.tmpV);
    this.tmpV.Set(wx, wy, wz); this.bi.SetAngularVelocity(id, this.tmpV);
    return { id, body: b };
  }

  remove(h) {
    if (!h) return;
    this.bi.RemoveBody(h.id);
    this.bi.DestroyBody(h.id);
  }

  step(dt) {
    dt = Math.min(dt, 1 / 20);
    this.jolt.Step(dt, dt > 1 / 55 ? 2 : 1);
  }

  /** ينقل مكان ودوران الجسم للمجسم */
  read(h, m) {
    const p = h.body.GetPosition(), r = h.body.GetRotation();
    m.position.set(p.GetX(), p.GetY(), p.GetZ());
    m.quaternion.set(r.GetX(), r.GetY(), r.GetZ(), r.GetW());
    return h.body.IsActive();
  }
}
