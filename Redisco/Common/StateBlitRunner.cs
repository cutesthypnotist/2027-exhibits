using UdonSharp;
using UnityEngine;
using VRC.SDKBase;

namespace Redisco.ParticleQuick
{
    [UdonBehaviourSyncMode(BehaviourSyncMode.None)]
    public class StateBlitRunner : UdonSharpBehaviour
    {
        [Header("States")]
        public RenderTexture[] bufA;
        public RenderTexture[] bufB;
        public Material[] update;
        public Material[] init;
        public Texture[] initTexture;
        public int[] count;
        public float[] period;
        [Header("State Material Slots")]
        public Material[] readers;
        public string[] readerProps;
        public int[] readerState;
        public Texture blank;

        int[] cur;
        float[] acc;
        int[] readerIds;
        int idSelf, idInfo;
        bool ready;

        void Start()
        {
            int n = bufA.Length;
            cur = new int[n]; acc = new float[n];
            idSelf = VRCShader.PropertyToID("_SelfTexture2D"); idInfo = VRCShader.PropertyToID("_CustomRenderTextureInfo");
            readerIds = new int[readers.Length];
            for (int r = 0; r < readers.Length; r++) readerIds[r] = VRCShader.PropertyToID(readerProps[r]);
            for (int s = 0; s < n; s++)
            {
                if (init[s] != null) VRCGraphics.Blit(blank, bufA[s], init[s], 0);
                else if (initTexture[s] != null) VRCGraphics.Blit(initTexture[s], bufA[s]);
                Bind(s);
            }
            ready = true;
        }

        void Bind(int s)
        {
            RenderTexture now = cur[s] == 0 ? bufA[s] : bufB[s];
            for (int r = 0; r < readers.Length; r++) if (readerState[r] == s) readers[r].SetTexture(readerIds[r], now);
        }

        void Update()
        {
            if (!ready) return;
            for (int s = 0; s < bufA.Length; s++)
            {
                if (period[s] > 0f)
                {
                    acc[s] += Time.deltaTime;
                    if (acc[s] < period[s]) continue;
                    acc[s] %= period[s];
                }
                Material m = update[s];
                m.SetVector(idInfo, new Vector4(bufA[s].width, bufA[s].height, 1f, 0f));
                for (int k = 0; k < count[s]; k++)
                {
                    RenderTexture src = cur[s] == 0 ? bufA[s] : bufB[s], dst = cur[s] == 0 ? bufB[s] : bufA[s];
                    m.SetTexture(idSelf, src);
                    VRCGraphics.Blit(src, dst, m, 0);
                    cur[s] ^= 1;
                }
                Bind(s);
            }
        }
    }
}
