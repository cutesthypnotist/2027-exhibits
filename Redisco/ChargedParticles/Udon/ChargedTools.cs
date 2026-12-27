using UdonSharp;
using UnityEngine;
using VRC.SDKBase;
using VRC.SDK3.Components;

namespace Redisco.Charged
{
    [UdonBehaviourSyncMode(BehaviourSyncMode.None)]
    [DefaultExecutionOrder(-100)]
    public class ChargedTools : UdonSharpBehaviour
    {
        [Header("Simulation")]
        public Material update;
        public Material particles;
        public Transform root;
        [Header("Tools")]
        public Transform coilA;
        public Transform coilB;
        public Transform earth;
        public Transform coilAHome;
        public Transform coilBHome;
        public Transform earthHome;
        [Header("Coil Stands")]
        public Transform postA;
        public Transform footA;
        public Transform postB;
        public Transform footB;
        [Header("Flock Grid")]
        public Camera flockCamera;
        public Renderer flockPoints;
        public Material flock;
        [Header("Trails")]
        public RenderTexture[] history;
        public Material historyWrite;
        public Material trails;
        public Camera updateCamera;
        public Renderer updateQuad;
        public RenderTexture stepP;
        public RenderTexture stepV;
        public RenderTexture stepP1;
        public RenderTexture stepV1;
        bool stepBound;
        int stateCur;
        RenderBuffer[] bufs0, bufs1;
        public Material trailLook;
        public RenderTexture trailLookTex;
        public RenderTexture trailLookTexB;
        [Header("Density Grid")]
        public Camera gridCamera;
        public Renderer gridPoints;
        public Material gridDeposit;
        public Material gridPass;
        public Material gridMarch;
        public RenderTexture gridDep;
        public RenderTexture[] gridAvg;
        public RenderTexture cartB;
        public RenderTexture cartE;
        public RenderTexture occB;
        public RenderTexture occE;
        [Header("Bottle Field Lines")]
        public Material fieldTrace;
        public RenderTexture fieldTex;
        [Header("Presets")]
        public string[] presetProps;
        public float[] presetValues;
        public Material[] presetMats;
        public Renderer pointsMore;
        public Renderer flockPointsMore;
        public Renderer gridPointsMore;
        public Renderer strandsRenderer;
        public Material strands;
        public Renderer curtainsRenderer;
        public Material curtains;
        public Renderer trailsRenderer;
        public Renderer gridMarchRenderer;
        public Renderer[] lineRenderers;
        [Header("Tracers")]
        public Material tracerKeys;
        public Material tracers;
        public RenderTexture[] tracerRT;
        public Renderer tracersRenderer;
        [Header("Tests")]
        public float testDt;

        [HideInInspector] public int relayIndex;
        [HideInInspector] public int pickups;
        [HideInInspector] public int drops;
        [HideInInspector] public int uses;
        bool resetAsked;
        float resetSeen = -1f, resetFrom;
        bool resetParticles;
        int stepSeed;
        double simTime;
        int histHead;
        public RenderTexture[] historyLong;
        public Material historyLongWrite, trailsLong, trailsLongB;
        public MeshRenderer trailsLongRenderer, trailsLongRendererB;
        int longHead, longPhase = 2;
        float tickAcc;
        int[] longIds;
        int[] histIds;
        float lastDtSim = 1f / 120f;
        bool gridFresh = true;
        int gridCur;
        Vector4 gbMid, gbAx, geC, geN;
        bool[] pour = new bool[3];
        float[] owed = new float[3];
        int pourTurn, puffPtr;
        float puffTick;
        bool linesOn = true;
        int lookCur, lookFrame, lookFull;
        int presetCur = -1;
        bool trailsOn = true, strandsOn = false, curtainsOn = false, moreOn = false, gridOn = true, baseOn = false;
        float gridAvgT = 5.85f, gridBright = 2.35f, baseTrail = 0f, turnoverUntil = -1f, flockCur = -1f;
        int trainFrame;
        float trainPart;
        float trainEnd = 1f;
        int rowsFull;

        void OnEnable()
        {
            stepBound = false;
            stateCur = 0;
            resetAsked = false; resetSeen = -1f; resetFrom = Time.time + 2f;
            Restart();
            if (flockCamera != null) flockCamera.enabled = false;
            if (flockPoints != null) flockPoints.enabled = false;
        }

        void Restart()
        {
            StopPouring();
            puffPtr = 0;
            resetParticles = true;
            refill = trailsOn;
            simTime = 0.0;
            histHead = 0; longHead = 0; longPhase = 2; tickAcc = 0f;
            lookFull = 2;
            tracerFresh = true;
            gridFresh = true;
            rowsFull = 2; turnoverUntil = -1f; trainFrame = 0; trainEnd = 1f;
            if (update != null)
            {
                update.SetFloat("_PuffCount", 0f);
                update.SetFloat("_PuffHead", 0f);
                update.SetFloat("_Reset", 1f);
            }
        }

