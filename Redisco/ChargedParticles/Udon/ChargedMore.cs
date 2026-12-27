using UdonSharp;
using UnityEngine;
using VRC.SDKBase;

namespace Redisco.Charged
{
    [UdonBehaviourSyncMode(BehaviourSyncMode.None)]
    [DefaultExecutionOrder(-90)]
    public class ChargedMore : UdonSharpBehaviour
    {
        [Header("Per-Frame Values")]
        public Material update;
        public Material particles;
        [Header("Field Share")]
        public Material share;
        public RenderTexture shareTex;
        public Material[] shareReaders;
        [Header("Orbit Keys")]
        public Material keyWrite;
        public RenderTexture[] keys;
        public Material trailsKeys;
        public Renderer trailsKeysRenderer;
        [Header("Aurora Sheet")]
        public Material sheet;
        public RenderTexture[] sheetW, sheetP;
        public RenderTexture sheetTab;
        public Material[] sheetReaders;
        [Header("Aurora Plate")]
        public Material plateDeposit;
        public Camera plateCamera;
        public Renderer platePoints, platePointsMore;
        public Material plate;
        public RenderTexture plateDep, chemDep, plateNorm;
        public RenderTexture[] plateTex, chemTex;
        public Material volume;
        public Renderer volumeRenderer;
        [Header("Helices")]
        public Material countDeposit;
        public Camera countCamera;
        public Renderer countPoints, countPointsMore;
        public Material count;
        public RenderTexture countDep, pickTex;
        public RenderTexture[] countTex;
        public Material paths, helix;
        public Renderer pathsRenderer, helixRenderer;
        [Header("Cross-Section")]
        public Material puncture;
        public Camera punctureCamera;
        public Renderer puncturePoints, puncturePointsMore;
        public Material section;
        public RenderTexture punctureTex, panelTex;
        public Material panel;
        public Renderer panelRenderer;
        public RenderTexture[] stepP, stepV;
        [Header("Renderers")]
        public Material halo;
        public Renderer haloRenderer, haloMoreRenderer;
        public Material rays;
        public Renderer raysRenderer, raysMoreRenderer;
        public Material caustic;
        public Renderer causticRenderer;

        bool shareOn, keysOn, keysHalf, fresh = true, sheetFresh = true;
        int sheetCur, sheetPCur, sheetWarm, plateMode, plateCur;
        bool plateFresh = true, helixOn, countFresh = true, sectionOn, sectionFresh = true;
        Vector3 secC, secN;
        int countCur, countFrame;
        int keyHead;
        float keyAcc;

        void OnEnable() { Restart(); }

        void Restart() { fresh = true; sheetFresh = true; plateFresh = true; countFresh = true; countFrame = 0; sectionFresh = true; }

        void OnDisable() { Free(); FreePlate(); FreeCount(); FreeSection(); }

        void FreeSection()
        {
            if (punctureTex != null) punctureTex.Release();
            if (panelTex != null) panelTex.Release();
            sectionFresh = true;
        }

        void FreeCount()
        {
            if (countTex != null) for (int i = 0; i < countTex.Length; i++) if (countTex[i] != null) countTex[i].Release();
            if (countDep != null) countDep.Release();
            if (pickTex != null) pickTex.Release();
            countFresh = true; countFrame = 0;
        }

        void FreePlate()
        {
            if (plateTex != null) for (int i = 0; i < plateTex.Length; i++) if (plateTex[i] != null) plateTex[i].Release();
            if (chemTex != null) for (int i = 0; i < chemTex.Length; i++) if (chemTex[i] != null) chemTex[i].Release();
            if (plateDep != null) plateDep.Release();
            if (chemDep != null) chemDep.Release();
            plateFresh = true;
        }

        void Free()
        {
            if (keys == null) return;
            for (int i = 0; i < keys.Length; i++) if (keys[i] != null) keys[i].Release();
            fresh = true;
        }

        void State(Material m)
        {
            m.SetTexture("_StateP", particles.GetTexture("_StateP")); m.SetTexture("_StateV", particles.GetTexture("_StateV")); m.SetFloat("_StateSplit", 1f); m.SetVector("_SeedFade", particles.GetVector("_SeedFade"));
        }

