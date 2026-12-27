Shader "Redisco/Charged/Init"
{
    Properties
    {
        _Seed ("Random Seed", Float) = 0
        _TestInit ("Test Initial State", Float) = 0
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 0
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            Name "Init"
            CGPROGRAM
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 4.0

            float _TestInit;

            float4 frag(v2f_img i) : SV_Target
            {
                uint x = (uint)i.pos.x;
                uint y = (uint)i.pos.y;
                uint col = x >> 1;
                bool isV = (x & 1u) != 0u;
                float4 P, V;
                CHInit(y * CHRowN() + col, _TestInit > 0.5, P, V);
                return isV ? V : P;
            }
            ENDCG
        }
    }
}