        void StopPouring()
        {
            for (int i = 0; i < 3; i++) { pour[i] = false; owed[i] = 0f; }
            puffTick = 0f;
        }

        void OnDisable()
        {
            StopPouring();
            if (update != null) update.SetFloat("_PuffCount", 0f);
            if (trailLook != null) trailLook.SetFloat("_LookFull", 1f);
        }

        void Start()
        {
            Transform[] ts = new Transform[] { coilA, coilB, earth };
            for (int i = 0; i < 3; i++)
            {
                if (ts[i] == null) continue;
                Rigidbody body = ts[i].GetComponent<Rigidbody>();
                if (body != null) { body.isKinematic = true; body.useGravity = false; }
                VRCObjectSync sync = (VRCObjectSync)ts[i].GetComponent(typeof(VRCObjectSync));
                if (sync != null && Networking.IsOwner(ts[i].gameObject)) { sync.SetKinematic(true); sync.SetGravity(false); }
            }
            if (update != null && !HasPresets())
            {
                float cnt = update.GetFloat("_Count");
                Material[] ms = new Material[] { trails, trailLook, trailsLong, trailsLongB, gridDeposit };
                for (int i = 0; i < ms.Length; i++) if (ms[i] != null) ms[i].SetFloat("_Count", cnt);
            }
        }

        bool HasPresets() { return presetProps != null && presetValues != null && presetMats != null && presetProps.Length > 0 && presetValues.Length >= presetProps.Length; }

        void ApplyPreset(int p)
        {
            int n = presetProps.Length;
            float trail = 16f, chains = 0f, tracer = 0f, grid = 1f, baseMode = 0f, look = 1f, count = update.GetFloat("_Count"), flockNew = update.GetFloat("_Flock");
            for (int k = 0; k < n; k++)
            {
                string name = presetProps[k]; float v = presetValues[p * n + k];
                if (name == "trail frames") { trail = v; continue; }
                if (name == "grid average") { gridAvgT = v; continue; }
                if (name == "grid brightness") { gridBright = v; continue; }
                if (name == "bottle lines") { bottleLines = v > 0.5f; continue; }
                if (name == "_Look") look = v;
                if (name == "_Chains") chains = v;
                if (name == "_TrStyle") tracer = v;
                if (name == "_GridOn") grid = v;
                if (name == "_BaseMode") baseMode = v;
                if (name == "_Count") count = v;
                if (name == "_Flock") flockNew = v;
                for (int i = 0; i < presetMats.Length; i++) if (presetMats[i] != null && presetMats[i].HasProperty(name)) presetMats[i].SetFloat(name, v);
            }
            if (presetCur >= 0 && flockCur != flockNew && (flockCur > 4.5f || flockNew > 4.5f)) turnoverUntil = (float)simTime + 3f;
            flockCur = flockNew;
            bool trailsWere = trailsOn, gridWas = gridOn;
            trailsOn = trail > 0.5f; strandsOn = chains > 0.5f; gridOn = grid > 0.5f || baseMode > 0.5f;
            particles.SetFloat("_TrailTime", look < 0.5f ? 0.09f : Mathf.Max(trail, 1f) * 0.09f / 16f);
            int rows = stepP == null ? 0 : Mathf.Min(stepP.height, Mathf.Max(858, Mathf.CeilToInt((342000f + (count - 1f) * 42000f) / 1517f)));
            moreOn = rows > 858;
            update.SetFloat("_RowShare", stepP == null ? 0f : (float)rows / stepP.height);
            rowsFull = 2; lookFull = 2;
            if (pointsMore != null) pointsMore.enabled = moreOn;
            curtainsOn = chains > 3.5f;
            if (strandsRenderer != null) strandsRenderer.enabled = strandsOn && !curtainsOn;
            if (curtainsRenderer != null) curtainsRenderer.enabled = curtainsOn;
            if (trailsRenderer != null) trailsRenderer.enabled = trailsOn;
            if (gridMarchRenderer != null) gridMarchRenderer.enabled = gridOn;
            tracersOn = tracer > 0.5f; tracerFresh = true;
            if (tracersRenderer != null) tracersRenderer.enabled = tracersOn;
            if (!trailsOn)
            {
                if (trailsLongRenderer != null) trailsLongRenderer.enabled = false;
                if (trailsLongRendererB != null) trailsLongRendererB.enabled = false;
            }
            if (trailsOn && !trailsWere) refill = true;
            baseTrail = trailsOn ? 0.2121f * (trail / 3f + 0.04f) : 0f;
            if (gridOn && (!gridWas || baseOn != (baseMode > 0.5f))) gridFresh = true;
            baseOn = baseMode > 0.5f;
            presetCur = p;
        }
        bool refill;
        bool tracersOn, tracerFresh = true;
        int tracerCur;
        float tracerAcc;

