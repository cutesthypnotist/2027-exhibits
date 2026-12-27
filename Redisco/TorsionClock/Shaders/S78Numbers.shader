Shader "Redisco/Clock Gallery/S78 Numbers"
{
    Properties
    {
        [Enum(Far, 0, Near, 1)] _Near ("Half", Float) = 1
        _LabelSize ("Label Size", Range(0.05, 0.2)) = 0.1
        [NoScaleOffset] _Atlas ("Kanji Atlas", 2D) = "black" {}
        [NoScaleOffset] _Glyphs ("Glyph Table", 2D) = "black" {}
        [NoScaleOffset] _Table ("Curve Table", 2D) = "black" {}
        [HideInInspector] _Flip ("Table Sign", Float) = 1
    }
    CGINCLUDE
    #pragma vertex vert
    #pragma fragment frag
    #pragma target 5.0
    #pragma multi_compile_instancing
    #include "S78Final.cginc"

    float _LabelSize, _Near;
    sampler2D _Atlas;
    float4 _Atlas_TexelSize;
    Texture2D<float4> _Glyphs;
    static const uint FIRST[12] = { 0u, 1u, 2u, 3u, 4u, 5u, 6u, 7u, 8u, 9u, 0u, 0u }, SECOND_GLYPH[12] = { 2u, 0u, 0u, 0u, 0u, 0u, 0u, 0u, 0u, 0u, 0u, 1u };
    static const float RANGE = 10.0;

    struct appdata { float4 vertex : POSITION; float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
    struct v2f { float4 pos : SV_POSITION; float2 uv : TEXCOORD0; float2 fillUV : TEXCOORD1; nointerpolation float light : TEXCOORD2; UNITY_VERTEX_OUTPUT_STEREO };

    v2f vert(appdata v)
    {
        v2f o;
        UNITY_SETUP_INSTANCE_ID(v);
        UNITY_INITIALIZE_OUTPUT(v2f, o);
        UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
        uint vid = (uint)round(v.uv.x), quad = ClockDiv(vid, 6u), c = vid - quad * 6u, slot = quad & 1u, place = min(quad >> 1, 23u);
        o.pos = 0.0;
        float3 eye = ClockObjectHead() * CLOCK_PAGE;
        float lean[12]; uint h;
        [unroll] for (h = 0u; h < 12u; h++) lean[h] = dot(at(h / 12.0), eye);
        uint pair = place < 12u ? place : 23u - place, hour = 0u;
        [unroll] for (h = 0u; h < 12u; h++)
        {
            uint rank = 0u; float mine = abs(lean[h]);
            [unroll] for (uint k = 0u; k < 12u; k++) rank += (abs(lean[k]) > mine || (abs(lean[k]) == mine && k < h)) ? 1u : 0u;
            if (rank == pair) hour = h;
        }
        float3 a = at(hour / 12.0); float to = dot(a, eye), side = (place < 12u) == (to > 0.0) ? -1.0 : 1.0; a *= side; to *= side;
        float light = lerp(0.35, 1.0, smoothstep(-0.12, 0.12, to / max(length(eye), 1e-3)));
        if (to <= 1.0) { float through = 0.6 * light; light = _Near > 0.5 ? through : 1.0 - (1.0 - light) / (1.0 - through); }
        else if (_Near < 0.5) return o;
        uint chars = (hour == 0u || hour == 11u) ? 2u : 1u;
        if (slot >= chars) return o;
        float3 right, up; ClockUpright(a * 1.2 * CLOCK_PAGE, right, up); right *= CLOCK_PAGE; up *= CLOCK_PAGE;
        float2 q = float2((c == 1 || c == 2 || c == 4) ? 1.0 : 0.0, (c == 2 || c == 4 || c == 5) ? 1.0 : 0.0);
        uint g = slot == 0u ? FIRST[hour] : SECOND_GLYPH[hour];
        float4 plane = _Glyphs.Load(int3(g, 12, 0)), rect = _Glyphs.Load(int3(g, 13, 0)), fillPlane = _Glyphs.Load(int3(g, 14, 0)), fillRect = _Glyphs.Load(int3(g, 15, 0));
        float2 em = lerp(plane.xy, plane.zw, q);
        float3 p = a * 1.2 + (right * (em.x - chars * 0.5 + slot) + up * (em.y - 0.36)) * _LabelSize;
        o.pos = UnityObjectToClipPos(float4(p * CLOCK_PAGE, 1.0));
        o.uv = lerp(rect.xy, rect.zw, q);
        o.fillUV = fillRect.xy + (em - fillPlane.xy) / max(fillPlane.zw - fillPlane.xy, 1e-6) * (fillRect.zw - fillRect.xy);
        o.light = light;
        return o;
    }

    float median(float r, float g, float b) { return max(min(r, g), min(max(r, g), b)); }
    float field(float2 uv, out float screenRange)
    {
        float3 s = tex2D(_Atlas, uv).rgb;
        screenRange = max(0.5 * dot(RANGE * _Atlas_TexelSize.xy, 1.0 / max(fwidth(uv), 1e-9)), 1.0);
        return median(s.r, s.g, s.b) - 0.5;
    }
    ENDCG
    SubShader
    {
        Tags { "Queue" = "Transparent+6" "RenderType" = "Transparent" "IgnoreProjector" = "True" "DisableBatching" = "True" }
        Pass
        {
            Blend One OneMinusSrcAlpha
            ColorMask RGB
            ZWrite Off
            Cull Off
            CGPROGRAM
            float4 frag(v2f i) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                float rl, rf, dl = field(i.uv, rl), df = field(i.fillUV, rf);
                float stroke = saturate(dl * rl + 0.5), face = saturate(df * rf + 0.5), halo = 0.78 * saturate((max(dl, df) + 0.3) * rl + 0.5);
                float3 c = float3(0.02, 0.02, 0.035) * halo; float a = halo;
                c = float3(1.0, 0.88, 0.56) * face + c * (1.0 - face); a = face + a * (1.0 - face);
                c = float3(0.3, 0.16, 0.05) * stroke + c * (1.0 - stroke); a = stroke + a * (1.0 - stroke);
                if (a < 0.002) discard;
                return float4(ClockFromDisplay(c / a) * a, a) * i.light;
            }
            ENDCG
        }
    }
}