        void Poses(Material m)
        {
            m.SetVector("_C0", update.GetVector("_C0")); m.SetVector("_C1", update.GetVector("_C1"));
            m.SetVector("_N0", update.GetVector("_N0")); m.SetVector("_N1", update.GetVector("_N1"));
            m.SetVector("_EC", update.GetVector("_EC")); m.SetVector("_EN", update.GetVector("_EN"));
            m.SetFloat("_I", update.GetFloat("_I")); m.SetFloat("_DipoleStrength", update.GetFloat("_DipoleStrength"));
        }

        void Update()
        {
            if (share == null || update == null || particles == null) return;
            Texture p = particles.GetTexture("_StateP");
            if (p == null || particles.GetFloat("_StateSplit") < 0.5f) return;
            if (update.GetFloat("_Reset") > 0.5f) Restart();
            bool keysWere = keysOn;
            keysOn = share.GetFloat("_KeysOn") > 0.5f && keyWrite != null && trailsKeys != null && keys != null && keys.Length == 8;
            shareOn = (keysOn || share.GetFloat("_ShareOn") > 0.5f) && shareTex != null;
            bool helixWas = helixOn;
            helixOn = keysOn && share.GetFloat("_HelixOn") > 0.5f && count != null && countCamera != null && paths != null && helix != null;
            if (trailsKeysRenderer != null) trailsKeysRenderer.enabled = keysOn && !helixOn;
            if (pathsRenderer != null) pathsRenderer.enabled = helixOn;
            if (helixRenderer != null) helixRenderer.enabled = helixOn;
            if (helixWas && !helixOn) FreeCount();
            if (keysWere && !keysOn) Free();
            if (shareOn)
            {
                State(share); Poses(share);
                VRCGraphics.Blit(p, shareTex, share, 0);
                for (int i = 0; i < shareReaders.Length; i++) if (shareReaders[i] != null) shareReaders[i].SetTexture("_ShareTex", shareTex);
            }
            if (keysOn) Keys(p);
            float dt = update.GetFloat("_Dt") * update.GetFloat("_TimeScale"), bright = particles.GetFloat("_Gain");
            bool more = update.GetFloat("_Count") > 24f;
            if (share.GetFloat("_SheetOn") > 0.5f && sheet != null) Sheet(dt); else sheetFresh = true;
            Plate(p, dt, more);
            if (helixOn) Helices(p, dt, more);
            bool sectionWas = sectionOn;
            sectionOn = share.GetFloat("_SectionOn") > 0.5f && puncture != null && punctureCamera != null && section != null && panel != null && stepP != null && stepP.Length == 2;
            if (panelRenderer != null) panelRenderer.enabled = sectionOn;
            if (sectionWas && !sectionOn) FreeSection();
            if (sectionOn) Section(p, dt, more);
            bool haloOn = share.GetFloat("_RedWide") > 0.5f && halo != null, raysOn = share.GetFloat("_RaysOn") > 0.5f && rays != null, causticOn = share.GetFloat("_Caustic") > 0.5f && caustic != null;
            if (haloRenderer != null) haloRenderer.enabled = haloOn;
            if (haloMoreRenderer != null) haloMoreRenderer.enabled = haloOn && more;
            if (raysRenderer != null) raysRenderer.enabled = raysOn;
            if (raysMoreRenderer != null) raysMoreRenderer.enabled = raysOn && more;
            if (causticRenderer != null) causticRenderer.enabled = causticOn;
            if (haloOn) { State(halo); Poses(halo); halo.SetFloat("_Bright", bright); }
            if (raysOn) { State(rays); Poses(rays); rays.SetFloat("_Bright", bright); }
            if (causticOn) { State(caustic); Poses(caustic); caustic.SetFloat("_Bright", bright); }
        }