        void Home(Transform tool, Transform home)
        {
            VRCPickup p = (VRCPickup)tool.GetComponent(typeof(VRCPickup));
            if (p != null) p.Drop();
            if (Networking.LocalPlayer != null && !Networking.IsOwner(tool.gameObject)) Networking.SetOwner(Networking.LocalPlayer, tool.gameObject);
            tool.SetPositionAndRotation(home.position, home.rotation);
        }

        Vector3 Mir(Vector3 v) { return new Vector3(v.x, v.y, -v.z); }

        void SetStand(Transform post, Transform foot, Vector3 c)
        {
            if (post == null) return;
            float h = Mathf.Max(c.y - 0.6f, 0.05f);
            post.localPosition = new Vector3(c.x, h * 0.5f, c.z);
            post.localScale = new Vector3(0.07f, h * 0.5f, 0.07f);
            if (foot != null) foot.localPosition = new Vector3(c.x, 0.015f, c.z);
        }

        void Update()
        {
            if (HasPresets())
            {
                int want = Mathf.Clamp(Mathf.RoundToInt(particles.GetFloat("_Preset")) - 1, 0, presetValues.Length / presetProps.Length - 1);
                if (want != presetCur) ApplyPreset(want);
            }
            float flip = particles.GetFloat("_Reset") > 0.5f ? 1f : 0f;
            if (flip != resetSeen)
            {
                if (resetSeen >= 0f && Time.time > resetFrom) resetAsked = true;
                resetSeen = flip;
            }
            linesOn = particles.GetFloat("_ShowLines") > 0.5f;
            if (lineRenderers != null) for (int i = 0; i < lineRenderers.Length; i++)
            {
                bool on = linesOn && (i > 0 || bottleLines);
                if (lineRenderers[i] != null && lineRenderers[i].enabled != on) lineRenderers[i].enabled = on;
            }
            float ts = update.GetFloat("_TimeScale");
            float wall = testDt > 0f ? testDt : Time.deltaTime;
            float dtSim = Mathf.Min(Mathf.Max(wall * ts, 1f / 240f), Mathf.Max(ts, 1f) / 60f);
            float dt = dtSim / Mathf.Max(ts, 1e-6f);
            if (resetAsked)
            {
                Home(coilA, coilAHome);
                Home(coilB, coilBHome);
                Home(earth, earthHome);
                resetAsked = false;
                Restart();
            }
            Vector3 c0 = root.InverseTransformPoint(coilA.position);
            Vector3 c1 = root.InverseTransformPoint(coilB.position);
            Vector3 ec = root.InverseTransformPoint(earth.position);
            Vector3 n0 = root.InverseTransformDirection(coilA.forward).normalized;
            Vector3 n1 = root.InverseTransformDirection(coilB.forward).normalized;
            Vector3 en = root.InverseTransformDirection(earth.up).normalized;
            SetStand(postA, footA, c0);
            SetStand(postB, footB, c1);
            c0 = Mir(c0); c1 = Mir(c1); ec = Mir(ec); n0 = Mir(n0); n1 = Mir(n1); en = Mir(en);
            update.SetVector("_C0", new Vector4(c0.x, c0.y, c0.z, 0f));
            update.SetVector("_C1", new Vector4(c1.x, c1.y, c1.z, 0f));
            update.SetVector("_N0", new Vector4(n0.x, n0.y, n0.z, 0f));
            update.SetVector("_N1", new Vector4(n1.x, n1.y, n1.z, 0f));
            update.SetVector("_EC", new Vector4(ec.x, ec.y, ec.z, 0f));
            update.SetVector("_EN", new Vector4(en.x, en.y, en.z, 0f));
            if (particles != null)
            {
                particles.SetVector("_EC", new Vector4(ec.x, ec.y, ec.z, 0f));
                particles.SetVector("_C0", new Vector4(c0.x, c0.y, c0.z, 0f));
                particles.SetVector("_C1", new Vector4(c1.x, c1.y, c1.z, 0f));
                particles.SetVector("_EN", new Vector4(en.x, en.y, en.z, 0f));
            }
            update.SetFloat("_Dt", dt);
            update.SetFloat("_SimT", (float)simTime);
            update.SetFloat("_Turnover", (float)simTime < turnoverUntil ? 1f : 0f);
            if (strandsOn)
            {
                int whole = Mathf.FloorToInt(trainEnd);
                float d = dtSim * 120f, near = Mathf.Round(d);
                if (near > 0.5f && Mathf.Abs(d - near) < 0.001f) d = near;
                trainFrame = (trainFrame + whole) % 16000000;
                trainPart = trainEnd - whole; trainEnd = trainPart + d;
            }
            update.SetFloat("_ChainFrame", (float)trainFrame); update.SetFloat("_ChainFrac", trainPart); update.SetFloat("_ChainEnd", trainEnd);
            Material strandMat = curtainsOn ? curtains : strands;
            if (strandsOn && strandMat != null)
            {
                strandMat.SetFloat("_ChainFrame", (float)trainFrame); strandMat.SetFloat("_ChainEnd", trainEnd); strandMat.SetFloat("_StepDt", 1f / 120f);
                strandMat.SetVector("_EC", new Vector4(ec.x, ec.y, ec.z, 0f)); strandMat.SetVector("_EN", new Vector4(en.x, en.y, en.z, 0f));
                strandMat.SetVector("_C0", new Vector4(c0.x, c0.y, c0.z, 0f)); strandMat.SetVector("_C1", new Vector4(c1.x, c1.y, c1.z, 0f));
            }
            simTime += dtSim;
            {
                float seedT = update.GetFloat("_SeedT"); bool sheets = update.GetFloat("_Caustic") > 0.5f, whole = update.GetFloat("_Flock") > 4.5f && (sheets || update.GetFloat("_SeedShare") > 0.999f);
                Vector4 fade = particles.GetVector("_SeedFade"); double turns = simTime / seedT;
                seedFade = new Vector4((float)(turns - System.Math.Floor(turns)), !whole ? 0f : (sheets ? -seedT : seedT), fade.z, fade.w);
            }
            lastDtSim = dtSim;
            if (historyWrite != null)
            {
                historyWrite.SetVector("_C0", new Vector4(c0.x, c0.y, c0.z, 0f)); historyWrite.SetVector("_C1", new Vector4(c1.x, c1.y, c1.z, 0f));
                historyWrite.SetVector("_N0", new Vector4(n0.x, n0.y, n0.z, 0f)); historyWrite.SetVector("_N1", new Vector4(n1.x, n1.y, n1.z, 0f));
                historyWrite.SetVector("_EC", new Vector4(ec.x, ec.y, ec.z, 0f)); historyWrite.SetVector("_EN", new Vector4(en.x, en.y, en.z, 0f));
                historyWrite.SetFloat("_I", update.GetFloat("_I")); historyWrite.SetFloat("_DipoleStrength", update.GetFloat("_DipoleStrength"));
            }
            Vector3 gmid = 0.5f * (c0 + c1), bax = (c1 - c0).normalized;
            gbMid = new Vector4(gmid.x, gmid.y, gmid.z, 0f); gbAx = new Vector4(bax.x, bax.y, bax.z, 0f);
            geC = new Vector4(ec.x, ec.y, ec.z, 0f); geN = new Vector4(en.x, en.y, en.z, 0f);
            GridFrame(particles); GridFrame(trails); GridFrame(strands);
            if (linesOn && fieldTrace != null && fieldTex != null)
            {
                fieldTrace.SetVector("_C0", new Vector4(c0.x, c0.y, c0.z, 0f)); fieldTrace.SetVector("_C1", new Vector4(c1.x, c1.y, c1.z, 0f));
                fieldTrace.SetVector("_N0", new Vector4(n0.x, n0.y, n0.z, 0f)); fieldTrace.SetVector("_N1", new Vector4(n1.x, n1.y, n1.z, 0f));
                fieldTrace.SetVector("_EC", geC); fieldTrace.SetVector("_EN", geN);
                fieldTrace.SetFloat("_I", update.GetFloat("_I")); fieldTrace.SetFloat("_DipoleStrength", update.GetFloat("_DipoleStrength"));
                VRCGraphics.Blit(NewestP(), fieldTex, fieldTrace, 0);
            }
            if (gridMarch != null)
            {
                GridFrame(gridMarch);
                gridMarch.SetVector("_C0", new Vector4(c0.x, c0.y, c0.z, 0f)); gridMarch.SetVector("_C1", new Vector4(c1.x, c1.y, c1.z, 0f));
                gridMarch.SetVector("_N0", new Vector4(n0.x, n0.y, n0.z, 0f)); gridMarch.SetVector("_N1", new Vector4(n1.x, n1.y, n1.z, 0f));
            }
            float fl = update.GetFloat("_Flock");
            bool readsFlock = (fl > 1.5f && Mathf.Abs(fl - 5f) > 0.5f && fl < 6.5f) || update.GetFloat("_Disperse") + update.GetFloat("_Center") > 0f;
            if (readsFlock && flockCamera != null && flockPoints != null && flock != null)
            {
                flock.SetVector("_C0", new Vector4(c0.x, c0.y, c0.z, 0f));
                flock.SetVector("_C1", new Vector4(c1.x, c1.y, c1.z, 0f));
                flock.SetVector("_N0", new Vector4(n0.x, n0.y, n0.z, 0f));
                flock.SetVector("_N1", new Vector4(n1.x, n1.y, n1.z, 0f));
                flock.SetVector("_EC", new Vector4(ec.x, ec.y, ec.z, 0f));
                flock.SetVector("_EN", new Vector4(en.x, en.y, en.z, 0f));
                flock.SetFloat("_I", update.GetFloat("_I"));
                flock.SetFloat("_DipoleStrength", update.GetFloat("_DipoleStrength"));
                flock.SetTexture("_State", particles.GetTexture("_State"));
                if (Split()) BindState(flock, stateCur == 0 ? stepP : stepP1, stateCur == 0 ? stepV : stepV1);
                flockCamera.enabled = false;
                flockPoints.enabled = true;
                if (moreOn && flockPointsMore != null) flockPointsMore.enabled = true;
                flockCamera.Render();
                flockPoints.enabled = false;
                if (flockPointsMore != null) flockPointsMore.enabled = false;
            }
            stepSeed = stepSeed % 16000000 + 1;
            update.SetFloat("_Seed", (float)stepSeed);
            update.SetFloat("_Reset", resetParticles ? 1f : 0f);
            resetParticles = false;
            Pour(c0, c1, n0, n1, ec, en, dtSim);
            if (Split() && updateCamera != null && updateQuad != null)
            {
                if (bufs0 == null)
                {
                    bufs0 = new RenderBuffer[2]; bufs0[0] = stepP.colorBuffer; bufs0[1] = stepV.colorBuffer;
                    bufs1 = new RenderBuffer[2]; bufs1[0] = stepP1.colorBuffer; bufs1[1] = stepV1.colorBuffer;
                }
                RenderTexture inP = stateCur == 0 ? stepP : stepP1, inV = stateCur == 0 ? stepV : stepV1;
                RenderTexture outP = stateCur == 0 ? stepP1 : stepP, outV = stateCur == 0 ? stepV1 : stepV;
                updateCamera.SetTargetBuffers(stateCur == 0 ? bufs1 : bufs0, outP.depthBuffer);
                BindState(update, inP, inV);
                update.SetVector("_CustomRenderTextureInfo", new Vector4(2f * inP.width, (float)inP.height, 1f, 0f));
                float rowShare = update.GetFloat("_RowShare");
                if (rowsFull > 0) { rowsFull--; update.SetFloat("_RowShare", 0f); }
                updateCamera.enabled = false;
                updateQuad.enabled = true;
                updateCamera.Render();
                updateQuad.enabled = false;
                update.SetFloat("_RowShare", rowShare);
                stateCur = 1 - stateCur;
                BindState(strands, outP, outV); BindState(curtains, outP, outV);
                BindState(particles, outP, outV); BindState(trails, outP, outV); BindState(trailsLong, outP, outV); BindState(trailsLongB, outP, outV);
                BindState(gridDeposit, outP, outV); BindState(trailLook, outP, outV); BindState(historyWrite, outP, outV);
            }
            else if (updateCamera != null && updateQuad != null && stepP != null && stepV != null)
            {
                if (!stepBound)
                {
                    RenderBuffer[] bufs = new RenderBuffer[2];
                    bufs[0] = stepP.colorBuffer; bufs[1] = stepV.colorBuffer;
                    updateCamera.SetTargetBuffers(bufs, stepP.depthBuffer);
                    stepBound = true;
                }
                Texture st = particles.GetTexture("_State");
                update.SetTexture("_SelfTexture2D", st);
                update.SetVector("_CustomRenderTextureInfo", new Vector4((float)st.width, (float)st.height, 1f, 0f));
                updateCamera.enabled = false;
                updateQuad.enabled = true;
                updateCamera.Render();
                updateQuad.enabled = false;
            }
        }

