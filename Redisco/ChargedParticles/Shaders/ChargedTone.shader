Shader "Redisco/Charged/Tone"
{
    Properties
    {
        _ToneK ("Tone Gain", Float) = 0.5
        [Enum(None, 0, Exponential, 1, Mean Hue, 2, Local, 3, Log Density, 4, Screen, 5)] _ToneMode ("Tone Curve", Float) = 1
        _ToneW ("White Point", Float) = 16
        [Enum(RGB, 14, RGBA, 15)] _CMaskG ("Color Mask", Float) = 14
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+403" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        GrabPass { "_ChargedP" }
        Pass
        {
            Name "Composite"
            Cull Front ZWrite Off ZTest Always
            Blend Off
            ColorMask [_CMaskG]
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 4.0
            #include "UnityCG.cginc"
            #include "ChargedTone.cginc"
            struct appdata { float4 vertex : POSITION; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2f { float4 pos : SV_POSITION; float4 grab : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO };
            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = UnityObjectToClipPos(v.vertex);
                o.grab = ComputeGrabScreenPos(o.pos);
                return o;
            }
            float4 frag(v2f i) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                float2 uv = i.grab.xy / i.grab.w;
                float w, h, e;
                #if defined(UNITY_STEREO_INSTANCING_ENABLED) || defined(UNITY_STEREO_MULTIVIEW_ENABLED)
                _ChargedP.GetDimensions(w, h, e);
                #else
                _ChargedP.GetDimensions(w, h);
                #endif
                float2 xy = uv * float2(w, h);
                float4 bg = TEXEL(_ChargedBG, xy), pa = max(TEXEL(_ChargedP, xy), 0.0) * 16.0;
                float3 o;
                if (_ToneMode > 4.5) { float3 s = saturate(pa.rgb / 16.0); o = s + max(bg.rgb, 0.0) * (1.0 - s); }
                else o = ToneOver(Enc(max(bg.rgb, 0.0)), ToneLight(pa));
                return float4(o, bg.a);
            }
            ENDCG
        }
    }
}
