Shader "Redisco/Charged/BottleLines"
{
    Properties
    {
        _FieldTex ("Field Line Texture", 2D) = "black" {}
        [Enum(Plain, 0, Dashed, 3)] _LineStyle ("Line Style", Float) = 3
        _ToneK ("Tone Gain", Float) = 0.5
        [Enum(None, 0, Exponential, 1, Mean Hue, 2, Local, 3, Log Density, 4, Screen, 5)] _ToneMode ("Tone Curve", Float) = 1
        _ToneW ("White Point", Float) = 16
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+404" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Pass
        {
            Blend OneMinusDstColor One
            ColorMask RGB
            ZWrite Off
            Cull Off
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 4.0
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedLook.cginc"
            #include "ChargedTone.cginc"
            Texture2D<float4> _FieldTex;
            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2f { float4 pos : SV_POSITION; float3 sab : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO };
            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                float4 p = _FieldTex.Load(int3((int2)(v.uv + 0.5), 0));
                float j = floor(v.uv.x + 0.5) - 80.0;
                o.pos = UnityObjectToClipPos(float4(p.xyz, 1.0));
                o.sab = float3(0.03 * j, p.w / 0.84, 1.0 - 0.8 * abs(j) / 80.0);
                return o;
            }
            float4 frag(v2f i) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                return float4(ToneLine(i.pos.xy, float3(0.30, 0.45, 0.95) * (0.40 * i.sab.z * CHLineGain(i.sab.x, i.sab.y, _Time.y))) * CHPageShare(), 0.0);
            }
            ENDCG
        }
    }
}