        Vector4 seedFade;
        bool bottleLines = true;
        bool Split() { return stepP1 != null && stepV1 != null && stepP != null && stepV != null; }

        Texture NewestP() { return Split() ? (Texture)(stateCur == 0 ? stepP : stepP1) : particles.GetTexture("_State"); }

        void BindState(Material m, RenderTexture pt, RenderTexture vt)
        {
            if (m == null) return;
            m.SetTexture("_StateP", pt); m.SetTexture("_StateV", vt); m.SetFloat("_StateSplit", 1f); m.SetVector("_SeedFade", seedFade);
        }

        void Tracers()
        {
            if (!tracersOn || tracerKeys == null || tracers == null || tracerRT == null || tracerRT.Length < 2 || !Split()) return;
            BindState(tracerKeys, stateCur == 0 ? stepP : stepP1, stateCur == 0 ? stepV : stepV1);
            Vector4 c0 = update.GetVector("_C0"), c1 = update.GetVector("_C1"), ec = update.GetVector("_EC"), en = update.GetVector("_EN");
            tracerKeys.SetVector("_C0", c0); tracerKeys.SetVector("_C1", c1); tracerKeys.SetVector("_EC", ec); tracerKeys.SetVector("_EN", en);
            tracers.SetVector("_C0", c0); tracers.SetVector("_C1", c1); tracers.SetVector("_EC", ec); tracers.SetVector("_EN", en);
            tracerKeys.SetVector("_N0", update.GetVector("_N0")); tracerKeys.SetVector("_N1", update.GetVector("_N1"));
            tracerKeys.SetFloat("_I", update.GetFloat("_I")); tracerKeys.SetFloat("_DipoleStrength", update.GetFloat("_DipoleStrength"));
            tracerAcc += lastDtSim;
            bool shift = tracerAcc >= 0.008f || tracerFresh;
            if (shift) tracerAcc = 0f;
            tracerKeys.SetFloat("_Shift", shift ? 1f : 0f); tracerKeys.SetFloat("_StepDt", lastDtSim); tracerKeys.SetFloat("_TrClear", tracerFresh ? 1f : 0f);
            tracerFresh = false;
            tracerKeys.SetTexture("_Prev", tracerRT[tracerCur]);
            VRCGraphics.Blit(tracerRT[tracerCur], tracerRT[1 - tracerCur], tracerKeys, 0);
            tracerCur = 1 - tracerCur;
            tracers.SetTexture("_Keys", tracerRT[tracerCur]);
            tracers.SetFloat("_Bright", particles.GetFloat("_Gain"));
        }

