Shader "Redisco/Charged/PlateDeposit"
{
    Properties
    {
        _ChainShare ("Strand Share", Float) = 1
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _State ("Particle State", 2D) = "black" {}
        _DepSize ("Target Size", Vector) = (256, 128, 0, 0)
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 0
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        [Enum(Off, 0, On, 1, With Proton Aurora, 2)] _Aurora ("Aurora", Float) = 1
        [Enum(Off, 0, Aurora, 1, With Belt, 2, With Belt and Bottle, 3)] _SheetOn ("Aurora Sheet", Float) = 0
        _SheetDen ("Sheet Density", 2D) = "black" {}
        _Oval ("Auroral Oval", Float) = 0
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
            Name "Plate deposit"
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
            #include "ChargedPlate.cginc"
            Texture2D<float4> _State;
            float4 _DepSize;
            struct appdata { float2 uv : TEXCOORD0; };
            struct v2g { float index : TEXCOORD0; };
            struct g2f { float4 pos : SV_POSITION; float4 val : TEXCOORD0; };
            v2g vert(appdata v) { v2g o; o.index = v.uv.x + 2048.0 * v.uv.y; return o; }
            float3 Column(float zp)
            {
                float3 sum = float3(0.0, 0.0, 0.0); float nrm = 0.0;
                [loop] for (int k = 0; k < 32; k++)
                {
                    float z = 85.0 + 10.0 * float(k), dz = AurDep(z, zp);
                    sum += dz * float3(AurY630(z), smoothstep(80.0, 105.0, z), 1.0); nrm += dz;
                }
                return sum / max(nrm, 1e-6);
            }
            [instance(32)]
            [maxvertexcount(1)]
            void geom(point v2g IN[1], uint iid : SV_GSInstanceID, inout PointStream<g2f> stream)
            {
                bool own = unity_OrthoParams.w > 0.5 && all(abs(_ScreenParams.xy - _DepSize.xy) < 0.5);
                uint id = (uint)(IN[0].index + 0.5) * 32u + iid; int2 c = int2(id % CHRowN(), id / CHRowN());
                float4 P = CHLoadP(_State, c); float f = CHLoadV(_State, c).w;
                [branch] if (own && f > 0.0 && P.x < 500.0 && length(P.xyz - _EC.xyz) <= CH_RE * 1.05)
                {
                    float E = AurKeV(id) * AurSheetE(P.xyz), zp = AurIon(id, P.w) ? AurPeakP(E) : AurPeak(E);
                    float2 uv = CHPlateUV(P.xyz - _EC.xyz, _EN.xyz);
                    float rate = E / CH_FLARE_T / max(cos((uv.y - 0.5) * 3.14159265), 0.05);
                    float2 ndc = (min(floor(uv * _DepSize.xy), _DepSize.xy - 1.0) + 0.5) / _DepSize.xy * 2.0 - 1.0;
                    #if UNITY_UV_STARTS_AT_TOP
                    ndc.y = -ndc.y;
                    #endif
                    g2f o;
                    o.pos = float4(ndc, 0.5, 1.0); o.val = float4(Column(zp) * rate, rate * zp);
                    stream.Append(o);
                }
            }
            float4 frag(g2f i) : SV_Target { return i.val; }
            ENDCG
        }
    }
}
