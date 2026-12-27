Shader "Redisco/Charged/ToneGrab"
{
    Properties
    {
        [Enum(RGB, 14, RGBA, 15)] _CMaskG ("Color Mask", Float) = 14
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+400" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        GrabPass { "_ChargedBG" }
        Pass
        {
            Name "Clear"
            Cull Front ZWrite Off ZTest Always
            Blend Off
            ColorMask [_CMaskG]
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 4.0
            #include "UnityCG.cginc"
            struct appdata { float4 vertex : POSITION; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2f { float4 pos : SV_POSITION; UNITY_VERTEX_OUTPUT_STEREO };
            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = UnityObjectToClipPos(v.vertex);
                return o;
            }
            float4 frag(v2f i) : SV_Target { return float4(0.0, 0.0, 0.0, 0.0); }
            ENDCG
        }
    }
}