        void Pour(Vector3 c0, Vector3 c1, Vector3 n0, Vector3 n1, Vector3 ec, Vector3 en, float dtSim)
        {
            float ticks = dtSim * 120f, near = Mathf.Round(ticks);
            if (near > 0.5f && Mathf.Abs(ticks - near) < 0.001f) ticks = near;
            puffTick += ticks;
            int whole = Mathf.FloorToInt(puffTick + 0.000001f), batch = (int)(update.GetFloat("_PuffBurst") * 0.05f), from = -1, count = 0;
            puffTick = Mathf.Max(0f, puffTick - whole);
            for (int i = 0; i < 3; i++)
            {
                if (pour[i]) owed[i] += strandsOn ? batch * whole : batch * ticks;
                else if (owed[i] < 1f) owed[i] = 0f;
            }
            for (int i = 1; i <= 3 && from < 0; i++) if (owed[(pourTurn + i) % 3] > 0.999f) from = (pourTurn + i) % 3;
            int pool = update.GetFloat("_Layout") > 0.5f ? 300000 : 23536;
            if (from >= 0) count = Mathf.Min(Mathf.FloorToInt(owed[from] + 0.001f), strandsOn ? batch * whole : pool);
            update.SetFloat("_PuffCount", (float)count);
            if (count <= 0) return;
            owed[from] = Mathf.Max(0f, owed[from] - count);
            pourTurn = from;
            Vector3 mid = 0.5f * (c0 + c1), at;
            if (from == 2)
            {
                Vector3 side = mid - ec; side -= en * Vector3.Dot(side, en);
                if (side.magnitude < 0.001f) side = Vector3.Cross(en, Mathf.Abs(en.x) < 0.9f ? Vector3.right : Vector3.up);
                at = ec + side.normalized * (2.75f * 0.42f);
            }
            else
            {
                Vector3 c = from == 0 ? c0 : c1, n = from == 0 ? n0 : n1;
                at = c + n * (Vector3.Dot(mid - c, n) < 0f ? -0.3f : 0.3f);
            }
            update.SetFloat("_PuffHead", (float)puffPtr);
            update.SetFloat("_PuffType", from == 2 ? 1f : 0f);
            update.SetFloat("_PuffLead", puffTick + whole - 1f);
            update.SetFloat("_PuffTicks", ticks);
            update.SetVector("_PuffPos", new Vector4(at.x, at.y, at.z, 0f));
            puffPtr = (puffPtr + count) % pool;
        }

