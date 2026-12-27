Shader "Redisco/Charged/SectionPanel"
{
    Properties
    {
        _PanelTex ("Panel Texture", 2D) = "black" {}
        _GbMid ("Bottle Center", Vector) = (-1.8, 1.05, 0, 0)
    }
    SubShader
    {
        Tags { "Queue" = "Geometry" "RenderType" = "Opaque" "IgnoreProjector" = "True" }
        Pass
        {
            Name "Panel"
            Cull Off ZWrite On ZTest LEqual
            CGPROGRAM
            #pragma target 3.5
            #pragma multi_compile_instancing
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"
            sampler2D _PanelTex;
            float4 _GbMid;
            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO };
            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = UnityObjectToClipPos(float4(_GbMid.xyz + float3((v.uv.x - 0.5) * (1.1 * 2200.0 / 836.0), 0.75 + 1.1 * v.uv.y, 0.0), 1.0)); o.uv = v.uv;
                return o;
            }
            float4 frag(v2f i) : SV_Target { return float4(saturate(tex2D(_PanelTex, i.uv).rgb), 1.0); }
            ENDCG
        }
    }
}
