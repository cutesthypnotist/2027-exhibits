Shader "Redisco/Charged/TrailLook"
{
    Properties
    {
        _Count ("Particle Count (x 42,000)", Float) = 23.8095
        _GbAx ("Bottle Axis", Vector) = (1, 0, 0, 0)
        _GbMid ("Bottle Center", Vector) = (-1.8, 1.05, 0, 0)
        _GeC ("Earth Grid Center", Vector) = (3.3, 1.15, 0, 0)
        _GeN ("Earth Grid Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _TrailShareSet ("Trail Share (0 for automatic)", Float) = 0
        _MainTex ("Particle State", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 6
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        _EarthIn ("Earth Inner Brightness", Float) = 0.25
        _EarthOut ("Earth Outer Brightness", Float) = 1.25
        _Liou ("Spawn Edge Taper", Float) = 1
        [ToggleUI] _GridOn ("Density Grid", Float) = 1
        _GridFloor ("Min Particle Light", Float) = 0.3
        [ToggleUI] _Outer ("Outer Grid", Float) = 0
        [ToggleUI] _CarrierOff ("Use All Particles", Float) = 0
        _GridTex ("Density Grid Texture", 2D) = "black" {}
        _GridHandT ("Grid Threshold (particles per cell)", Float) = 0
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 1
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 0
        _RedWide ("Red Halo", Float) = 0
        _AurAfter ("Afterglow", Float) = 0
        _AurAfterK ("Afterglow Time Scale", Float) = 0.1
        [Enum(Off, 0, Aurora, 1, With Belt, 2, With Belt and Bottle, 3)] _SheetOn ("Aurora Sheet", Float) = 0
        _SheetDen ("Sheet Density", 2D) = "black" {}
        _Oval ("Auroral Oval", Float) = 0
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        _GlowTop ("Aurora Top (km)", Float) = 300
        _Stria ("Ray Striation", Float) = 0
        _StriaN ("Striation Count", Float) = 120
        _StriaM ("Striation Depth", Float) = 0.8
        _ShareTex ("Field Texture", 2D) = "black" {}
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _LookPrev ("Previous Trail Look", 2D) = "black" {}
        _LookEvery ("Update Interval (frames)", Float) = 4
        _LookFrame ("Frame Index", Float) = 0
        _LookFull ("Update All Rows", Float) = 1
        _HistPhase ("Newest Sample Age (1/120 s)", Float) = 0
        _HistN ("New Sample Count", Float) = 1
        _StatePrevP ("Previous Positions", 2D) = "black" {}
        _PrevOn ("Use Previous Positions", Float) = 0
        _H0 ("History 0", 2D) = "black" {}
        _H1 ("History 1", 2D) = "black" {}   _H2 ("History 2", 2D) = "black" {}   _H3 ("History 3", 2D) = "black" {}   _H4 ("History 4", 2D) = "black" {}
        _H5 ("History 5", 2D) = "black" {}   _H6 ("History 6", 2D) = "black" {}   _H7 ("History 7", 2D) = "black" {}   _H8 ("History 8", 2D) = "black" {}
        _H9 ("History 9", 2D) = "black" {}   _H10 ("History 10", 2D) = "black" {} _H11 ("History 11", 2D) = "black" {} _H12 ("History 12", 2D) = "black" {}
        _H13 ("History 13", 2D) = "black" {} _H14 ("History 14", 2D) = "black" {} _H15 ("History 15", 2D) = "black" {} _H16 ("History 16", 2D) = "black" {}
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            Name "TrailLook"
            CGPROGRAM
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedLook.cginc"
            #include "ChargedGrid.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 5.0
            Texture2D<float4> _MainTex;
            Texture2D<float4> _H0, _H1, _H2, _H3, _H4, _H5, _H6, _H7, _H8, _H9, _H10, _H11, _H12, _H13, _H14, _H15, _H16;
            Texture2D<float4> _LookPrev, _StatePrevP;
            float _LookEvery, _LookFrame, _LookFull, _HistPhase, _HistN, _PrevOn;

            float CHHalfUp(float a)
            {
                uint hb = f32tof16(a);
                float h = f16tof32(hb);
                return h < a ? f16tof32(hb + 1u) : h;
            }

            float4 HistAt(Texture2D<float4> t, int3 c)
            {
                float4 r = t.Load(c);
                float3 o = r.w < 0.5 ? float3(-1.8, 1.05, 0.0) : float3(3.3, 1.15, 0.0);
                return r.x > 500.0 ? r : float4(r.xyz + o, r.w);
            }

            float4 frag(v2f_img i) : SV_Target
            {
                uint2 px = (uint2)i.pos.xy;
                int3 c = int3(px, 0);
                float4 P = CHLoadP(_MainTex, int2(px));
                float4 V = CHLoadV(_MainTex, int2(px));
                if (!(P.x < 500.0 && dot(P.xyz, P.xyz) < 1e6)) return float4(0.0, 0.0, 0.0, 0.0);
                uint id = px.y * CHRowN() + px.x;
                if (!CHCarrier(id)) return float4(0.0, 0.0, 0.0, 0.0);
                float3 rgb = float3(0.0, 0.0, 0.0);
                float tk = 1.0;
                [branch] if (V.w <= 0.0)
                {
                    float keep = GridKeep(P.xyz);
                    rgb = CHColorOf(P.w, id, -V.w, P.xyz) * CHEarthGlow(P.w, P.xyz) * keep * CHEdgeWeight(P.xyz, P.w, -V.w - 0.001, id);
                    tk = _GridOn > 0.5 ? GridThinKeep(id, keep) : 1.0;
                }
                float3 prev = P.xyz;
                bool go = true;
                float reach = 0.0, m = 0.0;
                uint ev = (uint)max(_LookEvery, 1.0), nt = (uint)(_HistN + 0.5);
                bool walk = _LookFull > 0.5 || ev <= 1u || nt > 2u || (((px.y >> 3) + (uint)_LookFrame) & (ev - 1u)) == 0u;
                [branch] if (_HistPhase > 0.0)
                {
                    float4 B = HistAt(_H0, c);
                    go = B.x < 500.0 && abs(B.w - P.w) < 0.5 && length(B.xyz - prev) <= 0.25;
                    if (go) { reach = length(B.xyz - P.xyz); prev = B.xyz; }
                }
                [branch] if (!walk)
                {
                    float la = abs(_LookPrev.Load(c).a), mo = floor(la / 8.0), ro = la - 8.0 * mo, hs = 0.0;
                    #define NEW_LINK(T, N) [branch] if (go && nt >= N) { float4 B = HistAt(T, c); go = B.x < 500.0 && abs(B.w - P.w) < 0.5 && length(B.xyz - prev) <= 0.25; \
                        if (go) { reach = max(reach, length(B.xyz - P.xyz)); prev = B.xyz; m += 1.0; hs = length(abs(B.xyz - (B.w < 0.5 ? float3(-1.8, 1.05, 0.0) : float3(3.3, 1.15, 0.0)))); } }
                    NEW_LINK(_H1, 1u) NEW_LINK(_H2, 2u)
                    if (go)
                    {
                        float hstep = _PrevOn > 0.5 ? length(_StatePrevP.Load(c).xyz - P.xyz) : reach + hs * (1.0 / 512.0);
                        if (mo > 0.5) reach = max(reach, min(4.0, ro + hstep));
                        m = min(mo + float(nt), 16.0);
                    }
                    go = m > 15.5;
                }
                else
                {
                    #define REACH_STEP(T) { float4 B = HistAt(T, c); go = go && B.x < 500.0 && abs(B.w - P.w) < 0.5 && length(B.xyz - prev) <= 0.25; \
                        if (go) { reach = max(reach, length(B.xyz - P.xyz)); prev = B.xyz; m += 1.0; } }
                    REACH_STEP(_H1) REACH_STEP(_H2) REACH_STEP(_H3) REACH_STEP(_H4) REACH_STEP(_H5) REACH_STEP(_H6) REACH_STEP(_H7) REACH_STEP(_H8)
                    REACH_STEP(_H9) REACH_STEP(_H10) REACH_STEP(_H11) REACH_STEP(_H12) REACH_STEP(_H13) REACH_STEP(_H14) REACH_STEP(_H15) REACH_STEP(_H16)
                }
                float a = reach + 8.0 * m;
                return float4(rgb * (tk / CHCarrierShare()), go ? CHHalfUp(a) : -CHHalfUp(a + 0.001));
            }
            ENDCG
        }
    }
}
