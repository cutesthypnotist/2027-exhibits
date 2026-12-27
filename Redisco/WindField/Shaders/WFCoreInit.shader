Shader "Redisco/WindField/CoreInit"
{
    Properties { _BaseXZ ("Base (x, z)", Vector) = (0.15, 0.10, 0, 0) }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            CGPROGRAM
            #include "UnityCG.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            float4 _BaseXZ;
            float4 frag(v2f_img i) : SV_Target { return float4(_BaseXZ.xy, 0, 1); }
            ENDCG
        }
    }
}
