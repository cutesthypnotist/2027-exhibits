Shader "Redisco/Clock Gallery/S78 Glass"
{
    Properties { _GlassCover ("Glass Opacity", Range(0, 1)) = 0.5 }
    SubShader
    {
        Tags { "Queue" = "Transparent+1" "RenderType" = "Transparent" "IgnoreProjector" = "True" "DisableBatching" = "True" }
        Pass
        {
            Blend One OneMinusSrcAlpha
            ColorMask RGB
            ZWrite Off
            Cull Off
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 5.0
            #pragma multi_compile_instancing
            #include "S78Final.cginc"
            float _GlassCover;
            struct appdata { float4 vertex : POSITION; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2f { float4 pos : SV_POSITION; float3 objPos : TEXCOORD0; float3 objCam : TEXCOORD1; float4 screenPos : TEXCOORD2; UNITY_VERTEX_OUTPUT_STEREO };
            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = S78BodyPos(v.vertex);
                o.objPos = v.vertex.xyz * CLOCK_PAGE; o.objCam = ClockObjectCamera() * CLOCK_PAGE; o.screenPos = ComputeScreenPos(o.pos);
                return o;
            }
            float4 frag(v2f i, bool front : SV_IsFrontFace) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                float3 ro = i.objCam, rd = normalize(i.objPos - i.objCam);
                float b = dot(ro, rd), globe = b * b - dot(ro, ro) + 1.0; float2 t = S78Globe(b, globe);
                float3 n = normalize(ro + rd * t.x), n2 = normalize(ro + rd * t.y);
                float2 disc = float2(S78RodDiscriminant(n), S78RodDiscriminant(n2)), px = max(fwidth(disc), 1e-12);
                float sceneT = ClockSceneT(i.screenPos, rd * CLOCK_PAGE), far = S78Far(t.x), seen = lerp(1.0, t.y < sceneT ? 1.0 : 0.0, far);
                if (globe <= 0.0 || t.y <= 0.0 || S78WrongSide(front, i.objCam) || t.x > sceneT || seen <= 0.0) discard;
                float rim = pow(saturate(1.0 - dot(n, -rd)), 3.0);
                float plum = lerp(saturate(disc.x / px.x + 0.5), saturate(disc.y / px.y + 0.5), far);
                float3 tint = lerp(float3(0.0588, 0.1098, 0.1686), float3(0.1843, 0.1059, 0.2196), plum) + float3(0.10, 0.13, 0.17) * rim;
                return float4(ClockFromDisplay(tint), _GlassCover * seen);
            }
            ENDCG
        }
    }
}
