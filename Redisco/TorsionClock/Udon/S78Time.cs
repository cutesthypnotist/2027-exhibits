using UdonSharp;
using UnityEngine;

namespace Redisco.Clock
{
    [UdonBehaviourSyncMode(BehaviourSyncMode.None)]
    public class S78Time : UdonSharpBehaviour
    {
        public Material panel;
        public Renderer[] parts;
        int whole;
        float fraction, shown = -1f;
        MaterialPropertyBlock block;

        void Start() { block = new MaterialPropertyBlock(); Give(1f / 60f); }

        void Update()
        {
            float speed = Mathf.Clamp(panel.GetFloat("_TimeSpeed"), 0f, 6f), rate = Mathf.Max(speed, 1f / 60f);
            if (speed < 1f / 60f && (whole != 0 || fraction > 0f)) ToRealTime();
            float add = (rate * 60f - 1f) * Time.deltaTime;
            if (add <= 0f && rate == shown) return;
            fraction += Mathf.Max(add, 0f);
            int carry = Mathf.FloorToInt(fraction);
            fraction -= carry;
            whole = (whole + carry) % 43200;
            Give(rate);
        }

        void ToRealTime() { whole = 0; fraction = 0f; shown = -1f; }

        void Give(float rate)
        {
            shown = rate;
            Vector4 v = new Vector4(whole, fraction, rate, 0f);
            foreach (Renderer r in parts) { r.GetPropertyBlock(block); block.SetVector("_ClockOffset", v); r.SetPropertyBlock(block); }
        }
    }
}
