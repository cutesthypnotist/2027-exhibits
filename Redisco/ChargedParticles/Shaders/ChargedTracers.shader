Shader "Redisco/Charged/Tracers"
{
    Properties
    {
        _GlowTop ("Aurora Top (km)", Float) = 300
        _ShareTex ("Field Texture", 2D) = "black" {}
        _Stria ("Ray Striation", Float) = 0
        _StriaM ("Striation Depth", Float) = 0.8
        _StriaN ("Striation Count", Float) = 120
        _Keys ("Tracer Keys", 2D) = "black" {}
        [Enum(Off, 0, Hairline, 1, Ribbon, 2, Lit Tube, 3)] _TrStyle ("Tracer Style", Float) = 0
        _TrCount ("Tracer Count", Float) = 48
        _TrWidth ("Tracer Width (px)", Float) = 5
        _TrUnit ("Pixel Size", Float) = 0.0027
        [Enum(Equal, 0, Varied, 1, Hairlines and Bands, 2)] _TrSpread ("Width Variation", Float) = 0
        _TrCore ("White Core", Float) = 0
        _TrCoreK ("White Core Sharpness", Float) = 3
        _TracerGain ("Tracer Brightness", Float) = 0.9
        _TrHeads ("Tracer Heads", Float) = 0
        _TrLoops ("Tracer Length (gyrations)", Float) = 0
        _TrLen ("Tracer Length (s)", Float) = 0.75
        _Bright ("Brightness", Float) = 1
        [Enum(RGB, 14, RGBA, 15)] _CMask ("Color Mask", Float) = 14
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 0
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 0
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 0
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        _EarthIn ("Earth Inner Brightness", Float) = 0.3
        _EarthOut ("Earth Outer Brightness", Float) = 1.8
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+402" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Pass
        {
            Name "Tracers"
            Cull Off ZWrite Off ZTest LEqual
            Blend One One
            ColorMask [_CMask]
            CGPROGRAM
            #pragma target 5.0
            #pragma require geometry
            #pragma vertex vert
            #pragma geometry geom
            #pragma fragment frag
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedLook.cginc"
            #include "ChargedTracer.cginc"

            #define PMAX 12u
            Texture2D<float4> _Keys;
            float _TrStyle, _TrWidth, _TrUnit, _TrSpread, _TrCore, _TrCoreK, _TracerGain, _TrHeads, _TrLoops, _TrLen, _Bright;

            struct appdata { float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2g { float index : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO_EYE_INDEX };
            struct g2f
            {
                float4 pos : SV_POSITION;
                float3 col : TEXCOORD0;
                float4 a : TEXCOORD1;
                float3 T : TEXCOORD2;
                float3 view : TEXCOORD3;
                UNITY_VERTEX_OUTPUT_STEREO
            };

            v2g vert(appdata v)
            {
                v2g o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2g, o);
                UNITY_INITIALIZE_OUTPUT_STEREO_EYE_INDEX(o);
                o.index = v.uv.x + 2048.0 * v.uv.y;
                return o;
            }

            struct Key { float3 R; float w; float3 r; float3 b; bool ok; float age; };
            Key LoadKey(uint j, int s)
            {
                float4 a = _Keys.Load(int3(2u * j, s, 0)), c = _Keys.Load(int3(2u * j + 1u, s, 0));
                Key k; k.R = a.xyz; k.w = a.w; k.r = c.xyz; k.b = UnpackOct(c.w); k.ok = a.x < 500.0; k.age = _Keys.Load(int3(2u * TR_MAX, s, 0)).x;
                return k;
            }

            bool Band(uint j) { return _TrSpread > 1.5 && j % max((uint)(_TrCount + 0.5) / 3u, 1u) == 0u; }
            float Width(uint j)
            {
                float h = float(CHPcg(j)) * (1.0 / 4294967296.0);
                return _TrSpread > 0.5 && _TrSpread < 1.5 ? _TrWidth * pow(15.0, h - 1.0) : (Band(j) ? 3.5 * _TrWidth : _TrWidth);
            }

            float3 RotAbout(float3 v, float3 b, float ang) { float c = cos(ang), s = sin(ang); return v * c + cross(b, v) * s + b * dot(b, v) * (1.0 - c); }

            struct Seg { Key A, C; float3 bb; float th; bool ok; };
            Seg LoadSeg(uint j, uint s, float len)
            {
                Seg g; g.bb = float3(0.0, 0.0, 1.0); g.th = 0.0; g.ok = false;
                g.C = LoadKey(j, (int)min(s, TR_KEYS - 1u)); g.A = LoadKey(j, (int)min(s + 1u, TR_KEYS - 1u));
                [branch] if (s + 1u < TR_KEYS && g.C.ok && g.A.ok && g.A.age <= len + 1e-5 && length((g.C.R + g.C.r) - (g.A.R + g.A.r)) <= 0.25 && length(g.C.R - g.A.R) <= 0.25)
                {
                    float3 bs = g.A.b + g.C.b; g.bb = dot(bs, bs) > 1e-8 ? normalize(bs) : g.C.b;
                    float3 pa = g.A.r - g.bb * dot(g.A.r, g.bb), pc = g.C.r - g.bb * dot(g.C.r, g.bb);
                    float meas = atan2(dot(g.bb, cross(pa, pc)), dot(pa, pc)), est = -0.5 * (g.A.w + g.C.w) * (g.A.age - g.C.age);
                    g.th = meas + 6.2831853 * floor((est - meas) / 6.2831853 + 0.5);
                    g.ok = true;
                }
                return g;
            }
            float3 Strand(Seg g, float t)
            {
                float s = t * t * (3.0 - 2.0 * t);
                return lerp(g.A.R, g.C.R, t) + lerp(RotAbout(g.A.r, g.bb, g.th * t), RotAbout(g.C.r, g.bb, -g.th * (1.0 - t)), s);
            }
            float3 Tangent(Seg g, float t, float n)
            {
                float d = 0.25 / n; float3 T = Strand(g, min(t + d, 1.0)) - Strand(g, max(t - d, 0.0));
                float l = length(T); return l > 1e-9 ? T / l : g.bb;
            }
            float Pieces(Seg g, float pxPer)
            {
                float rpx = length(g.C.r) * pxPer, perRad = rpx > 0.25 ? 0.5 / acos(max(1.0 - 0.25 / rpx, -1.0)) : 0.0;
                return clamp(ceil(max(abs(g.th) * perRad, length(g.C.R - g.A.R) * pxPer / 24.0)), 1.0, float(PMAX));
            }

            [instance(32)]
            [maxvertexcount(32)]
            void geom(point v2g IN[1], uint iid : SV_GSInstanceID, inout TriangleStream<g2f> stream)
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
                uint q = (uint)(IN[0].index + 0.5) * 32u + iid, j = q / (TR_KEYS - 1u), s = q % (TR_KEYS - 1u);
                [branch] if (_TrStyle > 0.5 && j < TR_MAX && float(j) < _TrCount)
                {
                    uint id = TracerId(j); float typ = id < 16000u ? 0.0 : (id < 32000u ? 1.0 : 2.0);
                    float oS = length(float3(unity_ObjectToWorld._m00, unity_ObjectToWorld._m10, unity_ObjectToWorld._m20));
                    float focal = 0.5 * _ScreenParams.y * abs(UNITY_MATRIX_P[1][1]) * oS;
                    float2 res = 0.5 * _ScreenParams.xy;
                    float3 eye = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
                    g2f o; UNITY_INITIALIZE_OUTPUT(g2f, o); UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                    Key K0 = LoadKey(j, 0), K1 = LoadKey(j, 1);
                    float dt0 = max(K1.age, 1e-4), len = _TrLen;
                    if (_TrLoops > 0.0) len = (K0.ok ? clamp(ceil(_TrLoops * 6.2831853 / max(K0.w * dt0, 1e-6)), 1.0, float(TR_KEYS - 1u)) : float(TR_KEYS - 1u)) * dt0;
                    float wpx = Width(j) * _TrUnit * focal;
                    [branch] if (s == 0u && _TrHeads > 0.5 && K0.ok)
                    {
                        float3 p = K0.R + K0.r, T = K1.ok ? p - K1.R - K1.r : K0.b; T = dot(T, T) > 1e-12 ? normalize(T) : K0.b;
                        float4 cp = UnityObjectToClipPos(float4(p, 1.0));
                        [branch] if (cp.w > 0.02)
                        {
                            float hs = 0.5 * max(2.0 * wpx / cp.w, 3.0);
                            o.col = CHColorOf(typ, id, length(T - K0.b * dot(T, K0.b)), p) * (_TracerGain * _Bright * CHEarthGlow(typ, p));
                            [unroll] for (uint c = 0u; c < 4u; c++)
                            {
                                float2 d = float2((c & 1u) == 0u ? -1.0 : 1.0, c < 2u ? -1.0 : 1.0);
                                o.pos = float4(cp.xy + d * hs / res * cp.w, cp.zw); o.a = float4(d, 1.0, 5.0); o.T = T; o.view = T;
                                stream.Append(o);
                            }
                            stream.RestartStrip();
                        }
                    }
                    Seg g = LoadSeg(j, s, len);
                    [branch] if (g.ok)
                    {
                        bool band = Band(j); float st = _TrSpread > 1.5 ? (band ? 4.0 : 1.0) : _TrStyle;
                        float n = Pieces(g, focal / max(UnityObjectToClipPos(float4(g.C.R, 1.0)).w, 0.02));
                        Seg h = LoadSeg(j, s + 1u, len);
                        float hn = h.ok ? Pieces(h, focal / max(UnityObjectToClipPos(float4(h.C.R, 1.0)).w, 0.02)) : 1.0;
                        uint nn = (uint)(n + 0.5), nk = nn + (h.ok && nn < PMAX ? 1u : 0u);
                        [loop] for (uint k = 0u; k <= nk; k++)
                        {
                            float e = min(float(k) / n, 1.0), t = 1.0 - e;
                            bool last = k == nk && h.ok;
                            float3 p = Strand(g, t), bb = last ? h.bb : g.bb, T = last ? Tangent(h, 1.0, hn) : Tangent(g, t, n);
                            float4 cp = UnityObjectToClipPos(float4(p, 1.0)), cf = UnityObjectToClipPos(float4(p + T * 0.01, 1.0));
                            [branch] if (cp.w < 0.02 || cf.w < 0.02) stream.RestartStrip();
                            else
                            {
                            float2 sp = cp.xy / cp.w * res, sd = cf.xy / cf.w * res - sp;
                            float2 dir = length(sd) > 1e-6 ? normalize(sd) : float2(1.0, 0.0), nrm = float2(-dir.y, dir.x);
                            float u = saturate(lerp(g.C.age, g.A.age, e) / len);
                            float3 view = normalize(eye - p);
                            float hw = st < 1.5 ? 0.5 * CHPageShare() : 0.5 * wpx / cp.w * (st > 3.5 ? 1.0 : pow(1.0 - u, 0.6));
                            if (st > 3.5) { float3 nb = bb - T * dot(bb, T); hw *= length(nb) > 1e-4 ? max(abs(dot(normalize(nb), view)), 0.06) : 1.0; }
                            float hwd = max(hw, 0.5);
                            float al = hw / hwd * (st < 1.5 ? (1.0 - u) * (1.0 - u) : (st > 3.5 ? 1.0 : pow(1.0 - u, 0.35)));
                            float3 col = CHColorOf(typ, id, length(T - bb * dot(T, bb)), p) * (_TracerGain * _Bright * CHEarthGlow(typ, p));
                            if (band) { float mx = max(col.r, max(col.g, col.b)); col = max(lerp(float3(mx, mx, mx), col, 1.6), 0.0) * 1.8; }
                            o.col = col; o.T = T; o.view = view;
                            float2 off = nrm * (hwd + 1.0) / res * cp.w;
                            o.pos = float4(cp.xy - off, cp.zw); o.a = float4(-(hwd + 1.0), hwd, al, st); stream.Append(o);
                            o.pos = float4(cp.xy + off, cp.zw); o.a = float4(hwd + 1.0, hwd, al, st); stream.Append(o);
                            }
                        }
                    }
                }
            }

            float4 frag(g2f i) : SV_Target
            {
                float3 c = i.col; float cov;
                if (i.a.w > 4.5)
                {
                    float r2 = dot(i.a.xy, i.a.xy);
                    cov = r2 > 1.0 ? 0.0 : (0.55 + 0.45 * sqrt(max(1.0 - r2, 0.0))) * saturate((1.0 - sqrt(r2)) * 4.0);
                }
                else
                {
                    cov = saturate(i.a.y + 0.5 - abs(i.a.x)) * i.a.z;
                    float f = saturate(abs(i.a.x) / max(i.a.y, 1e-3));
                    if (i.a.w > 2.5 && i.a.w < 3.5)
                    {
                        float3 T = normalize(i.T), V = normalize(i.view), Lt = float3(-0.35856858, 0.71713717, 0.59761430);
                        float LT = dot(Lt, T), VT = dot(V, T), dif = sqrt(max(1.0 - LT * LT, 0.0)), nz = sqrt(max(1.0 - f * f, 0.0));
                        float spec = pow(max(dif * sqrt(max(1.0 - VT * VT, 0.0)) - LT * VT, 1e-6), 24.0);
                        c = c * (0.3 + 0.9 * dif * nz) + lerp(c, float3(1.0, 1.0, 1.0), 0.7) * (2.2 * spec * nz * nz * nz);
                    }
                    if (_TrCore > 0.5 && i.a.w > 1.5) { float mx = max(c.r, max(c.g, c.b)); c = lerp(c, float3(mx, mx, mx), saturate(pow(max(1.0 - f, 1e-6), _TrCoreK))); }
                }
                clip(cov - 1e-6);
                c = max(c * cov, 0.0);
                return float4(c, max(c.r, max(c.g, c.b))) * CH_RAW;
            }
            ENDCG
        }
    }
}
