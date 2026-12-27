Shader "Redisco/Charged/Count"
{
    Properties
    {
        _MainTex ("Source Texture", 2D) = "black" {}
        _Dep ("Deposit Texture", 2D) = "black" {}
        _AvgA ("Blend Factor", Float) = 1
        _CountTau ("Averaging Time (s)", Float) = 1
        _CountTex ("Count Texture", 2D) = "black" {}
        _HelixR0 ("Min Helix Radius", Float) = 0.0005
        _HelixR1 ("Max Helix Radius", Float) = 0.05
        _HelixRef ("Helices per Cell", Float) = 0.3
        _ShareTex ("Field Texture", 2D) = "black" {}
        _GbAx ("Bottle Axis", Vector) = (1, 0, 0, 0)
        _GbMid ("Bottle Center", Vector) = (-1.8, 1.05, 0, 0)
        _GeC ("Earth Grid Center", Vector) = (3.3, 1.15, 0, 0)
        _GeN ("Earth Grid Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        _Count ("Particle Count (x 42,000)", Float) = 23.8095
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 0
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 0
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            Name "Average"
            CGPROGRAM
            #include "UnityCG.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 4.0
            Texture2D<float> _MainTex, _Dep;
            float _AvgA;
            float4 frag(v2f_img i) : SV_Target { int3 c = int3(i.pos.xy, 0); return float4(lerp(_MainTex.Load(c), _Dep.Load(c), _AvgA), 0.0, 0.0, 0.0); }
            ENDCG
        }
        Pass
        {
            Name "Pick"
            CGPROGRAM
            #define CNT_READ
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedKeys.cginc"
            #include "ChargedCount.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 5.0
            Texture2D<float4> _MainTex;
            float _HelixR0, _HelixR1, _HelixRef;
            float4 frag(v2f_img i) : SV_Target
            {
                int2 c = int2(i.pos.xy); uint id = (uint)c.x + (uint)c.y * CHRowN(); float4 P = CHLoadP(_MainTex, c); float r = 0.0;
                [branch] if (P.x < 500.0 && dot(P.xyz, P.xyz) < 1e6)
                {
                    float4 V = CHLoadV(_MainTex, c);
                    r = 255.0;
                    [branch] if (V.w <= 0.0)
                    {
                        CHKey k = CHKeyNow(P, V, id, int3(c, 0)); float rg = length(k.r);
                        r = clamp(ceil(rg * 100.0), 1.0, 253.0);
                        [branch] if (rg >= _HelixR0 && rg <= _HelixR1)
                        {
                            uint h = id * 747796405u + 1759304659u; h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u; h = (h >> 22u) ^ h;
                            if (float(h >> 8u) * (1.0 / 16777216.0) < min(1.0, _HelixRef / max(CntAt(k.R), 1e-3))) r = 254.0;
                        }
                    }
                }
                return float4(r / 255.0, 0.0, 0.0, 0.0);
            }
            ENDCG
        }
    }
}
