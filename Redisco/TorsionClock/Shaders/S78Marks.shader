Shader "Redisco/Clock Gallery/S78 Marks"
{
    Properties
    {
        [ToggleUI] _DebugTimeOn ("Use Debug Time", Float) = 0
        _DebugTime ("Debug Time (h, m, s, ms)", Vector) = (3, 20, 0, 0)
        [Enum(Far, 0, Near, 1)] _Near ("Half", Float) = 1
        [HideInInspector] _ClockOffset ("Clock Offset", Vector) = (0, 0, 0, 0)
        [NoScaleOffset] _Table ("Curve Table", 2D) = "black" {}
        [NoScaleOffset] _CurveColour ("Curve Color", 2D) = "white" {}
        [NoScaleOffset] _Poles ("Pole Table", 2D) = "black" {}
        [HideInInspector] _Flip ("Table Sign", Float) = 1
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+5" "RenderType" = "Transparent" "IgnoreProjector" = "True" "DisableBatching" = "True" }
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
            float _Near;
            Texture2D<float4> _CurveColour, _Poles;
            static const uint HOOPS = 11u, PER_HOOP = 256u, CURVE = 2048u, POLES = 480u;
            static const float BEAD_K[7] = { 4.0, 6.0, 3.0, 2.0, 720.0, 12.0, 1.0 };
            static const float BEAD_R[7] = { 0.0625, 0.05475, 0.0625, 0.05475, 0.047, 0.074125, 0.0935 };
            static const float3 BEAD_C[7] = { float3(0.8, 0.6, 1.0), SIX, float3(0.42, 0.92, 0.6), TWO, SECOND, MINUTE, HOUR };
            static const float TANGENT_K[4] = { 1.0, 2.0, 3.0, 6.0 }, THIN_K[5] = { 2.0, 3.0, 4.0, 6.0, 12.0 };

            struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2f
            {
                float4 pos : SV_POSITION; float4 col : TEXCOORD0;
                float4 q : TEXCOORD1;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = 0.0;
                uint id = (uint)round(v.uv.x) + 2048u * (uint)round(v.uv.y), quad = ClockDiv(id, 6u), c = id - quad * 6u;
                float2 q = float2((c == 1 || c == 2 || c == 4) ? 1.0 : -1.0, (c == 2 || c == 4 || c == 5) ? 1.0 : -1.0);
                S78SetTime();
                float3 eye = ClockObjectCamera() * CLOCK_PAGE, p = 0.0, along = 0.0; float px = ClockPixelAngle(), thin = 0.0, reach = 1.5; bool nearHalf = _Near > 0.5;
                if (quad < HOOPS * PER_HOOP)
                {
                    uint h = quad >> 8; float turn = (float)((quad & 255u) + (q.y > 0.0 ? 1u : 0u)) * (UNITY_TWO_PI / 256.0);
                    float3 a = at(0.0), b;
                    if (h == 0u) { b = at(1.0 / 3.0); o.col.rgb = float3(0.2, 0.184, 0.136); thin = 0.0035; }
                    else if (h < 5u) { float u = param(TANGENT_K[h - 1u]); a = at(u); b = at(u + 1e-3); o.col.rgb = float3(0.95, 0.589, 0.209); thin = 0.006; }
                    else if (h == 5u) { a = at(param(1.0)); b = at(param(2.0)); o.col.rgb = TWO * 0.95; thin = 0.006; }
                    else { b = at(-param(THIN_K[h - 6u])); o.col.rgb = float3(0.21, 0.24, 0.29); thin = 0.0035; }
                    float3 n = cross(a, b); if (dot(n, n) < 1e-12) return o;
                    float3 e1 = normalize(cross(n, abs(n.y) < 0.9 * length(n) ? float3(0, 1, 0) : float3(1, 0, 0))), e2 = normalize(cross(n, e1)); float s, k; sincos(turn, s, k);
                    p = (e1 * k + e2 * s) * 1.003; along = e2 * k - e1 * s; o.col.a = 1.0;
                }
                else if (quad < HOOPS * PER_HOOP + CURVE)
                {
                    float u = (float)(quad - HOOPS * PER_HOOP + (q.y > 0.0 ? 1u : 0u)) * (2.0 / CURVE);
                    p = at(u); along = normalize(at(u + 1.0 / CURVE) - at(u - 1.0 / CURVE)); thin = 0.0075;
                    o.col = float4(_CurveColour.Load(int3((uint)round(frac(u) * 4096.0) & 4095u, 0, 0)).rgb * 0.85, min(0.99 / max(length(cross(along, normalize(p - eye))), 1e-3), 3.0));
                }
                else if (quad < HOOPS * PER_HOOP + CURVE + 2u * POLES)
                {
                    uint n = quad - HOOPS * PER_HOOP - CURVE; float side = (n & 1u) == 0u ? 1.0 : -1.0; float4 pole = _Poles.Load(int3(n >> 1, 0, 0));
                    float3 a = at(pole.x) * side; if ((dot(a, eye) > 1.0) != nearHalf) return o;
                    p = a * lerp(1.004, pole.y, q.y * 0.5 + 0.5); along = a; thin = pole.z; reach = 1.0;
                    float w = max(thin, 0.7 * px * length(p - eye)), high = q.y * 0.5 + 0.5;
                    p += normalize(cross(along, p - eye)) * q.x * w; o.pos = UnityObjectToClipPos(float4(p * CLOCK_PAGE, 1.0));
                    o.col = float4(_Poles.Load(int3(n >> 1, 1, 0)).rgb, min(2.0 * (0.3 + 0.7 * high) * thin / w, 1.0)); o.q = float4(q, 1e3, -1.0);
                    if (!nearHalf) o.q.z = -1e3;
                    return o;
                }
                else
                {
                    uint n = min(quad - HOOPS * PER_HOOP - CURVE - 2u * POLES, 13u), b = n >> 1; float u = param(BEAD_K[b]);
                    float3 a = at(u) * ((n & 1u) == 0u ? 1.0 : -1.0); if (!nearHalf || dot(a, eye) <= 1.004) return o;
                    float3 t = at(u + 1e-3) - at(u - 1e-3); t = normalize(t - a * dot(t, a)); float dist = length(a * 1.004 - eye), R = max(BEAD_R[b], BEAD_R[b] - 0.016 + 3.0 * px * dist);
                    o.pos = UnityObjectToClipPos(float4((a * 1.004 + (t * q.x + cross(a, t) * q.y) * R) * CLOCK_PAGE, 1.0));
                    o.col = float4(BEAD_C[b], b == 4u ? S78SecondFade() : 1.0); o.q = float4(q, 1e3, 1.0 - max(0.0115, 1.6 * px * dist) / R);
                    return o;
                }
                float w2 = max(thin, 0.8 * px * length(p - eye)); o.col.a *= thin / w2;
                o.q = float4(q.x * reach, q.y, dot(p, eye) - dot(p, p), -1.0);
                float3 across = cross(along, p - eye); p += across / max(length(across), 1e-6) * q.x * reach * w2;
                o.pos = UnityObjectToClipPos(float4(p * CLOCK_PAGE, 1.0));
                return o;
            }
            float4 frag(v2f i) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                float a, half_ = saturate(i.q.z / max(fwidth(i.q.z), 1e-9) + 0.5), d = length(i.q.xy), aa = fwidth(d);
                if (_Near < 0.5) half_ = 1.0 - half_;
                if (i.q.w < 0.0) a = min(i.col.a * exp(-3.2 * i.q.x * i.q.x), 1.0);
                else a = i.col.a * max(smoothstep(1.0, 1.0 - 1.5 * aa, d) * smoothstep(i.q.w - 1.5 * aa, i.q.w, d), smoothstep(0.38, 0.38 - 1.5 * aa, d));
                a *= half_;
                float m = i.q.w < 0.0 && abs(i.q.z) < 100.0 ? max(i.col.r, max(i.col.g, i.col.b)) : 1.0;
                if (a < 0.002) discard;
                return S78Lay(i.col.rgb * a, a * m);
            }
            ENDCG
        }
    }
}
