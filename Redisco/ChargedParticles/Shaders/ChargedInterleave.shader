Shader "Redisco/Charged/Interleave"
{
    Properties
    {
        _StepP ("New Positions", 2D) = "black" {}
        _StepV ("New Velocities", 2D) = "black" {}
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            Name "Interleave"
            CGPROGRAM
            #include "../../Common/BlitAsCrt.cginc"
            #pragma vertex CustomRenderTextureVertexShader
            #pragma fragment frag
            #pragma target 4.0
            Texture2D<float4> _StepP, _StepV;
            float4 frag(v2f_customrendertexture IN) : SV_Target
            {
                int2 px = int2(IN.vertex.xy);
                int3 c = int3(px.x >> 1, px.y, 0);
                return (px.x & 1) != 0 ? _StepV.Load(c) : _StepP.Load(c);
            }
            ENDCG
        }
    }
}
