Shader "Redisco/Charged/Paths"
{
    Properties
    {
        [ToggleUI] _LineWide ("Full Line Brightness", Float) = 0
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _State ("Particle State", 2D) = "black" {}
        _K1 ("Key 1", 2D) = "black" {}   _K2 ("Key 2", 2D) = "black" {}   _K3 ("Key 3", 2D) = "black" {}   _K4 ("Key 4", 2D) = "black" {}
        _K5 ("Key 5", 2D) = "black" {}   _K6 ("Key 6", 2D) = "black" {}   _K7 ("Key 7", 2D) = "black" {}   _K8 ("Key 8", 2D) = "black" {}
        _KeyPhase ("Newest Key Age (1/120 s)", Float) = 1
        _KeyLen ("Trail Length (frames)", Float) = 60
        _PickTex ("Trail Type Texture", 2D) = "black" {}
        _ShareTex ("Field Texture", 2D) = "black" {}
        _Count ("Particle Count (x 42,000)", Float) = 23.8095
        [ToggleUI] _CarrierOff ("Use All Particles", Float) = 0
        _TrailShareSet ("Trail Share (0 for automatic)", Float) = 0
        _PathShare ("Path Share", Float) = 1
        [Enum(RGB, 14, RGBA, 15)] _CMask ("Color Mask", Float) = 14
        _TrGain ("Trail Brightness", Float) = 0.30
        _Bright ("Brightness", Float) = 1
        _NearD ("Near Thinning Distance", Float) = 4
        _NearLod ("Near Thinning", Float) = 1
        _EarthIn ("Earth Inner Brightness", Float) = 0.3
        _EarthOut ("Earth Outer Brightness", Float) = 1.8
        _Liou ("Spawn Edge Taper", Float) = 1
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 0
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 0
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 7
        _GlowTop ("Aurora Top (km)", Float) = 300
        _Stria ("Ray Striation", Float) = 0
        _StriaN ("Striation Count", Float) = 120
        _StriaM ("Striation Depth", Float) = 0.8
        _Oval ("Auroral Oval", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        [Enum(Off, 0, On, 1, With Proton Aurora, 2)] _Aurora ("Aurora", Float) = 1
        _AurGain ("Aurora Brightness", Float) = 0.35
        _RedWide ("Red Halo", Float) = 0
        [Enum(Off, 0, Aurora, 1, With Belt, 2, With Belt and Bottle, 3)] _SheetOn ("Aurora Sheet", Float) = 0
        _SheetDen ("Sheet Density", 2D) = "black" {}
    }
    CGINCLUDE
    #include "UnityCG.cginc"
    #include "ChargedCommon.cginc"
    #include "ChargedKeys.cginc"
    #include "ChargedLook.cginc"
    #include "ChargedNear.cginc"
    #include "ChargedPickTex.cginc"
    #define PATH_SHORT 16.0
    Texture2D<float4> _State;
    float _TrGain, _Bright, _KeyLen, _PathShare;
    float PathShare() { return saturate(_PathShare / CHCarrierShare()); }
    struct g2f { float4 pos : SV_POSITION; float3 col : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO };
    void EmitC(inout LineStream<g2f> stream, float4 c, float3 col)
    {
        g2f o;
        UNITY_INITIALIZE_OUTPUT(g2f, o);
        UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
        o.pos = c; o.col = col;
        stream.Append(o);
    }
    float3 Light(float3 p, uint id, float typ, float sinPitch, float age, float gain)
    {
        float u = saturate(age / max(_KeyLen, 1.0));
        return CHColorOf(typ, id, sinPitch, p) * ((1.0 - u) * (1.0 - u) * gain) * CHEarthGlow(typ, p) * CHEdgeWeight(p, typ, sinPitch - 0.001, id);
    }
    bool PathOn(uint slot, float len, float3 eye)
    {
        uint id = CHKeyId(slot), k = 0u; bool on = false;
        [branch] if (CHKeyCarrier(id)) k = CHPickOf(id);
        [branch] if (k > 0u && k < 254u)
        {
            int2 c = int2(id % CHRowN(), id / CHRowN()); float3 p = CHLoadP(_State, c).xyz;
            on = float(CHPcg(id ^ 668265263u) >> 8u) * (1.0 / 16777216.0) < PathShare() && CHLineOn(id) && CHNearKeep(id, p, eye, 1.0) > 0.0 && CHSphereInView(p, length(CHLoadV(_State, c).xyz) * len / 120.0 + float(k) * 0.02 + 0.03);
        }
        return on;
    }
    void Path(uint slot, float a, float b, float gain, bool from0, inout LineStream<g2f> stream)
    {
        uint id = CHKeyId(slot), i = 0u;
        int3 cs = int3(id % CHRowN(), id / CHRowN(), 0), ck = int3(slot % CHRowN(), slot / CHRowN(), 0);
        float4 P = CHLoadP(_State, cs.xy), V = CHLoadV(_State, cs.xy);
        float typ = P.w, sp = -V.w; gain *= CHNearKeep(id, P.xyz, CHEyeObj(), 1.0) * _TrGain * _Bright / (CHCarrierShare() * PathShare());
        CHKey C1 = CHKeyNow(P, V, id, cs), C = C1, A = CHKeyLoad(1u, ck, typ), A0 = CHKeyLoad(2u, ck, typ);
        bool c1 = false, ca = CHKeyLink(C, A), a0 = CHKeyLink(A, A0);
        [loop] while (ca && a >= A.age && i < 7u)
        {
            i++; C1 = C; c1 = ca; C = A; ca = a0; A = A0; a0 = false;
            [branch] if (i < 7u) { A0 = CHKeyLoad(i + 2u, ck, typ); a0 = CHKeyLink(A, A0); }
        }
        [branch] if (ca && a < A.age)
        {
            float3 p, mA, mC; float f; CHKeyCentre(C1, C, A, A0, c1, a0, a, p, mA, mC, f);
            float4 cPrev = UnityObjectToClipPos(float4(p, 1.0)); float3 colPrev = from0 ? float3(0.0, 0.0, 0.0) : Light(p, id, typ, sp, a, gain); bool head = false;
            [loop] for (uint n = 0u; n < 13u; n++)
            {
                if (a >= b - 1e-3) break;
                float m = 0.5 * (C.age + A.age);
                a = min(a < m - 1e-3 ? m : A.age, b);
                CHKeyCentre(C1, C, A, A0, c1, a0, a, p, mA, mC, f);
                bool end = a >= A.age - 1e-3;
                float4 cq = UnityObjectToClipPos(float4(p, 1.0)); float r = CHLineRaster(cPrev, cq);
                float3 col = end && !a0 && i < 7u ? float3(0.0, 0.0, 0.0) : Light(p, id, typ, sp, a, gain);
                if (!head) { EmitC(stream, cPrev, colPrev * r); head = true; }
                EmitC(stream, cq, col * r);
                cPrev = cq;
                if (end)
                {
                    if (!a0 || i >= 7u) break;
                    i++; C1 = C; c1 = ca; C = A; ca = a0; A = A0; a0 = false;
                    [branch] if (i < 7u) { A0 = CHKeyLoad(i + 2u, ck, typ); a0 = CHKeyLink(A, A0); }
                }
            }
        }
    }
    float4 fragC(g2f i) { return float4(i.col, max(i.col.r, max(i.col.g, i.col.b))) * CH_RAW; }
    ENDCG
    SubShader
    {
        Tags { "Queue" = "Transparent+402" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Cull Off ZWrite Off ZTest LEqual
        Blend One One
        ColorMask [_CMask]
        Pass
        {
            Name "Paths to 16 frames"
            CGPROGRAM
            #pragma target 5.0
            #pragma require geometry tessellation
            #pragma vertex vert
            #pragma hull hull
            #pragma domain dom
            #pragma geometry geom
            #pragma fragment frag
            bool Drawn(uint slot, float3 eye)
            {
                uint id = CHKeyId(slot);
                return (CHKeyCarrier(id) && CHLineOn(id) && CHPickOf(id) == 255u) || PathOn(slot, min(PATH_SHORT, _KeyLen), eye);
            }
            #include "ChargedPick.cginc"
            [maxvertexcount(9)]
            void geom(point d2g IN[1], inout LineStream<g2f> stream)
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
                if (IN[0].on < 0.5) return;
                uint slot = (uint)(IN[0].index + 0.5), id = CHKeyId(slot); int2 c = int2(id % CHRowN(), id / CHRowN());
                float land = CHLoadV(_State, c).w;
                [branch] if (land > 0.0)
                {
                    float4 P = CHLoadP(_State, c);
                    bool ion = AurIon(id, P.w); float3 up = AurFieldUp(P.xyz) * (AUR_H * CH_RE);
                    float4 a = UnityObjectToClipPos(float4(P.xyz, 1.0)), b = UnityObjectToClipPos(float4(P.xyz + up, 1.0)); float fl = CHLineRaster(a, b);
                    [loop] for (uint q = 0u; q <= 8u; q++) EmitC(stream, lerp(a, b, q / 8.0), AurEmit(q / 8.0, id, P.xyz, ion) * (land / CH_FLARE_T * 0.5 * fl / CHCarrierShare()));
                }
                else Path(slot, 0.0, min(PATH_SHORT, _KeyLen), 1.0, false, stream);
            }
            float4 frag(g2f i) : SV_Target { return fragC(i); }
            ENDCG
        }
        Pass
        {
            Name "Paths past 16 frames"
            CGPROGRAM
            #pragma target 5.0
            #pragma require geometry tessellation
            #pragma vertex vert
            #pragma hull hull
            #pragma domain dom
            #pragma geometry geom
            #pragma fragment frag
            bool Drawn(uint slot, float3 eye) { return (slot & 3u) == 0u && _KeyLen > PATH_SHORT + 0.01 && PathOn(slot, _KeyLen, eye); }
            #include "ChargedPick.cginc"
            [maxvertexcount(14)]
            void geom(point d2g IN[1], inout LineStream<g2f> stream)
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
                if (IN[0].on < 0.5) return;
                Path((uint)(IN[0].index + 0.5), PATH_SHORT, _KeyLen, 4.0, true, stream);
            }
            float4 frag(g2f i) : SV_Target { return fragC(i); }
            ENDCG
        }
    }
}
