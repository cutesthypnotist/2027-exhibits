Shader "Redisco/Charged/Rays"
{
    Properties
    {
        _ChainShare ("Strand Share", Float) = 1
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        [ToggleUI] _LineWide ("Full Line Brightness", Float) = 0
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
        _RayH ("Ray Scale Height", Float) = 0.04
        _RayShare ("Ray Share", Float) = 0.25
        _RayGain ("Ray Brightness", Float) = 1
        _Count ("Particle Count (x 42,000)", Float) = 23.8095
        [ToggleUI] _CarrierOff ("Use All Particles", Float) = 0
        _RayNear ("Near Thinning Distance (0 to disable)", Float) = 1
        _RayHz ("Ray Color Rise (km)", Float) = 30
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+402" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Pass
        {
            Name "Rays"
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
            float _RayH, _RayShare, _RayGain, _RayHz, _RayNear, _Bright;
            float RayKeep(uint id, float3 p, float3 eye)
            {
                float S = _RayShare * CHAutoShare(), xr = float(CHPcg(id ^ 2246822519u) >> 8u) * (1.0 / 16777216.0) / max(S, 1e-3), lam = _RayNear > 0.0 ? saturate(length(p - eye) / _RayNear) : 1.0;
                return xr >= 1.0 ? 0.0 : (lam < 1.0 ? CHRankKeep(xr, max(lam, 0.1)) : 1.0) / max(S, 1e-3);
            }
            bool Drawn(uint id, float3 eye)
            {
                bool on = float(CHPcg(id ^ 2246822519u) >> 8u) * (1.0 / 16777216.0) < _RayShare * CHAutoShare() && CHLineOn(id);
                [branch] if (on)
                {
                    int2 c = int2(id % CHRowN(), id / CHRowN());
                    float4 P = CHLoadP(_State, c);
                    on = P.x < 500.0 && dot(P.xyz, P.xyz) < 1e6 && CHLoadV(_State, c).w <= 0.0 && CHSphereInView(P.xyz, 4.5 * _RayH) && RayKeep(id, P.xyz, eye) > 0.0;
                }
                return on;
            }
            #include "ChargedPick.cginc"
            struct g2f { float4 pos : SV_POSITION; float4 col : TEXCOORD0; float2 z : TEXCOORD1; UNITY_VERTEX_OUTPUT_STEREO };
            [maxvertexcount(2)]
            void geom(point d2g IN[1], inout LineStream<g2f> stream)
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
                if (IN[0].on < 0.5) return;
                uint id = (uint)(IN[0].index + 0.5); int2 c = int2(id % CHRowN(), id / CHRowN());
                float4 P = CHLoadP(_State, c), V = CHLoadV(_State, c), Bt = _ShareTex.Load(int3(c, 0));
                [branch] if (dot(Bt.yzw, Bt.yzw) >= 1e-12)
                {
                    float3 b = normalize(Bt.yzw), ax = Bt.x > 0.5 ? normalize(_C1.xyz - _C0.xyz) : _EN.xyz, d = P.xyz - (Bt.x > 0.5 ? 0.5 * (_C0.xyz + _C1.xyz) : _EC.xyz);
                    float3 T = b * (dot(b, ax) * dot(d, ax) > 0.0 ? -1.0 : 1.0);
                    float4 c0 = UnityObjectToClipPos(float4(P.xyz - T * (1.5 * _RayH), 1.0)), c1 = UnityObjectToClipPos(float4(P.xyz + T * (4.5 * _RayH), 1.0));
                    float3 base = CHColorOf(P.w, id, -V.w, P.xyz) * CHEarthGlow(P.w, P.xyz);
                    float lig = max(base.r, max(base.g, base.b)) / 0.62 * _RayGain * _Bright * RayKeep(id, P.xyz, CHEyeObj()) * CHPageShare() * CHLineRaster(c0, c1), z0 = CHGlowZ(id, -V.w, P.w, P.xyz);
                    [unroll] for (uint k = 0u; k < 2u; k++)
                    {
                        g2f o;
                        UNITY_INITIALIZE_OUTPUT(g2f, o);
                        UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                        o.pos = k == 0u ? c0 : c1; o.col = float4(lig, 0.0, 0.0, k == 0u ? -1.5 : 4.5); o.z = float2(z0, 0.0);
                        stream.Append(o);
                    }
                }
            }
            float G(float u) { return exp(-exp(-u)); }
            float4 frag(g2f i) : SV_Target
            {
                float u = i.col.a; float2 g = float2(ddx(u), ddy(u)); float du = max(dot(g, g) / max(max(abs(g.x), abs(g.y)), 1e-9), 1e-4);
                float3 c = max(AurHue(i.z.x + u * _RayHz) * (i.col.r * (G(u + 0.5 * du) - G(u - 0.5 * du)) / 0.785398), 0.0);
                return float4(c, max(c.r, max(c.g, c.b))) * CH_RAW;
            }
            ENDCG
        }
    }
}
