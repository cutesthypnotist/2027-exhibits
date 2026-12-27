Shader "Redisco/Charged/HistLongWrite"
{
    Properties
    {
        _MainTex ("Unused", 2D) = "black" {}
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        _LongW ("Row Width (texels)", Float) = 1024
        _LongQ ("Slot ID Multiplier", Float) = 5003
        _NIds ("Particle ID Count", Float) = 1301586
        _LongN ("Long Slot Count", Float) = 325397
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            Name "Write"
            CGPROGRAM
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 4.0
            Texture2D<float4> _H12, _H13, _H14, _H15, _H16;
            float _LongW, _LongQ, _NIds, _LongN;
            float4 Dec(float4 h) { float3 o = h.w < 0.5 ? float3(-1.8, 1.05, 0.0) : float3(3.3, 1.15, 0.0); return h.x > 500.0 ? h : float4(h.xyz + o, h.w); }
            bool Piece(float4 a, float4 b) { return a.x < 500.0 && b.x < 500.0 && abs(a.w - b.w) < 0.5 && length(a.xyz - b.xyz) <= 0.25; }
            float4 frag(v2f_img i) : SV_Target
            {
                uint2 px = (uint2)i.pos.xy;
                uint s = px.y * (uint)_LongW + px.x, id = (s * (uint)_LongQ) % (uint)_NIds, rn = CHRowN();
                int3 c = int3(id % rn, id / rn, 0);
                float4 r16 = _H16.Load(c);
                float4 h12 = Dec(_H12.Load(c)), h13 = Dec(_H13.Load(c)), h14 = Dec(_H14.Load(c)), h15 = Dec(_H15.Load(c)), h16 = Dec(r16);
                bool b2 = !(Piece(h14, h15) && Piece(h15, h16)), b4 = b2 || !(Piece(h12, h13) && Piece(h13, h14));
                return r16.x > 500.0 || s >= (uint)_LongN ? float4(1000.0, 0.0, 0.0, r16.w) : float4(r16.xyz, r16.w + (b2 ? 0.25 : 0.0) + (b4 ? 0.5 : 0.0));
            }
            ENDCG
        }
    }
}
