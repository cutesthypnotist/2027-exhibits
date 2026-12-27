Shader "Redisco/Charged/GridPass"
{
    Properties
    {
        _GbAx ("Bottle Axis", Vector) = (1, 0, 0, 0)
        _GbMid ("Bottle Center", Vector) = (-1.8, 1.05, 0, 0)
        _GeC ("Earth Grid Center", Vector) = (3.3, 1.15, 0, 0)
        _GeN ("Earth Grid Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _GridTex ("Density Grid Texture", 2D) = "black" {}
        _Prev ("Previous Frame", 2D) = "black" {}
        _Dep ("Deposit Texture", 2D) = "black" {}
        _A ("Blend Factor", Float) = 1
        [Enum(Bottle, 0, Earth, 1)] _Sys ("System", Float) = 0
        _CN ("Box Size (texels)", Vector) = (48, 48, 64, 0)
        _CartTex ("Box Texture", 2D) = "black" {}
        [ToggleUI] _GridOn ("Density Grid", Float) = 1
        _GridFloor ("Min Particle Light", Float) = 0.3
        [ToggleUI] _Outer ("Outer Grid", Float) = 0
        [ToggleUI] _BaseMode ("Base Layer", Float) = 0
        _GridHandT ("Grid Threshold (particles per cell)", Float) = 0
        _CartScale ("Box Scale", Float) = 1
        _CartCap ("Max Value", Float) = 60000
    }
    CGINCLUDE
    #include "UnityCG.cginc"
    #include "ChargedCommon.cginc"
    #include "ChargedGrid.cginc"
    Texture2D<float4> _Prev, _Dep, _CartTex;
    float _A, _Sys, _CartScale, _CartCap;
    float4 _CN;
    ENDCG
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            Name "Average"
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 4.0
            float4 frag(v2f_img i) : SV_Target
            {
                int3 q = int3((int2)i.pos.xy, 0);
                return lerp(_Prev.Load(q), _Dep.Load(q), _A);
            }
            ENDCG
        }
        Pass
        {
            Name "Resample"
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 4.0
            float4 frag(v2f_img i) : SV_Target
            {
                uint2 q = (uint2)i.pos.xy; uint3 n = (uint3)(_CN.xyz + 0.5);
                uint tx = q.x / n.x, ty = q.y / n.y;
                float3 cen, e1, e2, ax, ext; CartFrame(_Sys, cen, e1, e2, ax, ext);
                float3 l = ((float3(q.x - tx * n.x, q.y - ty * n.y, ty * 8u + tx) + 0.5) / _CN.xyz * 2.0 - 1.0) * ext;
                float3 p = cen + e1 * l.x + e2 * l.y + ax * l.z, u; float sys;
                bool ok = GridCoord(p, u, sys) && abs(sys - _Sys) < 0.5;
                float4 e = ok ? GridEmit(u, sys) / _CartScale : float4(0.0, 0.0, 0.0, 0.0);
                float mx = max(max(e.r, e.g), max(e.b, e.a));
                return mx > _CartCap ? e * (_CartCap / mx) : e;
            }
            ENDCG
        }
        Pass
        {
            Name "Occupancy"
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 4.0
            float4 frag(v2f_img i) : SV_Target
            {
                uint3 n = (uint3)(_CN.xyz + 0.5), nb = n >> 1u; uint2 q = (uint2)i.pos.xy;
                int3 c0 = int3(q.x % nb.x, q.y, q.x / nb.x) * 2 - 1;
                float m = 0.0;
                [loop] for (int z = 0; z < 4; z++)
                [loop] for (int y = 0; y < 4; y++)
                [loop] for (int x = 0; x < 4; x++)
                {
                    uint3 c = (uint3)clamp(c0 + int3(x, y, z), int3(0, 0, 0), int3(n) - 1);
                    m = max(m, _CartTex.Load(int3(c.x + (c.z & 7u) * n.x, c.y + (c.z >> 3u) * n.y, 0)).a);
                }
                return float4(min(m, 1e4), 0.0, 0.0, 1.0);
            }
            ENDCG
        }
    }
}