        void Sheet(float dt)
        {
            Texture any = sheetP[0];
            if (sheetFresh)
            {
                sheetFresh = false; sheetWarm = 10; sheetCur = 0; sheetPCur = 0;
                VRCGraphics.Blit(any, sheetW[0], sheet, 0);
                sheet.SetFloat("_Init", 1f);
            }
            sheet.SetFloat("_DtS", dt);
            sheet.SetTexture("_W", sheetW[sheetCur]);
            int n = sheetWarm > 0 ? 100 : 20;
            if (sheetWarm > 0) sheetWarm--;
            for (int i = 0; i < n; i++)
            {
                VRCGraphics.Blit(sheetP[sheetPCur], sheetP[1 - sheetPCur], sheet, 1);
                sheetPCur = 1 - sheetPCur;
                if (i == 0) sheet.SetFloat("_Init", 0f);
            }
            sheet.SetTexture("_P", sheetP[sheetPCur]);
            VRCGraphics.Blit(sheetP[sheetPCur], sheetW[1 - sheetCur], sheet, 2);
            sheetCur = 1 - sheetCur;
            sheet.SetFloat("_SimT", update.GetFloat("_SimT") + dt);
            sheet.SetFloat("_TabSeed", update.GetFloat("_Seed"));
            VRCGraphics.Blit(sheetW[sheetCur], sheetTab, sheet, 3);
            update.SetTexture("_SheetTab", sheetTab);
            for (int i = 0; i < sheetReaders.Length; i++) if (sheetReaders[i] != null) sheetReaders[i].SetTexture("_SheetDen", sheetW[sheetCur]);
        }

        void Plate(Texture p, float dt, bool more)
        {
            int mode = plate == null || plateCamera == null || volume == null ? 0 : Mathf.RoundToInt(share.GetFloat("_Plate"));
            if (mode != plateMode) { if (plateMode > 1) FreePlate(); plateMode = mode; plateFresh = true; }
            bool on = mode > 1, chem = mode > 2;
            if (volumeRenderer != null) volumeRenderer.enabled = on;
            if (!on) return;
            RenderTexture dep = chem ? chemDep : plateDep;
            RenderTexture[] t = chem ? chemTex : plateTex;
            State(plateDeposit); Poses(plateDeposit);
            plateDeposit.SetVector("_DepSize", new Vector4(dep.width, dep.height, 0f, 0f));
            plateCamera.targetTexture = dep;
            platePoints.enabled = true;
            if (platePointsMore != null) platePointsMore.enabled = more;
            plateCamera.Render();
            platePoints.enabled = false;
            if (platePointsMore != null) platePointsMore.enabled = false;
            if (plateFresh) VRCGraphics.Blit(dep, plateNorm, plate, 0);
            plate.SetTexture("_PlateNorm", plateNorm); plate.SetTexture("_Dep", dep);
            plate.SetFloat("_DtS", dt); plate.SetFloat("_Fresh", plateFresh ? 1f : 0f);
            plateFresh = false;
            VRCGraphics.Blit(t[plateCur], t[1 - plateCur], plate, chem ? 2 : 1);
            plateCur = 1 - plateCur;
            volume.SetTexture(chem ? "_ChemTex" : "_PlateTex", t[plateCur]); volume.SetTexture("_PlateNorm", plateNorm);
            volume.SetVector("_EC", update.GetVector("_EC")); volume.SetVector("_EN", update.GetVector("_EN"));
        }

        void Helices(Texture p, float dt, bool more)
        {
            State(countDeposit); Poses(countDeposit); Grids(countDeposit);
            countDeposit.SetFloat("_DepFrame", countFrame); countFrame = (countFrame + 1) % 840;
            countPoints.enabled = true;
            if (countPointsMore != null) countPointsMore.enabled = more;
            countCamera.Render();
            countPoints.enabled = false;
            if (countPointsMore != null) countPointsMore.enabled = false;
            State(count); Grids(count); count.SetTexture("_ShareTex", shareTex); count.SetTexture("_Dep", countDep);
            count.SetFloat("_AvgA", countFresh ? 1f : 1f - Mathf.Exp(-dt / Mathf.Max(count.GetFloat("_CountTau"), 1e-4f)));
            countFresh = false;
            VRCGraphics.Blit(countTex[countCur], countTex[1 - countCur], count, 0);
            countCur = 1 - countCur;
            count.SetTexture("_CountTex", countTex[countCur]);
            VRCGraphics.Blit(p, pickTex, count, 1);
            float n = update.GetFloat("_Count");
            BindKeys(paths); paths.SetTexture("_PickTex", pickTex); paths.SetFloat("_Count", n);
            BindKeys(helix); helix.SetTexture("_PickTex", pickTex); helix.SetFloat("_Count", n);
        }

