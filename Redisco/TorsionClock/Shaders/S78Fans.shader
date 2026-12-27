Shader "Redisco/Clock Gallery/S78 Fans"
{
    Properties
    {
        [ToggleUI] _DebugTimeOn ("Use Debug Time", Float) = 0
        _DebugTime ("Debug Time (h, m, s, ms)", Vector) = (3, 20, 0, 0)
        _StreakLength ("Streak Length (s)", Range(1, 15)) = 6
        _TimeSpeed ("Time Speed", Range(0, 6)) = 0
        [HideInInspector] _ClockOffset ("Clock Offset", Vector) = (0, 0, 0, 0)
        [NoScaleOffset] _Table ("Curve Table", 2D) = "black" {}
        [NoScaleOffset] _Phase ("Lap Position Table", 2D) = "black" {}
        [HideInInspector] _Flip ("Table Sign", Float) = 1
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+4" "RenderType" = "Transparent" "IgnoreProjector" = "True" "DisableBatching" = "True" }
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
            float _StreakLength;
            Texture2D<float4> _Phase;

            struct appdata { float4 vertex : POSITION; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2f
            {
                float4 pos : SV_POSITION; float3 objPos : TEXCOORD0; float3 objCam : TEXCOORD1; float4 screenPos : TEXCOORD2;
                nointerpolation float3 lapA : TEXCOORD3; nointerpolation float3 lapB : TEXCOORD4; nointerpolation float3 tickA : TEXCOORD5; nointerpolation float3 tickB : TEXCOORD6;
                nointerpolation float3 spanA : TEXCOORD7; nointerpolation float3 spanB : TEXCOORD8; nointerpolation float fade : TEXCOORD9; nointerpolation float3 bead[7] : TEXCOORD10; nointerpolation float hand : TEXCOORD17;
                UNITY_VERTEX_OUTPUT_STEREO
            };
            static const float3 PER_LAP_A = float3(37.0, 115.0, 480.0), PER_LAP_B = float3(45.0, 63.0, 89.0), COUNT_A = float3(4.0, 13.0, 480.0), COUNT_B = float3(5.0, 7.0, 10.0);
            static const float BEAD_K[7] = { 1.0, 12.0, 720.0, 2.0, 3.0, 6.0, 4.0 };
            static const float BEAD_R[7] = { 0.0935, 0.074125, 0.047, 0.05475, 0.0625, 0.05475, 0.0625 };
            static const float3 BEAD_C[7] = { HOUR, MINUTE, SECOND, TWO, float3(0.42, 0.92, 0.6), SIX, float3(0.8, 0.6, 1.0) };

            float4 lapAt(float3 g)
            {
                float3 h = g / FRAME;
                float s = h.z + 1e-3 * h.x >= 0.0 ? 1.0 : -1.0, a = atan2(sqrt(2.0650988 * max(h.x * h.x - 1.3247180 * h.x * h.z + 0.7548777 * h.z * h.z, 0.0)) * s, h.y);
                float f = (a < 0.0 ? a + UNITY_PI : a) * (2048.0 / UNITY_PI); int k = clamp((int)f, 0, 2047);
                return lerp(_Phase.Load(int3(k, 0, 0)), _Phase.Load(int3(k + 1, 0, 0)), saturate(f - k));
            }

            float tick(uint k, uint perLap) { return frac((float)ClockMod(ClockMod(k * gSec, 43200u) * perLap, 43200u) / 43200.0 + (float)(k * perLap) * gFrac); }

            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = S78BodyPos(v.vertex);
                o.objPos = v.vertex.xyz * CLOCK_PAGE; o.objCam = ClockObjectCamera() * CLOCK_PAGE; o.screenPos = ComputeScreenPos(o.pos);
                S78SetTime();
                o.lapA = frac(float3(param(1.0), param(12.0), param(720.0))); o.lapB = frac(float3(param(2.0), param(3.0), param(6.0)));
                o.tickA = float3(tick(1u, 37u), tick(12u, 115u), 0.0); o.tickB = float3(tick(2u, 45u), tick(3u, 63u), tick(6u, 89u));
                o.spanA = min(_StreakLength / 60.0 * (1.0 + 4.0 * FAN_LOG_A), 0.97); o.spanB = min(_StreakLength / 60.0 * (1.0 + 4.0 * FAN_LOG_B), 0.97);
                o.fade = S78SecondFade(); o.hand = lapAt(at(param(720.0))).z; o.tickA.z = frac(o.hand);
                [unroll] for (int b = 0; b < 7; b++) o.bead[b] = at(param(BEAD_K[b]));
                return o;
            }

            float max3(float3 v) { return max(v.x, max(v.y, v.z)); }

            float3 strokes(float4 here, float hand, float slope, float surf, float3 lap, float3 span, float3 ticks, float3 perLap, float3 count, float3 fade, float3 c0, float3 c1, float3 c2, inout float best, inout float3 colour)
            {
                float px = min(surf / slope, 0.2);
                float3 x = frac(lap - here.x + px) - px, edge = saturate(x / px + 0.5) * fade;
                float3 y = x * perLap - ticks, j = floor(y + 0.5), gap = slope / perLap; y -= j;
                if (hand >= 0.0) { float pole = floor(here.z + 0.5); j.z = floor(hand) - pole; j.z += j.z < -0.5 ? 480.0 : 0.0; y.z = here.z - pole; gap.z = slope / here.w; }
                float3 wide = min(0.0036, 0.36 * gap), w = max(wide, 0.7 * surf), off = y * gap;
                float3 born = saturate((j + ticks) / count); if (hand >= 0.0) born.z = saturate(x.z / 0.12);
                float3 stroke = lerp(wide / w * exp(-3.2 * off * off / (w * w)), 0.99 * wide / gap, smoothstep(0.3, 0.6, w / gap));
                float3 R = min(pow(1.0 - born, 0.8) * stroke * 0.9 * edge, 1.0) * (j >= 0.0) * (j < count - 0.5) * (born < 1.0);
                if (R.x > best) { best = R.x; colour = c0; }
                if (R.y > best) { best = R.y; colour = c1; }
                if (R.z > best) { best = R.z; colour = c2; }
                return 0.72 * pow(saturate(1.0 - max(x, 0.0) / span), 1.8) * edge;
            }
            float4 sheet(float3 g, float3 mh, float r, float foot, v2f i, out float slant)
            {
                float3 h = g / FRAME;
                float4 us = lapAt(g);
                float3 slopeOfCubic = float3(h.z * h.z - 3.0 * h.x * h.x, 2.0 * h.y * h.z, h.y * h.y + 2.0 * h.x * h.z - 3.0 * h.z * h.z) / FRAME;
                slant = abs(dot(normalize(cross(slopeOfCubic, g)), mh));
                float surf = foot / max(slant, 0.03), slope = us.y * max(abs(r), 1e-3), rib = 0.0; float3 ribColour = 0.0;
                float3 A = strokes(us, i.hand, slope, surf, i.lapA, i.spanA, i.tickA, PER_LAP_A, COUNT_A, float3(1.0, 1.0, i.fade), float3(1.0, 0.8909, 0.7456), float3(0.6677, 0.8205, 1.0), float3(1.0, 0.8063, 0.7816), rib, ribColour);
                float3 B = strokes(us, -1.0, slope, surf, i.lapB, i.spanB, i.tickB, PER_LAP_B, COUNT_B, 1.0, float3(0.5936, 0.9919, 0.9661), float3(0.6654, 1.0, 0.765), float3(1.0, 0.8668, 0.9254), rib, ribColour);
                float total = dot(A, 1.0) + dot(B, 1.0), swept = 1.0 - (1.0 - A.x) * (1.0 - A.y) * (1.0 - A.z) * (1.0 - B.x) * (1.0 - B.y) * (1.0 - B.z);
                float3 mean = (A.x * HOUR + A.y * MINUTE + A.z * SECOND + B.x * TWO + B.y * THREE + B.z * SIX) / max(total, 1e-5);
                return float4(ribColour * rib + mean * swept * (1.0 - rib), rib + swept * (1.0 - rib));
            }

            void over(inout float4 c, float4 s) { c = s + c * (1.0 - s.a); }

            float4 frag(v2f i, bool front : SV_IsFrontFace) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                float3 ro = i.objCam, rd = normalize(i.objPos - i.objCam);
                float px = ClockPixelAngle(), b0 = dot(ro, rd), globe = b0 * b0 - dot(ro, ro) + 1.0; float2 tGlass = S78Globe(b0, globe);
                float3 m = cross(ro, rd); float ml = length(m);
                float3 mh = ml > 1e-5 ? m / ml : normalize(cross(rd, abs(rd.y) < 0.9 ? float3(0, 1, 0) : float3(1, 0, 0))), side = cross(mh, rd);
                float4 cu = S78Binary(rd, side); float D = S78Discriminant(cu), fold = saturate(D / max(fwidth(D), 1e-12));
                float2 disc = float2(S78RodDiscriminant(normalize(ro + rd * tGlass.x)), S78RodDiscriminant(normalize(ro + rd * tGlass.y))), discPx = max(fwidth(disc), 1e-12);
                if (globe <= -0.02 || tGlass.y <= 0.0 || S78WrongSide(front, i.objCam)) discard;
                float sceneT = ClockSceneT(i.screenPos, rd * CLOCK_PAGE);

                float4 fans = 0.0; float3 ts = -1.0; float3 cover = 0.0;
                [branch] if (ml < 1.0)
                {
                    const float R2 = 0.70710678, R8 = 0.35355339; float plus = (cu.x + cu.y + cu.z + cu.w) * R8, minus = (cu.y - cu.x + cu.w - cu.z) * R8, lead = cu.x, k = 1.0, s = 0.0;
                    if (abs(plus) > abs(lead)) { lead = plus; k = R2; s = R2; }
                    if (abs(cu.w) > abs(lead)) { lead = cu.w; k = 0.0; s = 1.0; }
                    if (abs(minus) > abs(lead)) { lead = minus; k = -R2; s = R2; }
                    float k2 = k * k, s2 = s * s, k3 = k2 * k, s3 = s2 * s, kks = k2 * s, kss = k * s2; float2 e = float2(k, s), e1 = float2(s, -k);
                    float B = dot(cu, float4(3.0 * kks, 2.0 * kss - k3, s3 - 2.0 * kks, -3.0 * kss)) / lead, C = dot(cu, float4(3.0 * kss, s3 - 2.0 * kks, k3 - 2.0 * kss, 3.0 * kks)) / lead, E = dot(cu, float4(s3, -kss, kks, -k3)) / lead;
                    float p = C - B * B / 3.0, q = (2.0 * B * B * B - 9.0 * B * C + 27.0 * E) / 27.0; float3 x;
                    bool three = D > 0.0;
                    if (three) { float R = sqrt(max(-p / 3.0, 1e-12)), th = acos(clamp(-q / (2.0 * R * R * R), -1.0, 1.0)); x = 2.0 * R * cos((th - float3(0.0, 6.2831853, 12.5663706)) / 3.0); }
                    else { float h = sqrt(max(q * q * 0.25 + p * p * p / 27.0, 0.0)), A = (q > 0.0 ? -1.0 : 1.0) * pow(max(abs(q) * 0.5 + h, 1e-18), 1.0 / 3.0); x = A - p / (3.0 * A); }
                    x -= B / 3.0;
                    [unroll] for (int again = 0; again < 2; again++) { float3 v = ((x + B) * x + C) * x + E, dd = (3.0 * x + 2.0 * B) * x + C; x -= v / (dd + (dd >= 0.0 ? 1e-5 : -1e-5)); }
                    float3 X = e1.x + x * e.x, Y = e1.y + x * e.y, len = sqrt(X * X + Y * Y); X /= len; Y /= len; Y = abs(Y) < 1e-7 ? 1e-7 : Y;
                    float3 r = -ml / Y; ts = r * X - b0;
                    ts = (ts > 0.0 && ts < sceneT && abs(r) <= 1.0) ? ts : -1.0;
                    if (!three) ts.yz = -1.0;
                    float4 c0 = 0.0, c1 = 0.0, c2 = 0.0; float3 slant = 1.0;
                    [loop] for (int n = 0; n < (three ? 3 : 1); n++)
                    {
                        float3 pick = n == 0 ? float3(1, 0, 0) : n == 1 ? float3(0, 1, 0) : float3(0, 0, 1); float t = dot(ts, pick), sl;
                        float4 one = sheet(dot(X, pick) * rd + dot(Y, pick) * side, mh, dot(r, pick), px * max(t, 0.0), i, sl) * (t > 0.0 ? 1.0 : 0.0);
                        if (n == 0) { c0 = one; slant.x = sl; } else if (n == 1) { c1 = one; slant.y = sl; } else { c2 = one; slant.z = sl; }
                    }
                    if (three)
                    {
                        float far = max3(slant); float3 f = slant >= far ? 1.0 : fold; c0 *= f.x; c1 *= f.y; c2 *= f.z;
                    }
                    cover = float3(c0.a, c1.a, c2.a);
                    float3 o = ts > 0.0 ? ts : 1e9;
                    float4 t4;
                    if (o.y < o.x) { o.xy = o.yx; t4 = c0; c0 = c1; c1 = t4; }
                    if (o.z < o.y) { o.yz = o.zy; t4 = c1; c1 = c2; c2 = t4; }
                    if (o.y < o.x) { o.xy = o.yx; t4 = c0; c0 = c1; c1 = t4; }
                    fans = c2; over(fans, c1); over(fans, c0);
                }

                float4 light = fans;
                [unroll] for (int j = 0; j < 3; j++)
                {
                    float3 a = i.bead[j]; float b = dot(rd, a), e0 = dot(ro, a), den = max(1.0 - b * b, 1e-5), s = clamp((e0 - b0 * b) / den, -1.0, 1.0), t = b * s - b0;
                    float3 to = ro + rd * t - a * s; float w = max(0.011, 0.75 * px * t), I = min(0.011 / w, 1.0) * exp(-3.2 * dot(to, to) / (w * w)) * (j == 2 ? i.fade : 1.0);
                    float3 before = cover * smoothstep(0.0, 0.03, t - ts) * (ts > 0.0);
                    I *= (t > 0.0 && t < sceneT) ? 1.0 - 0.35 * (1.0 - (1.0 - before.x) * (1.0 - before.y) * (1.0 - before.z)) : 0.0;
                    over(light, float4(BEAD_C[j], 1.0) * I);
                }
                [loop] for (int n = 0; n < 7; n++)
                {
                    float3 c = i.bead[n]; float face = dot(ro, c), along = dot(rd, c);
                    [loop] for (int side2 = 0; side2 < 2; side2++)
                    {
                        float sgn = side2 == 0 ? 1.0 : -1.0, den = along * sgn, t = (1.004 - face * sgn) / (abs(den) < 1e-5 ? 1e-5 : den);
                        float3 q = ro + rd * t - c * (1.004 * sgn); float d = length(q);
                        [branch] if (t > 0.0 && t < sceneT && face * sgn <= 1.004 && d < BEAD_R[n] + 6.0 * px * t)
                        {
                            float far = length(ro - c * (1.004 * sgn)), R = max(BEAD_R[n], BEAD_R[n] - 0.016 + 3.0 * px * far), hole = 1.0 - max(0.0115, 1.6 * px * far) / R;
                            float tilt = dot(q, rd) / max(d * abs(den), 1e-5), aa = 1.2 * px * t * sqrt(1.0 + tilt * tilt) / R; d /= R;
                            float ring = max(smoothstep(1.0, 1.0 - 1.5 * aa, d) * smoothstep(hole - 1.5 * aa, hole, d), smoothstep(0.38, 0.38 - 1.5 * aa, d)) * (n == 2 ? i.fade : 1.0);
                            over(light, float4(BEAD_C[n], 1.0) * (ring * (1.0 - 0.35 * fans.a)));
                        }
                    }
                }
                if (globe > 0.0)
                {
                    float far = S78Far(tGlass.x); float2 on = (1.0 - smoothstep(0.6, 1.8, abs(disc) / discPx)) * float2(1.0 - far, far) * (tGlass < sceneT); float3 gold = float3(0.55, 0.451, 0.275);
                    over(light, float4(gold, gold.r) * on.x); light += float4(gold, gold.r) * on.y * (1.0 - light.a);
                }
                if (light.a < 0.002) discard;
                return S78Lay(light.rgb, light.a);
            }
            ENDCG
        }
    }
}