        void LateUpdate()
        {
            Tracers();
            if (history == null || history.Length == 0 || historyWrite == null || trails == null || particles == null) return;
            Texture state = NewestP();
            if (!trailsOn)
            {
                if (gridMarch != null) gridMarch.SetFloat("_Bright", gridBright * particles.GetFloat("_Gain"));
                if (gridOn) UpdateGrid(state);
                return;
            }
            if (refill)
            {
                refill = false; tickAcc = 0f;
                for (int k = 0; k < history.Length; k++) VRCGraphics.Blit(state, history[k], historyWrite, 0);
                if (historyLong != null && historyLongWrite != null)
                {
                    for (int k = 12; k <= 16; k++) historyLongWrite.SetTexture("_H" + k.ToString(), history[k]);
                    for (int k = 0; k < historyLong.Length; k++) VRCGraphics.Blit(state, historyLong[k], historyLongWrite, 0);
                }
            }
            if (histIds == null || histIds.Length != history.Length)
            {
                histIds = new int[history.Length];
                for (int k = 0; k < history.Length; k++) histIds[k] = VRCShader.PropertyToID("_H" + k.ToString());
            }
            tickAcc += lastDtSim;
            int ticks = Mathf.FloorToInt(tickAcc * 120f + 0.002f);
            tickAcc = Mathf.Max(tickAcc - ticks / 120f, 0f);
            for (int t = ticks - 1; t >= 0; t--)
            {
                float back = tickAcc + t / 120f;
                historyWrite.SetFloat("_Back", back * 120f > 0.004f ? back : 0f);
                histHead = (histHead + 1) % history.Length;
                VRCGraphics.Blit(state, history[histHead], historyWrite, 0);
                LongTick(state);
            }
            float phase = tickAcc * 120f > 0.004f ? tickAcc * 120f : 0f;
            trails.SetTexture("_State", state); trails.SetFloat("_HistPhase", phase);
            if (trailsLong != null) trailsLong.SetFloat("_HistPhase", phase);
            if (trailsLongB != null) trailsLongB.SetFloat("_HistPhase", phase);
            for (int k = 0; k < history.Length; k++) trails.SetTexture(histIds[k], history[(histHead + history.Length - k) % history.Length]);
            float gain = particles.GetFloat("_Gain");
            trails.SetFloat("_Bright", gain);
            float fadeAge = Mathf.Clamp(16f * particles.GetFloat("_TrailTime") / 0.09f, 1f, 64f);
            trails.SetFloat("_FadeAge", fadeAge);
            LongTrails(state, fadeAge, gain);
            if (gridMarch != null) gridMarch.SetFloat("_Bright", gridBright * gain);
            trails.SetVector("_EC", particles.GetVector("_EC"));
            trails.SetVector("_EN", particles.GetVector("_EN"));
            trails.SetVector("_C0", particles.GetVector("_C0"));
            trails.SetVector("_C1", particles.GetVector("_C1"));
            if (gridOn) UpdateGrid(state);
            if (trailLook != null && trailLookTex != null)
            {
                trailLook.SetVector("_EC", particles.GetVector("_EC")); trailLook.SetVector("_EN", particles.GetVector("_EN"));
                trailLook.SetVector("_C0", particles.GetVector("_C0")); trailLook.SetVector("_C1", particles.GetVector("_C1"));
                GridFrame(trailLook);
                if (gridAvg != null && gridAvg.Length == 2) trailLook.SetTexture("_GridTex", gridAvg[gridCur]);
                trailLook.SetFloat("_HistPhase", phase); trailLook.SetFloat("_HistN", (float)ticks); trailLook.SetFloat("_PrevOn", Split() ? 1f : 0f);
                if (Split()) trailLook.SetTexture("_StatePrevP", stateCur == 0 ? stepP1 : stepP);
                for (int k = 0; k < history.Length; k++) trailLook.SetTexture(histIds[k], history[(histHead + history.Length - k) % history.Length]);
                RenderTexture lookDst = trailLookTex;
                if (trailLookTexB != null)
                {
                    trailLook.SetTexture("_LookPrev", lookCur == 0 ? trailLookTexB : trailLookTex);
                    lookDst = lookCur == 0 ? trailLookTex : trailLookTexB;
                    lookCur = 1 - lookCur;
                    lookFrame = (lookFrame + 1) % 840;
                    trailLook.SetFloat("_LookFrame", (float)lookFrame);
                    trailLook.SetFloat("_LookFull", lookFull > 0 ? 1f : 0f);
                    if (lookFull > 0) lookFull--;
                }
                else trailLook.SetFloat("_LookFull", 1f);
                VRCGraphics.Blit(state, lookDst, trailLook, 0);
                trails.SetTexture("_TrailLook", lookDst);
                if (trailsLong != null) trailsLong.SetTexture("_TrailLook", lookDst);
                if (trailsLongB != null) trailsLongB.SetTexture("_TrailLook", lookDst);
            }
        }

