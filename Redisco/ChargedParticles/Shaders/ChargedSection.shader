Shader "Redisco/Charged/Section"
{
    Properties
    {
        _MainTex ("Unused", 2D) = "black" {}
        _FadeK ("Crossing Fade", Float) = 1
        _PunctTau ("Crossing Fade Time (s)", Float) = 1
        _Punct ("Crossing Texture", 2D) = "black" {}
        _IsoOn ("Field Lines", Float) = 1
        _SC ("Section Center", Vector) = (0.25, 1.1, 0, 0)
        _SN ("Section Normal", Vector) = (0, 0, 1, 0)
        _SE1 ("Section X Axis", Vector) = (1, 0, 0, 0)
        _SE2 ("Section Y Axis", Vector) = (0, 1, 0, 0)
        _SView ("Section Half Width", Float) = 4.75
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _N0 ("Coil 0 Axis", Vector) = (1, 0, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        _N1 ("Coil 1 Axis", Vector) = (1, 0, 0, 0)
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            Name "Fade"
            Blend Zero SrcAlpha
            CGPROGRAM
            #include "UnityCG.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 3.0
            float _FadeK;
            float4 frag(v2f_img i) : SV_Target { return float4(0.0, 0.0, 0.0, _FadeK); }
            ENDCG
        }
        Pass
        {
            Name "Panel"
            CGPROGRAM
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 5.0
            #define SEC_SIZE float2(2200.0, 836.0)
            Texture2D<float4> _Punct;
            float4 _SC, _SN, _SE1, _SE2;
            float _SView, _IsoOn;
            struct v2f { float4 pos : SV_POSITION; nointerpolation float4 s0 : TEXCOORD0; nointerpolation float4 s1 : TEXCOORD1; nointerpolation float4 e : TEXCOORD2; };
            float2 Px(float3 p) { float3 q = p - _SC.xyz; return float2(dot(q, _SE1.xyz), dot(q, _SE2.xyz)) * (0.5 * SEC_SIZE.x / _SView) + 0.5 * SEC_SIZE; }
            float LoopPsi(float3 p, float3 c, float3 n)
            {
                float3 q = p - c; float z = dot(q, n), rho = length(q - z * n);
                float al2 = (CH_A - rho) * (CH_A - rho) + z * z, be2 = (CH_A + rho) * (CH_A + rho) + z * z;
                float2 ke = CHEllipKE(al2 / be2);
                return 2.0 * sqrt(be2) * ((1.0 - 2.0 * CH_A * rho / be2) * ke.x - ke.y);
            }
            float4 Chord(float3 c, float3 n)
            {
                float3 m = _SN.xyz - n * dot(_SN.xyz, n); float R = length(m), x = -dot(c - _SC.xyz, _SN.xyz) / (CH_A * max(R, 1e-6)); float4 s = -100.0;
                if (R > 1e-6 && abs(x) <= 1.0) { m /= R; float3 k = cross(n, m) * sqrt(1.0 - x * x); s = float4(Px(c + CH_A * (m * x + k)), Px(c + CH_A * (m * x - k))); }
                return s;
            }
            v2f vert(appdata_img v)
            {
                v2f o;
                o.pos = UnityObjectToClipPos(v.vertex);
                o.s0 = Chord(_C0.xyz, _N0.xyz); o.s1 = Chord(_C1.xyz, _N1.xyz);
                float d = dot(_EC.xyz - _SC.xyz, _SN.xyz); float3 off = abs(_N0.y) < 0.9 ? float3(0.0, 1.0, 0.0) : float3(1.0, 0.0, 0.0);
                o.e = float4(Px(_EC.xyz), sqrt(max(CH_RE * CH_RE - d * d, 0.0)) * 0.5 * SEC_SIZE.x / _SView, 2.0 * LoopPsi(_C0.xyz + normalize(cross(_N0.xyz, off)) * (0.9 * CH_A), _C0.xyz, _N0.xyz));
                return o;
            }
            float Line(float2 p, float4 s)
            {
                float2 d = s.zw - s.xy; float l = max(length(d), 1e-3), t = dot(p - s.xy, d) / (l * l);
                return s.x > -50.0 && t >= 0.0 && t <= 1.0 && abs(dot(p - s.xy, float2(-d.y, d.x))) < 0.5 * max(abs(d.x), abs(d.y)) ? 1.0 : 0.0;
            }
            float Iso(float q) { float w = max(fwidth(q), 1e-9); return 1.0 - smoothstep(0.5 * w, 1.5 * w, abs(frac(q + 0.5) - 0.5)); }
            float4 frag(v2f i) : SV_Target
            {
                float2 px = i.pos.xy, a = (px / SEC_SIZE * 2.0 - 1.0) * _SView * float2(1.0, SEC_SIZE.y / SEC_SIZE.x); float3 p = _SC.xyz + _SE1.xyz * a.x + _SE2.xyz * a.y;
                float2 r2 = px - i.e.xy; float r = length(r2), ring = abs(r - i.e.z) < 0.5 * max(abs(r2.x), abs(r2.y)) / max(r, 1e-3) && i.e.z > 0.0 ? 1.0 : 0.0;
                float3 c = min(_Punct.Load(int3(px, 0)).rgb, 1.0), f = 0.0;
                c = lerp(c, float3(0.75, 0.42, 0.18), max(ring, max(Line(px, i.s0), Line(px, i.s1))));
                float3 mid = 0.5 * (_C0.xyz + _C1.xyz), ax = normalize(_C1.xyz - _C0.xyz), q = p - mid; float z = dot(q, ax), rr = length(q - z * ax);
                float bi = Iso((LoopPsi(p, _C0.xyz, _N0.xyz) + LoopPsi(p, _C1.xyz, _N1.xyz)) / max(i.e.w, 1e-6) * 12.0);
                if (rr < 1.2 && abs(z) < 3.0) f += float3(0.35, 0.6, 1.0) * (bi * (1.0 - smoothstep(1.0, 1.2, rr)));
                float3 d = (p - _EC.xyz) / CH_RE; float er = max(length(d), 1e-3), sl = dot(d, _EN.xyz) / er, L = er / max(1.0 - sl * sl, 1e-6), li = Iso(L * 2.0);
                if (er > 1.0 && L < 8.0) f += float3(1.0, 0.6, 0.25) * (li * (1.0 - smoothstep(6.0, 8.0, L)));
                return float4(saturate(c + f * (0.55 * _IsoOn)), 1.0);
            }
            ENDCG
        }
        Pass
        {
            Name "Empty"
            CGPROGRAM
            #include "UnityCG.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 3.0
            float4 frag(v2f_img i) : SV_Target { return float4(0.0, 0.0, 0.0, 0.0); }
            ENDCG
        }
    }
}
