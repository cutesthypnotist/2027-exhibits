Shader "Redisco/WindField/Town"
{
    Properties
    {
        _Fields ("Ground Texture", 2D) = "white" {}
    }
    SubShader
    {
        Tags { "Queue" = "Geometry" "RenderType" = "Opaque" }
        Pass
        {
            Cull Off
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 4.0
            #pragma multi_compile_instancing
            #include "UnityCG.cginc"
            sampler2D _Fields;
            struct appdata { float4 vertex : POSITION; float3 normal : NORMAL; float4 color : COLOR; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2f { float4 pos : SV_POSITION; float3 n : TEXCOORD0; float4 col : TEXCOORD1; float2 xz : TEXCOORD2; UNITY_VERTEX_OUTPUT_STEREO };
            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = UnityObjectToClipPos(v.vertex);
                o.n = v.normal;
                o.col = v.color;
                o.xz = v.vertex.xz;
                return o;
            }
            float4 frag(v2f i) : SV_Target
            {
                float3 n = normalize(i.n);
                float3 albedo = i.col.a < 0.5 ? tex2D(_Fields, float2(i.xz.x * 0.5 + 0.5, 0.5 - i.xz.y * 0.5)).rgb : i.col.rgb;
                const float3 L = float3(-0.4411, 0.7352, 0.5147);
                const float3 AMB = float3(0.3231, 0.3712, 0.5271) * 1.1;
                const float3 SUN = float3(1.0, 0.7913, 0.5520) * 1.5;
                float3 c = albedo * (AMB + SUN * max(dot(n, L), 0.0)) * 0.3183099;
                return float4(saturate(c), 1);
            }
            ENDCG
        }
    }
}
