Shader "Redisco/Charged/CountDeposit"
{
    Properties
    {
        _Count ("Particle Count (x 42,000)", Float) = 23.8095
        [ToggleUI] _CarrierOff ("Use All Particles", Float) = 0
        _DepShare ("Deposit Share", Float) = 0.25
        _DepFrame ("Frame (mod 840)", Float) = 0
        _GbAx ("Bottle Axis", Vector) = (1, 0, 0, 0)
        _GbMid ("Bottle Center", Vector) = (-1.8, 1.05, 0, 0)
        _GeC ("Earth Grid Center", Vector) = (3.3, 1.15, 0, 0)
        _GeN ("Earth Grid Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _State ("Particle State", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        _Liou ("Spawn Edge Taper", Float) = 1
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
            Name "Count deposit"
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
            #include "ChargedCount.cginc"
            Texture2D<float4> _State;
            float _DepFrame, _DepShare;
            struct appdata { float2 uv : TEXCOORD0; };
            struct v2g { float index : TEXCOORD0; };
            struct g2f { float4 pos : SV_POSITION; float val : TEXCOORD0; };
            v2g vert(appdata v) { v2g o; o.index = v.uv.x + 2048.0 * v.uv.y; return o; }
            [instance(32)]
            [maxvertexcount(1)]
            void geom(point v2g IN[1], uint iid : SV_GSInstanceID, inout PointStream<g2f> stream)
            {
                bool own = unity_OrthoParams.w > 0.5 && all(abs(_ScreenParams.xy - float2(CNT_W, CNT_H)) < 0.5);
                uint id = (uint)(IN[0].index + 0.5) * 32u + iid; float s = min(CHAutoShare(), _DepShare);
                [branch] if (own && frac(float(CHPcg(id ^ 742938285u) >> 8u) * (1.0 / 16777216.0) + 0.618034 * _DepFrame) < s)
                {
                    int2 c = int2(id % CHRowN(), id / CHRowN()); float4 P = CHLoadP(_State, c), V = CHLoadV(_State, c);
                    [branch] if (P.x < 500.0 && V.w <= 0.0)
                    {
                        float3 u; float sys; float2 t = float2(-1.0, -1.0);
                        if (GridCoord(P.xyz, u, sys)) t = CntInnerTexel(min(floor(u * float3(64.0, 16.0, 32.0)), float3(63.0, 15.0, 31.0)), sys);
                        else if (CntOuter(P.xyz, u, sys)) t = CntOuterTexel(min(floor(u), 63.0), sys);
                        if (t.x >= 0.0)
                        {
                            float2 ndc = (t + 0.5) / float2(CNT_W, CNT_H) * 2.0 - 1.0;
                            #if UNITY_UV_STARTS_AT_TOP
                            ndc.y = -ndc.y;
                            #endif
                            g2f o;
                            o.pos = float4(ndc, 0.5, 1.0); o.val = CHEdgeWeight(P.xyz, P.w, -V.w - 0.001, id) / s;
                            stream.Append(o);
                        }
                    }
                }
            }
            float4 frag(g2f i) : SV_Target { return float4(i.val, 0.0, 0.0, 0.0); }
            ENDCG
        }
    }
}
