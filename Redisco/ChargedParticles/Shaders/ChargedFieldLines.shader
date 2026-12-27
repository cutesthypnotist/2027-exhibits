Shader "Redisco/Charged/FieldLines"
{
    Properties
    {
        [Enum(Plain, 0, Dashed, 3)] _LineStyle ("Line Style", Float) = 3
        _ToneK ("Tone Gain", Float) = 0.5
        [Enum(None, 0, Exponential, 1, Mean Hue, 2, Local, 3, Log Density, 4, Screen, 5)] _ToneMode ("Tone Curve", Float) = 1
        _ToneW ("White Point", Float) = 16
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+404" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Blend OneMinusDstColor One
        ColorMask RGB
        ZWrite Off
        Cull Off
        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 4.0
            #pragma multi_compile_instancing
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedLook.cginc"
            #include "ChargedTone.cginc"
            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2f { float4 pos : SV_POSITION; float2 sb : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO };
            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = UnityObjectToClipPos(v.vertex);
                o.sb = v.uv;
                return o;
            }
            float4 frag(v2f i) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                if (_ToneMode > 4.5) return float4(saturate(GammaToLinearSpace(float3(0.333, 0.467, 1.0)) * 0.22), 0.0);
                return float4(ToneLine(i.pos.xy, float3(0.15, 0.22, 0.51) * CHLineGain(i.sb.x, i.sb.y / 0.08, _Time.y)) * CHPageShare(), 0.0);
            }
            ENDCG
        }
    }
}
