Shader "Redisco/Charged/GridDeposit"
{
    Properties
    {
        _Count ("Particle Count (x 42,000)", Float) = 23.8095
        _GbAx ("Bottle Axis", Vector) = (1, 0, 0, 0)
        _GbMid ("Bottle Center", Vector) = (-1.8, 1.05, 0, 0)
        _GeC ("Earth Grid Center", Vector) = (3.3, 1.15, 0, 0)
        _GeN ("Earth Grid Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _State ("Particle State", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _Guard ("Grid Camera Only", Float) = 1
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 6
        [ToggleUI] _GridOn ("Density Grid", Float) = 1
        _GridFloor ("Min Particle Light", Float) = 0.3
        [ToggleUI] _Outer ("Outer Grid", Float) = 0
        [ToggleUI] _CarrierOff ("Use All Particles", Float) = 0
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 1
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 0
        [ToggleUI] _BaseMode ("Base Layer", Float) = 0
        _BaseTrail ("Trail Light Ratio", Float) = 0
        _DepFrame ("Frame (mod 840)", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        _EarthIn ("Earth Inner Brightness", Float) = 0.25
        _EarthOut ("Earth Outer Brightness", Float) = 1.25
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
        _Liou ("Spawn Edge Taper", Float) = 1
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
    }
    SubShader
    {
        Tags { "Queue" = "Geometry" "RenderType" = "Opaque" "IgnoreProjector" = "True" }
        Pass
        {
            Name "Deposit"
            Cull Off ZWrite Off ZTest Always
            Blend One One
            CGPROGRAM
            #pragma target 5.0
            #pragma require geometry
            #pragma vertex vert
            #pragma geometry geom
            #pragma fragment frag
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedLook.cginc"
            #include "ChargedGrid.cginc"

            Texture2D<float4> _State;
            float _Guard, _DepFrame, _BaseTrail;

            struct appdata { float2 uv : TEXCOORD0; };
            struct v2g { float index : TEXCOORD0; };
            struct g2f { float4 pos : SV_POSITION; float4 val : TEXCOORD0; };

            v2g vert(appdata v) { v2g o; o.index = v.uv.x + 2048.0 * v.uv.y; return o; }

            [instance(32)]
            [maxvertexcount(1)]
            void geom(point v2g IN[1], uint iid : SV_GSInstanceID, inout PointStream<g2f> stream)
            {
                bool own = _Guard < 0.5 || (unity_OrthoParams.w > 0.5 && all(abs(_ScreenParams.xy - float2(512.0, 128.0)) < 0.5));
                uint id = (uint)(IN[0].index + 0.5) * 32u + iid;
                float4 P = CHLoadP(_State, int2(id % CHRowN(), id / CHRowN()));
                float4 V = CHLoadV(_State, int2(id % CHRowN(), id / CHRowN()));
                float3 u; float sys;
                float s = CHAutoShare();
                bool dep = s >= 1.0 || frac(float(CHPcg(id ^ 742938285u) >> 8u) * (1.0 / 16777216.0) + 0.618034 * _DepFrame) < s;
                bool landed = V.w > 0.0; float3 lum = float3(0.2126, 0.7152, 0.0722); float2 flare = 0.0;
                [branch] if (landed && _BaseMode > 0.5)
                {
                    float hh = CHHash11(float(id) * 0.77), lift = 0.05 + 0.32 * hh * hh, f = V.w / CH_FLARE_T, k = smoothstep(0.05, 0.3, lift);
                    float g = dot(float3(0.12, 1.0, 0.35), lum), m = dot(float3(0.95, 0.22, 0.6), lum);
                    P.xyz += normalize(P.xyz - _EC.xyz) * (0.5 * lift * CH_RE);
                    flare = float2(lerp(g, m, k) * 1.8 * 1.8 * 1.8 / 0.32, lerp(g, m, 0.5 * k) * 0.3535 * lift * CH_RE) * f;
                }
                [branch] if (own && dep && P.x < 500.0 && (!landed || _BaseMode > 0.5))
                {
                    bool inner = GridCoord(P.xyz, u, sys);
                    float3 oc = (P.xyz - GO_C) / GO_H * 0.5 + 0.5;
                    if (!inner && !(_BaseMode > 0.5 && all(oc > 0.0) && all(oc < 1.0))) return;
                    float2 t = !inner ? OuterTile(floor(oc.xy * GO_N.xy), floor(oc.z * GO_N.z)) + 0.5 : GridTexel(min(floor(u.xy * float2(64.0, 16.0)), float2(63.0, 15.0)) / float2(64.0, 16.0), min(floor(u.z * 32.0), 31.0), sys) + 0.5;
                    float2 ndc = t / float2(512.0, 128.0) * 2.0 - 1.0;
                    #if UNITY_UV_STARTS_AT_TOP
                    ndc.y = -ndc.y;
                    #endif
                    g2f o;
                    o.pos = float4(ndc, 0.5, 1.0);
                    o.val = float4(CHColorOf(P.w, id, -V.w, P.xyz) * CHEarthGlow(P.w, P.xyz), 1.0) * (CHEdgeWeight(P.xyz, P.w, -V.w - 0.001, id) / s);
                    if (_BaseMode > 0.5) { float l = landed ? flare.x / s : dot(o.val.rgb, lum), lv = landed ? flare.y / s : l * length(V.xyz) * _BaseTrail; o.val = inner ? float4(l, lv, 0.0, o.val.a) : float4(0.0, 0.0, lv, 0.0); }
                    stream.Append(o);
                }
            }

            float4 frag(g2f i) : SV_Target { return i.val; }
            ENDCG
        }
    }
}
