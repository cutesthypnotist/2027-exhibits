using UdonSharp;
using UnityEngine;
using VRC.SDKBase;
using VRC.SDK3.Components;

namespace Redisco.WindField
{
    [UdonBehaviourSyncMode(BehaviourSyncMode.None)]
    public class WindFieldUdon : UdonSharpBehaviour
    {
        public Material coreMat;
        public Material stateMat;
        public Transform root;
        public Transform handle;
        public Transform home;
        public bool anchorAtBase;
        public float limit = 0.9f;
        public Vector4[] kv;
        public Vector4[] sg;
        public Vector4[] mp;
        public float testDt;

        [HideInInspector] public Vector2 baseXZ;
        [HideInInspector] public int ticks;
        [HideInInspector] public int uses;
        [HideInInspector] public int pickups;
        float simT;

        void Start()
        {
            stateMat.SetVectorArray("_Kv", kv);
            stateMat.SetVectorArray("_Sg", sg);
            stateMat.SetVectorArray("_Mp", mp);
            Rigidbody body = handle.GetComponent<Rigidbody>();
            if (body != null) { body.isKinematic = true; body.useGravity = false; }
            VRCObjectSync sync = (VRCObjectSync)handle.GetComponent(typeof(VRCObjectSync));
            if (sync != null && Networking.IsOwner(handle.gameObject)) { sync.SetKinematic(true); sync.SetGravity(false); }
        }

        public void RelayPickup() { pickups++; }
        public void RelayDrop() { }
        public void RelayUse()
        {
            uses++;
            VRCPickup p = (VRCPickup)handle.GetComponent(typeof(VRCPickup));
            if (p != null) p.Drop();
            handle.position = home.position;
            handle.rotation = home.rotation;
        }

        void Update()
        {
            float dt = testDt > 0f ? testDt : Mathf.Min(Time.deltaTime, 1f / 30f);
            simT += dt;
            if (simT > 1000f) simT -= 1000f;
            Vector3 lp = root.InverseTransformPoint(handle.position);
            Vector2 b = new Vector2(lp.x, lp.z);
            float m = b.magnitude;
            if (m > limit) b = b * (limit / m);
            baseXZ = b;
            Vector2 a = anchorAtBase ? b : new Vector2(-0.12f + 0.28f * b.x, 0.06f + 0.28f * b.y);
            coreMat.SetVector("_BaseXZ", new Vector4(b.x, b.y, 0f, 0f));
            coreMat.SetVector("_AnchorXZ", new Vector4(a.x, a.y, 0f, 0f));
            coreMat.SetFloat("_Dt", dt);
            coreMat.SetFloat("_SimTime", simT);
            stateMat.SetFloat("_Dt", dt);
            stateMat.SetFloat("_SimTime", simT);
            stateMat.SetFloat("_FrameI", (float)Random.Range(0, 16777216));
            ticks++;
        }
    }
}