        void Section(Texture p, float dt, bool more)
        {
            Vector4 a = update.GetVector("_C0"), b = update.GetVector("_EC");
            Vector3 c0 = new Vector3(a.x, a.y, a.z), ec = new Vector3(b.x, b.y, b.z), span = ec - c0, c = 0.5f * (c0 + ec);
            Vector3 e1 = span.magnitude > 1e-4f ? span.normalized : Vector3.right, n = Vector3.Cross(e1, Vector3.up);
            n = n.magnitude > 1e-3f ? n.normalized : Vector3.forward;
            Vector3 e2 = Vector3.Cross(n, e1);
            float view = 0.5f * span.magnitude + 1.7f;
            if ((c - secC).magnitude > 5e-4f || (n - secN).magnitude > 5e-4f) { sectionFresh = true; secC = c; secN = n; }
            Plane(puncture, c, n, e1, e2, view); Plane(section, c, n, e1, e2, view);
            section.SetFloat("_FadeK", Mathf.Exp(-dt / Mathf.Max(section.GetFloat("_PunctTau"), 1e-3f)));
            VRCGraphics.Blit(p, punctureTex, section, sectionFresh ? 2 : 0);
            sectionFresh = false;
            if (dt > 0f)
            {
                int last = p == (Texture)stepP[0] ? 1 : 0;
                State(puncture); Poses(puncture); puncture.SetTexture("_PrevP", stepP[last]); puncture.SetTexture("_PrevV", stepV[last]); puncture.SetFloat("_DtS", dt);
                puncturePoints.enabled = true;
                if (puncturePointsMore != null) puncturePointsMore.enabled = more;
                punctureCamera.Render();
                puncturePoints.enabled = false;
                if (puncturePointsMore != null) puncturePointsMore.enabled = false;
            }
            Poses(section); section.SetTexture("_Punct", punctureTex);
            VRCGraphics.Blit(punctureTex, panelTex, section, 1);
            Grids(panel);
        }

        void Plane(Material m, Vector3 c, Vector3 n, Vector3 e1, Vector3 e2, float view)
        {
            m.SetVector("_SC", new Vector4(c.x, c.y, c.z, 0f)); m.SetVector("_SN", new Vector4(n.x, n.y, n.z, 0f));
            m.SetVector("_SE1", new Vector4(e1.x, e1.y, e1.z, 0f)); m.SetVector("_SE2", new Vector4(e2.x, e2.y, e2.z, 0f)); m.SetFloat("_SView", view);
        }

        void Grids(Material m)
        {
            Vector4 a = update.GetVector("_C0"), b = update.GetVector("_C1");
            Vector3 ax = new Vector3(b.x - a.x, b.y - a.y, b.z - a.z); ax = ax.magnitude > 1e-4f ? ax.normalized : Vector3.right;
            m.SetVector("_GbMid", new Vector4(0.5f * (a.x + b.x), 0.5f * (a.y + b.y), 0.5f * (a.z + b.z), 0f)); m.SetVector("_GbAx", new Vector4(ax.x, ax.y, ax.z, 0f));
            m.SetVector("_GeC", update.GetVector("_EC")); m.SetVector("_GeN", update.GetVector("_EN"));
        }

        void Keys(Texture p)
        {
            State(keyWrite); keyWrite.SetTexture("_ShareTex", shareTex);
            float count = update.GetFloat("_Count"); keyWrite.SetFloat("_Count", count); trailsKeys.SetFloat("_Count", count);
            bool half = 42000f * count > 1302000f;
            if (half != keysHalf) { keysHalf = half; fresh = true; }
            keyAcc += update.GetFloat("_Dt") * update.GetFloat("_TimeScale") * 120f;
            if (fresh)
            {
                fresh = false; keyAcc = 0.5f; keyHead = 0;
                keyWrite.SetFloat("_Back", 0f);
                for (int i = 0; i < 8; i++) VRCGraphics.Blit(p, keys[i], keyWrite, 0);
            }
            else if (keyAcc >= 8.5f)
            {
                keyAcc -= 8f; keyHead = (keyHead + 1) % 8;
                keyWrite.SetFloat("_Back", keyAcc / 120f);
                VRCGraphics.Blit(p, keys[keyHead], keyWrite, 0);
            }
            BindKeys(trailsKeys);
        }

        void BindKeys(Material m)
        {
            State(m); Poses(m);
            for (int i = 0; i < 8; i++) m.SetTexture("_K" + (i + 1).ToString(), keys[(keyHead + 8 - i) % 8]);
            m.SetFloat("_KeyPhase", keyAcc);
            m.SetTexture("_ShareTex", shareTex);
            m.SetFloat("_Bright", particles.GetFloat("_Gain"));
        }
    }
}
