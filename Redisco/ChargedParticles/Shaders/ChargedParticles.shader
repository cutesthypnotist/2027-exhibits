Shader "Redisco/Charged/Particles"
{
    Properties
    {
        _GbAx ("Bottle Axis", Vector) = (1, 0, 0, 0)
        _GbMid ("Bottle Center", Vector) = (-1.8, 1.05, 0, 0)
        _GeC ("Earth Grid Center", Vector) = (3.3, 1.15, 0, 0)
        _GeN ("Earth Grid Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _ShowLines ("Field Lines", Float) = 1
        _Preset ("Preset", Float) = 2
        [ToggleUI] _Reset ("Reset", Float) = 0
        _State ("Particle State", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _Size ("Ribbon Half Width", Float) = 0.006
        _Gain ("Brightness", Float) = 1.2
        _TrailTime ("Streak Length (s)", Float) = 0.09
        _EC ("Earth Center", Vector) = (1.9, 1.15, 0, 0)
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 0
        [Enum(Short Streaks, 0, Points, 1)] _Look ("Particle Look", Float) = 0
        _PtWorld ("Point Size", Float) = 0.018
        _PtGain ("Point Brightness", Float) = 0.32
        _PtCap ("Max Point Size (px)", Float) = 12
        _PtGridSmall ("Small Points in Grid", Float) = 1
        _EarthIn ("Earth Inner Brightness", Float) = 0.25
        _EarthOut ("Earth Outer Brightness", Float) = 1.25
        _Liou ("Spawn Edge Taper", Float) = 1
        _GridKeep ("Unused", Float) = 1
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 0
        [ToggleUI] _GridOn ("Density Grid", Float) = 0
        _GridFloor ("Min Particle Light", Float) = 0.3
        [ToggleUI] _Outer ("Outer Grid", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 0
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 1
        _GridHandT ("Grid Threshold (particles per cell)", Float) = 0
        _GridTex ("Density Grid Texture", 2D) = "black" {}
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 0
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        [Enum(Off, 0, On, 1, With Proton Aurora, 2)] _Aurora ("Aurora", Float) = 0
        _AurGain ("Aurora Brightness", Float) = 0.35
        _RedWide ("Red Halo", Float) = 0
        _AurAfter ("Afterglow", Float) = 0
        _AurAfterK ("Afterglow Time Scale", Float) = 0.1
        [Enum(Off, 0, Aurora, 1, With Belt, 2, With Belt and Bottle, 3)] _SheetOn ("Aurora Sheet", Float) = 0
        _SheetDen ("Sheet Density", 2D) = "black" {}
        _Oval ("Auroral Oval", Float) = 0
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        _SeedFade ("Seed Timing (time, period, fade out, fade in)", Vector) = (0, 0, 0.75, 0.35)
        _GlowTop ("Aurora Top (km)", Float) = 300
        _Stria ("Ray Striation", Float) = 0
        _StriaN ("Striation Count", Float) = 120
        _StriaM ("Striation Depth", Float) = 0.8
        _ShareTex ("Field Texture", 2D) = "black" {}
        _Dust ("Dust Particles", Float) = 0
        [Enum(RGB, 14, RGBA, 15)] _CMask ("Color Mask", Float) = 14
        [Enum(UnityEngine.Rendering.BlendMode)] _SrcBlend ("Source Blend", Float) = 1
        [Enum(UnityEngine.Rendering.BlendMode)] _DstBlend ("Destination Blend", Float) = 6
    }
    CGINCLUDE
    #include "UnityCG.cginc"
    #include "ChargedCommon.cginc"

    #define CH_INST 32

    Texture2D<float4> _State;
    float _Size, _Gain, _TrailTime;

    struct appdata
    {
        float2 uv : TEXCOORD0;
        UNITY_VERTEX_INPUT_INSTANCE_ID
    };

    struct v2g
    {
        float index : TEXCOORD0;
        UNITY_VERTEX_OUTPUT_STEREO_EYE_INDEX
    };

    struct g2f
    {
        float4 pos : SV_POSITION;
        float2 uv : TEXCOORD0;
        float3 col : TEXCOORD1;
        UNITY_VERTEX_OUTPUT_STEREO
    };

    float _Dust, _Look, _PtWorld, _PtGain, _PtCap, _PtGridSmall;
    #include "ChargedLook.cginc"
    #include "ChargedGrid.cginc"
    #include "ChargedAurora.cginc"

    v2g vert(appdata v)
    {
        v2g o;
        UNITY_SETUP_INSTANCE_ID(v);
        UNITY_INITIALIZE_OUTPUT(v2g, o);
        UNITY_INITIALIZE_OUTPUT_STEREO_EYE_INDEX(o);
        o.index = v.uv.x + 2048.0 * v.uv.y;
        return o;
    }

    [instance(CH_INST)]
    [maxvertexcount(4)]
    void geom(point v2g IN[1], uint iid : SV_GSInstanceID, inout TriangleStream<g2f> stream)
    {
        UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
        uint id = (uint)(IN[0].index + 0.5) * CH_INST + iid;
        uint col = id % CHRowN(), row = id / CHRowN();
        float4 P = CHLoadP(_State, int2(col, row));
        float4 V = CHLoadV(_State, int2(col, row));
        if (!(P.x < 500.0 && dot(P.xyz, P.xyz) < 1e6 && dot(V.xyz, V.xyz) < 1e6)) return;
        [branch] if (_Look > 0.5)
        {
            float3 pp = P.xyz, pc;
            float sizeMul = 1.0, gk = 1.0;
            [branch] if (V.w > 0.0 && _Aurora > 0.5)
            {
                float E = AurKeV(id) * AurSheetE(pp); bool ion = AurIon(id, P.w);
                float zp = (ion ? AurPeakP(E) : AurPeak(E)) / 400.0;
                pp += AurFieldUp(pp) * (zp * AUR_H * CH_RE);
                pc = AurEmit(zp, id, pp, ion) * (V.w / CH_FLARE_T * 0.6);
                sizeMul = 1.4;
            }
            else if (V.w > 0.0)
            {
                float hh = CHHash11(float(id) * 0.77);
                float lift = 0.03 + 0.30 * hh * hh;
                pp += normalize(pp - _EC.xyz) * (lift * CH_RE);
                pc = lerp(float3(0.12, 1.0, 0.35), float3(0.95, 0.22, 0.6), smoothstep(0.05, 0.30, lift)) * (V.w / CH_FLARE_T) * 1.8;
                sizeMul = 1.8;
            }
            else { gk = GridKeep(pp); pc = CHColorOf(P.w, id, -V.w, pp) * _PtGain * CHEarthGlow(P.w, pp) * gk * CHEdgeWeight(pp, P.w, -V.w - 0.001, id); }
            if (_Dust > 0.5 && V.w <= 0.0 && (id & 63u) == 0u) { float mx = max(pc.r, max(pc.g, pc.b)) * 1.2; pc = float3(mx, mx, mx); sizeMul *= 0.75; }
            float oS = length(float3(unity_ObjectToWorld._m00, unity_ObjectToWorld._m10, unity_ObjectToWorld._m20));
            float4 va = mul(UNITY_MATRIX_V, float4(mul(unity_ObjectToWorld, float4(pp, 1.0)).xyz, 1.0));
            pc *= _Gain;
            float dw = _PtWorld * (_Size / 0.006) * sizeMul * oS, fpx = 0.5 * _ScreenParams.y * abs(UNITY_MATRIX_P[1][1]);
            float sz = dw * fpx / max(-va.z, 1e-4), q = CHPageShare(), s22 = clamp(sz, q, 22.0 * q), cap = max(_PtCap * q, 2.0), sd = min(sz, cap);
            if (_PtGridSmall > 0.5 && gk < 1.0) sd = min(max(sz * sqrt(gk), min(sz, max(4.0 * q, 2.0))), cap);
            pc *= (s22 * s22) / max(sd * sd, 1.0);
            float hv = 0.5 * dw * max(sd, 1.0) / max(sz, 1e-6);
            [branch] if (va.z < 0.0 && max(pc.r, max(pc.g, pc.b)) > 0.0)
            {
                float2 cs[3] = { float2(0, 2), float2(-1.7320508, -1), float2(1.7320508, -1) };
                [unroll] for (int k = 0; k < 3; k++)
                {
                    g2f o;
                    UNITY_INITIALIZE_OUTPUT(g2f, o);
                    UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                    o.pos = mul(UNITY_MATRIX_P, float4(va.xy + cs[k] * hv, va.z, 1.0));
                    o.uv = cs[k];
                    o.col = pc;
                    stream.Append(o);
                }
            }
            return;
        }
        float3 p = P.xyz, tail, c;
        float size = _Size;
        if (V.w > 0.0)
        {
            float h = frac(sin(float(id) * 12.9898) * 43758.5453);
            float3 n = normalize(p - _EC.xyz);
            float lift = 0.05 + 0.32 * h * h;
            p += n * (lift * CH_RE);
            tail = n * (lift * CH_RE);
            c = lerp(float3(0.12, 1.0, 0.35), float3(0.95, 0.22, 0.6), smoothstep(0.05, 0.30, lift)) * (V.w / CH_FLARE_T) * 1.3;
            size *= 1.4;
        }
        else
        {
            float sg = CHSign(id, P.w);
            float3 base = P.w < 0.5 ? PitchColor(-V.w) * 0.4 : (sg < 0.0 ? float3(0.25, 0.70, 1.0) : float3(1.0, 0.72, 0.22)) * 0.55;
            c = base * _Gain;
            tail = V.xyz * _TrailTime;
        }
        float3 lin = ToLinear(c);
        float objScale = length(float3(unity_ObjectToWorld._m00, unity_ObjectToWorld._m10, unity_ObjectToWorld._m20));
        float3 wA = mul(unity_ObjectToWorld, float4(p, 1.0)).xyz;
        float3 wB = mul(unity_ObjectToWorld, float4(p - tail, 1.0)).xyz;
        float s = size * objScale;
        float4 a = mul(UNITY_MATRIX_V, float4(wA, 1.0));
        float4 b = mul(UNITY_MATRIX_V, float4(wB, 1.0));
        float2 d = b.xy - a.xy;
        float len = length(d);
        float2 along = len > 1e-6 ? d / len : float2(0.0, -1.0);
        if (len < 2.0 * s) { b.xy = a.xy + along * 2.0 * s; }
        float2 side = float2(-along.y, along.x) * s;
        float2 head = -along * s;
        float4 q[4] = { a, a, b, b };
        float2 off[4] = { -side + head, side + head, -side, side };
        float2 uv[4] = { float2(-1, 0), float2(1, 0), float2(-1, 1), float2(1, 1) };
        [unroll] for (int k = 0; k < 4; k++)
        {
            g2f o;
            UNITY_INITIALIZE_OUTPUT(g2f, o);
            UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
            float4 v2 = q[k];
            v2.xy += off[k];
            o.pos = mul(UNITY_MATRIX_P, v2);
            o.uv = uv[k];
            o.col = lin;
            stream.Append(o);
        }
    }

    float4 fragMain(g2f i) : SV_Target
    {
        float4 o;
        if (_Look > 0.5)
        {
            float r2 = dot(i.uv, i.uv);
            clip(1.0 - r2);
            o = float4(i.col, max(i.col.r, max(i.col.g, i.col.b))) * (exp(-2.8 * r2) * CH_RAW);
        }
        else
        {
            float t = saturate(i.uv.y);
            float w = exp(-2.8 * i.uv.x * i.uv.x) * (1.0 - t) * (1.0 - t);
            o = float4(saturate(i.col * w), 1.0);
        }
        return o;
    }
    ENDCG

    SubShader
    {
        Tags { "Queue" = "Transparent" "RenderType" = "Transparent" "IgnoreProjector" = "True" }

        Pass
        {
            Name "Particles"
            Cull Off
            ZWrite Off
            ZTest LEqual
            Blend [_SrcBlend] [_DstBlend]
            ColorMask [_CMask]
            CGPROGRAM
            #pragma target 5.0
            #pragma require geometry
            #pragma vertex vert
            #pragma geometry geom
            #pragma fragment fragMain
            ENDCG
        }
    }
}
