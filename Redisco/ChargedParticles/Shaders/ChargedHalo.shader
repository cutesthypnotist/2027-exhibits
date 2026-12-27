Shader "Redisco/Charged/Halo"
{
    Properties
    {
        _ChainShare ("Strand Share", Float) = 1
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _State ("Particle State", 2D) = "black" {}
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        [Enum(RGB, 14, RGBA, 15)] _CMask ("Color Mask", Float) = 14
        _Bright ("Brightness", Float) = 1
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 0
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 0
        _GlowTop ("Aurora Top (km)", Float) = 300
        _Stria ("Ray Striation", Float) = 0
        _StriaN ("Striation Count", Float) = 120
        _StriaM ("Striation Depth", Float) = 0.8
        _EarthIn ("Earth Inner Brightness", Float) = 0.3
        _EarthOut ("Earth Outer Brightness", Float) = 1.8
        _ShareTex ("Field Texture", 2D) = "black" {}
        [Enum(Off, 0, On, 1, With Proton Aurora, 2)] _Aurora ("Aurora", Float) = 1
        _AurGain ("Aurora Brightness", Float) = 0.5
        _RedWide ("Red Halo", Float) = 0
        [Enum(Off, 0, Aurora, 1, With Belt, 2, With Belt and Bottle, 3)] _SheetOn ("Aurora Sheet", Float) = 0
        _SheetDen ("Sheet Density", 2D) = "black" {}
        _Oval ("Auroral Oval", Float) = 0
        _PtWorld ("Point Size", Float) = 0.018
        _PtGain ("Point Brightness", Float) = 0.32
        _Lam ("Halo Spread", Float) = 0.03
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+402" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Pass
        {
            Name "Red halo"
            Cull Off ZWrite Off ZTest LEqual
            Blend One One
            ColorMask [_CMask]
            CGPROGRAM
            #pragma target 5.0
            #pragma require geometry tessellation
            #pragma vertex vert
            #pragma hull hull
            #pragma domain dom
            #pragma geometry geom
            #pragma fragment frag
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedLook.cginc"
            #include "ChargedNear.cginc"
            Texture2D<float4> _State;
            float _PtWorld, _PtGain, _Lam, _Bright;
            bool Drawn(uint id, float3 eye)
            {
                int2 c = int2(id % CHRowN(), id / CHRowN());
                float4 P = CHLoadP(_State, c);
                float h = AurHeight(P.xyz);
                return P.w > 1.5 && P.x < 500.0 && h >= 0.0 && h <= 1.0 && CHLoadV(_State, c).w <= 0.0 && CHSphereInView(P.xyz, 4.0 * _Lam);
            }
            #include "ChargedPick.cginc"
            struct g2f { float4 pos : SV_POSITION; float2 d : TEXCOORD0; float red : TEXCOORD1; nointerpolation float h : TEXCOORD2; UNITY_VERTEX_OUTPUT_STEREO };
            [maxvertexcount(3)]
            void geom(point d2g IN[1], inout TriangleStream<g2f> stream)
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
                if (IN[0].on < 0.5) return;
                uint id = (uint)(IN[0].index + 0.5);
                float4 P = CHLoadP(_State, int2(id % CHRowN(), id / CHRowN()));
                float z = AurHeight(P.xyz) * 400.0, E = AurKeV(id) * AurSheetE(P.xyz);
                float red = AurRed(z).r * AurDepAt(z, E, AurIon(id, P.w)) * _AurGain;
                float oS = length(float3(unity_ObjectToWorld._m00, unity_ObjectToWorld._m10, unity_ObjectToWorld._m20));
                float4 va = mul(UNITY_MATRIX_V, float4(mul(unity_ObjectToWorld, float4(P.xyz, 1.0)).xyz, 1.0));
                float ppu = 0.5 * _ScreenParams.y * abs(UNITY_MATRIX_P[1][1]) * oS / max(-va.z, 1e-3);
                float q = CHPageShare(), top = 128.0 * q, pt = min(_PtWorld * ppu, 22.0 * q), sz = clamp(8.0 * _Lam * ppu, 2.0, top), rw = 0.5 * sz / ppu;
                [branch] if (red > 1e-9 && va.z < 0.0)
                {
                    float ts = sz > top - 0.1 ? 1.4142136 : 1.0;
                    [unroll] for (uint k = 0u; k < 3u; k++)
                    {
                        g2f o;
                        UNITY_INITIALIZE_OUTPUT(g2f, o);
                        UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                        float2 e = ts * (k == 0u ? float2(0.0, 2.0) : float2(k == 1u ? -1.7320508 : 1.7320508, -1.0));
                        o.pos = mul(UNITY_MATRIX_P, float4(va.xy + e * (rw * oS), va.z, 1.0));
                        o.d = e * (rw / _Lam); o.h = rw / _Lam;
                        o.red = red * _PtGain * _Bright * 0.2634 * pt * pt / (6.2831853 * _Lam * _Lam * 0.95007 * ppu * ppu);
                        stream.Append(o);
                    }
                }
            }
            // Modified Bessel function K0.
            // Olver (1964), eqs. 9.8.1, 9.8.5 and 9.8.6, https://personal.math.ubc.ca/~cbm/aands/
            float K0(float x)
            {
                float t = x * x / 4.0, s = (x / 3.75) * (x / 3.75), y = 2.0 / x;
                float i0 = 1.0 + s * (3.5156229 + s * (3.0899424 + s * (1.2067492 + s * (0.2659732 + s * (0.0360768 + s * 0.0045813)))));
                float lo = -log(x / 2.0) * i0 + (-0.57721566 + t * (0.42278420 + t * (0.23069756 + t * (0.03488590 + t * (0.00262698 + t * (0.00010750 + t * 0.0000074))))));
                float hi = exp(-x) / sqrt(x) * (1.25331414 + y * (-0.07832358 + y * (0.02189568 + y * (-0.01062446 + y * (0.00587872 + y * (-0.00251540 + y * 0.00053208))))));
                return x <= 2.0 ? lo : hi;
            }
            float4 frag(g2f i) : SV_Target
            {
                float r = length(i.d);
                clip(min(4.0 - r, i.h - max(abs(i.d.x), abs(i.d.y))));
                float c = max(i.red * K0(max(r, 0.02)), 0.0);
                return float4(c, 0.0, 0.0, c) * CH_RAW;
            }
            ENDCG
        }
    }
}