        void LongTick(Texture state)
        {
            if (trailsLong == null || historyLong == null || historyLong.Length == 0 || historyLongWrite == null) return;
            longPhase++;
            if (longPhase >= 2)
            {
                for (int k = 12; k <= 16; k++) historyLongWrite.SetTexture(histIds[k], history[(histHead + history.Length - k) % history.Length]);
                longHead = (longHead + 1) % historyLong.Length; VRCGraphics.Blit(state, historyLong[longHead], historyLongWrite, 0); longPhase = 0;
            }
        }

        void LongTrails(Texture state, float fadeAge, float gain)
        {
            if (trailsLong == null || historyLong == null || historyLong.Length == 0 || historyLongWrite == null) return;
            if (longIds == null || longIds.Length != historyLong.Length)
            {
                longIds = new int[historyLong.Length];
                for (int k = 0; k < historyLong.Length; k++) longIds[k] = VRCShader.PropertyToID("_L" + k.ToString());
            }
            bool on = fadeAge > 16.5f;
            float K = Mathf.Max(4f, Mathf.Ceil((fadeAge - 16f) / 6f));
            float pickA = Mathf.Min(1f, 8f / K), pickB = Mathf.Max(0f, 8f / K - 1f);
            if (trailsLongRenderer != null) trailsLongRenderer.enabled = on;
            if (trailsLongRendererB != null) trailsLongRendererB.enabled = on && pickB > 0f && trailsLongB != null;
            if (!on) return;
            LongMat(trailsLong, state, fadeAge, gain, K, pickA);
            if (trailsLongB != null && pickB > 0f) LongMat(trailsLongB, state, fadeAge, gain, K, pickB);
        }

