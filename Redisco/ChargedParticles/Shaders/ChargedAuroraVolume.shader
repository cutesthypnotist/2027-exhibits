Shader "Redisco/Charged/AuroraVolume"
{
    Properties
    {
        _PlateTex ("Plate Texture", 2D) = "black" {}
        _ChemTex ("Photochemistry Texture", 2D) = "black" {}
        _PlateNorm ("Profile Normalization", 2D) = "black" {}
        [Enum(Off, 0, Volume, 2, Photochemistry, 3)] _Plate ("Aurora Plate", Float) = 2
        _PlateGain ("Plate Brightness", Float) = 10
        _ToneK ("Tone Gain", Float) = 1.5
        [Enum(None, 0, Exponential, 1, Mean Hue, 2, Local, 3, Log Density, 4, Screen, 5)] _ToneMode ("Tone Curve", Float) = 1
        _ToneW ("White Point", Float) = 16
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+404" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Pass
        {
            Name "Aurora volume"
            Cull Front ZWrite Off ZTest LEqual
            Blend OneMinusDstColor One
            ColorMask RGB
            CGPROGRAM
            #pragma target 5.0
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_instancing
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedLook.cginc"
            #include "ChargedPlate.cginc"
            #include "ChargedTone.cginc"
            Texture2D<float4> _PlateTex, _ChemTex; SamplerState sampler_PlateTex, sampler_ChemTex;
            float _Plate, _PlateGain;
            struct appdata { float4 vertex : POSITION; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2f { float4 pos : SV_POSITION; float3 vo : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO };
            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                float3 p = _EC.xyz + v.vertex.xyz;
                o.pos = UnityObjectToClipPos(float4(p, 1.0)); o.vo = p;
                return o;
            }
            float4 Slice(float2 uv, int k)
            {
                float2 t = float2((float(k & 7) + clamp(uv.x, 0.5 / 256.0, 1.0 - 0.5 / 256.0)) / 8.0, (float(k >> 3) + clamp(uv.y, 0.5 / 128.0, 1.0 - 0.5 / 128.0)) / 4.0);
                return _ChemTex.SampleLevel(sampler_ChemTex, t, 0);
            }
            float4 frag(v2f i) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                float3 eye = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz, o = eye - _EC.xyz, d = normalize(i.vo - eye), nrm = normalize(_EN.xyz);
                float R1 = CH_RE * 1.35, b = dot(o, d), h1 = b * b - (dot(o, o) - R1 * R1), h0 = b * b - (dot(o, o) - CH_RE * CH_RE);
                clip(h1 - 1e-9);
                float s1 = sqrt(max(h1, 0.0)), t0 = max(-b - s1, 0.0), t1 = -b + s1, tg = -b - sqrt(max(h0, 0.0));
                if (h0 > 0.0 && tg > 0.0) t1 = min(t1, tg);
                clip(t1 - t0 - 1e-6);
                float ds = (t1 - t0) / 48.0; float3 acc = float3(0.0, 0.0, 0.0);
                [loop] for (int k = 0; k < 48; k++)
                {
                    float3 q = o + d * (t0 + (float(k) + 0.5) * ds);
                    float z = (length(q) / CH_RE - 1.0) / 0.35 * 400.0; float2 uv = CHPlateUV(q, nrm);
                    [branch] if (_Plate > 2.5)
                    {
                        float f = clamp((z - 80.0) / 10.0 - 0.5, 0.0, 31.0); int k0 = int(floor(f));
                        float4 n = lerp(Slice(uv, k0), Slice(uv, min(k0 + 1, 31)), f - float(k0));
                        acc += z < 80.0 ? float3(0.0, 0.0, 0.0) : float3(CH_A630 * n.r, CH_AS * n.g, n.a);
                    }
                    else
                    {
                        float4 I = _PlateTex.SampleLevel(sampler_PlateTex, uv, 0);
                        float zp = I.b > 1e-6 ? clamp(I.a / max(I.b, 1e-6), 80.0, 250.0) : 130.0;
                        acc += I.rgb * float3(AurY630(z), smoothstep(80.0, 105.0, z), 1.0) * AurDep(z, zp) * CHPlateNorm(zp);
                    }
                }
                float3 col = max(CHPlateCol(acc) * (ds * 400.0 / (0.35 * CH_RE) * 0.02 * _PlateGain), 0.0);
                clip(max(col.r, max(col.g, col.b)) - 1e-7);
                return float4(ToneLine(i.pos.xy, col), 0.0);
            }
            ENDCG
        }
    }
}
