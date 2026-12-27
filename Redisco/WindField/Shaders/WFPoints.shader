Shader "Redisco/WindField/Points"
{
    Properties
    {
        _State ("Particle State", 2D) = "black" {}
        [Enum(Dust,0,Debris,1,Hail,2)] _Kind ("Particle Type", Float) = 0
        _RowStart ("First Row", Float) = 0
        _Count ("Particle Count", Float) = 239000
        _WorldSize ("Point Size", Float) = 0.0075
        _DustGain ("Dust Brightness", Float) = 0.13
        _Scale ("Point Size Scale", Float) = 1
        [Enum(UnityEngine.Rendering.BlendMode)] _SrcBlend ("Source Blend", Float) = 1
        [Enum(UnityEngine.Rendering.BlendMode)] _DstBlend ("Destination Blend", Float) = 1
        [ToggleUI] _ZWrite ("ZWrite", Float) = 0
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+1" "RenderType" = "Transparent" }
        Pass
        {
            Cull Off
            Blend [_SrcBlend] [_DstBlend]
            ColorMask RGB
            ZWrite [_ZWrite]
            CGPROGRAM
            #pragma vertex vert
            #pragma geometry geom
            #pragma fragment frag
            #pragma target 5.0
            #pragma require geometry
            #include "UnityCG.cginc"

            sampler2D _State;
            float4 _State_TexelSize;
            float _Kind, _RowStart, _Count, _WorldSize, _DustGain, _Scale;

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2g { float id : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO_EYE_INDEX };
            struct g2f { float4 pos : SV_POSITION; float4 color : COLOR; float2 q : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO };

            uint pcg(uint v) { uint s = v * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return (w >> 22u) ^ w; }
            float rnd(int2 t, uint frame, uint salt) { return float(pcg(uint(t.x) + pcg(uint(t.y) + pcg(frame + pcg(salt)))) >> 8u) * (1.0 / 16777216.0); }

            v2g vert(appdata v)
            {
                v2g o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT_STEREO_EYE_INDEX(o);
                o.id = v.uv.x + 2048.0 * v.uv.y;
                return o;
            }

            [instance(32)]
            [maxvertexcount(4)]
            void geom(point v2g IN[1], uint iid : SV_GSInstanceID, inout TriangleStream<g2f> stream)
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
                uint p = (uint)(IN[0].id + 0.5) * 32u + iid;
                if (p >= (uint)_Count) return;
                uint n = (uint)_State_TexelSize.w;
                uint g = p + (uint)_RowStart * n;
                uint cy = (uint)(((float)g + 0.5) * _State_TexelSize.y);
                uint cx = g - cy * n;
                float2 tc = (float2(2.0 * cx + 0.5, cy + 0.5)) * _State_TexelSize.xy;
                float4 P = tex2Dlod(_State, float4(tc, 0, 0));
                float4 V = tex2Dlod(_State, float4(tc + float2(_State_TexelSize.x, 0), 0, 0));
                int2 c = int2(cx, cy);
                float h = rnd(c, 0u, 1u), h2 = rnd(c, 0u, 5u);
                float kind = _Kind;
                float life = kind < 0.5 ? 5.0 + 6.0 * h : (kind < 1.5 ? 9.0 + 10.0 * h : 12.0 + 8.0 * h);
                float fade = smoothstep(0.0, 0.4, P.w) * (1.0 - smoothstep(life - 0.8, life, P.w));
                float size = _WorldSize;
                float4 col;
                if (kind < 0.5)
                {
                    float sp = clamp(length(V.xyz) / 1.2, 0.0, 1.0);
                    float3 low = float3(0.70, 0.56, 0.40), high = float3(0.62, 0.70, 0.82);
                    col = float4(lerp(low, high, smoothstep(0.1, 1.2, P.y)) * (0.6 + 0.5 * sp) * (1.0 + 0.6 * smoothstep(0.0, 0.06, P.y) * (1.0 - smoothstep(0.1, 1.2, P.y))) * _DustGain * fade, 1);
                    size *= 0.7 + 0.6 * h2;
                }
                else if (kind < 1.5)
                {
                    float3 c3 = h2 < 0.3 ? float3(0.50, 0.36, 0.24) : (h2 < 0.55 ? float3(0.72, 0.28, 0.20) : (h2 < 0.8 ? float3(0.86, 0.80, 0.66) : float3(0.36, 0.36, 0.40)));
                    col = float4(c3, 1);
                    size *= (0.7 + 0.8 * h2) * (0.2 + 0.8 * fade);
                }
                else
                {
                    col = float4(0.88, 0.95, 1.0, 1);
                    size *= (0.8 + 0.5 * h2) * (0.2 + 0.8 * fade);
                }
                float3 wp = mul(unity_ObjectToWorld, float4(P.xyz, 1)).xyz;
                float3 right = UNITY_MATRIX_V[0].xyz, up = UNITY_MATRIX_V[1].xyz;
                float s = size * _Scale * 0.5 * length(unity_ObjectToWorld._m00_m10_m20);
                g2f o;
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.color = col;
                float2 qs[4] = { float2(-1, -1), float2(1, -1), float2(-1, 1), float2(1, 1) };
                [unroll] for (int i = 0; i < 4; i++)
                {
                    o.q = qs[i];
                    o.pos = mul(UNITY_MATRIX_VP, float4(wp + (right * qs[i].x + up * qs[i].y) * s, 1));
                    stream.Append(o);
                }
            }

            float4 frag(g2f i) : SV_Target
            {
                float r2 = dot(i.q, i.q);
                if (r2 > 1.0) discard;
                if (_Kind < 0.5) return float4(saturate(i.color.rgb * exp(-3.0 * r2)), 1);
                return float4(saturate(i.color.rgb * (1.1 - 0.5 * r2)), 1);
            }
            ENDCG
        }
    }
}