        void LongMat(Material m, Texture state, float fadeAge, float gain, float K, float pick)
        {
            for (int k = 0; k < historyLong.Length; k++) m.SetTexture(longIds[k], historyLong[(longHead + historyLong.Length - k) % historyLong.Length]);
            m.SetTexture("_H16", history[(histHead + history.Length - 16) % history.Length]);
            m.SetTexture("_State", state); m.SetTexture("_TrailLook", trails.GetTexture("_TrailLook"));
            m.SetFloat("_LongPhase", (float)longPhase);
            m.SetFloat("_FadeAge", fadeAge);
            m.SetFloat("_LongK", K);
            m.SetFloat("_LongPick", pick);
            m.SetFloat("_Bright", gain);
            m.SetVector("_EC", particles.GetVector("_EC")); m.SetVector("_EN", particles.GetVector("_EN"));
            m.SetVector("_C0", particles.GetVector("_C0")); m.SetVector("_C1", particles.GetVector("_C1"));
        }

        void GridFrame(Material m)
        {
            if (m == null) return;
            m.SetVector("_GbMid", gbMid); m.SetVector("_GbAx", gbAx); m.SetVector("_GeC", geC); m.SetVector("_GeN", geN);
        }

        void UpdateGrid(Texture state)
        {
            if (gridCamera == null || gridPoints == null || gridDeposit == null || gridPass == null || gridDep == null || gridAvg == null || gridAvg.Length < 2) return;
            GridFrame(gridDeposit); GridFrame(gridPass);
            gridDeposit.SetTexture("_State", state);
            gridDeposit.SetFloat("_DepFrame", (float)(Time.frameCount % 840));
            gridDeposit.SetFloat("_BaseTrail", baseTrail * lastDtSim);
            gridDeposit.SetVector("_EC", geC); gridDeposit.SetVector("_EN", geN);
            gridDeposit.SetVector("_C0", particles.GetVector("_C0")); gridDeposit.SetVector("_C1", particles.GetVector("_C1"));
            gridCamera.enabled = false;
            gridPoints.enabled = true;
            if (moreOn && gridPointsMore != null) gridPointsMore.enabled = true;
            gridCamera.Render();
            gridPoints.enabled = false;
            if (gridPointsMore != null) gridPointsMore.enabled = false;
            gridPass.SetFloat("_A", gridFresh ? 1f : 1f - Mathf.Exp(-lastDtSim / gridAvgT));
            gridFresh = false;
            gridPass.SetTexture("_Prev", gridAvg[gridCur]); gridPass.SetTexture("_Dep", gridDep);
            VRCGraphics.Blit(gridDep, gridAvg[1 - gridCur], gridPass, 0);
            gridCur = 1 - gridCur;
            gridPass.SetTexture("_GridTex", gridAvg[gridCur]);
            if (baseOn && gridMarch != null) gridMarch.SetTexture("_GridTex", gridAvg[gridCur]);
            particles.SetTexture("_GridTex", gridAvg[gridCur]);
            if (strands != null) strands.SetTexture("_GridTex", gridAvg[gridCur]);
            gridPass.SetFloat("_Sys", 0f); gridPass.SetVector("_CN", new Vector4(48f, 48f, 64f, 0f));
            VRCGraphics.Blit(gridDep, cartB, gridPass, 1);
            gridPass.SetTexture("_CartTex", cartB); VRCGraphics.Blit(gridDep, occB, gridPass, 2);
            gridPass.SetFloat("_Sys", 1f); gridPass.SetVector("_CN", new Vector4(64f, 64f, 64f, 0f));
            VRCGraphics.Blit(gridDep, cartE, gridPass, 1);
            gridPass.SetTexture("_CartTex", cartE); VRCGraphics.Blit(gridDep, occE, gridPass, 2);
        }

        public void RelayPickup() { pickups++; }

        public void RelayDrop()
        {
            drops++;
            if (relayIndex < 3) pour[relayIndex] = false;
        }

        public void RelayUse()
        {
            uses++;
            if (relayIndex > 2) return;
            pour[relayIndex] = true;
            owed[relayIndex] += update.GetFloat("_PuffBurst");
        }

        public void RelayUseUp() { if (relayIndex < 3) pour[relayIndex] = false; }

    }
}
