Shader "Redisco/WindField/ParticleUpdate (CRT)"
{
    Properties
    {
        _CoreTex ("Core Curve (32 x 1)", 2D) = "black" {}
        _Dt ("Time Step (s)", Float) = 0.016666
        _SimTime ("Time (s)", Float) = 0
        _FrameI ("Frame Index", Float) = 0
        _Strength ("Strength", Float) = 1
        _Gust ("Gust Amplitude", Float) = 0.12
        _TauScale ("Debris Weight", Float) = 1
        _WalkAmp ("Dust Random Walk", Float) = 0.006
        _Swirl ("Swirl", Float) = 1
        _RcScale ("Core Radius Scale", Float) = 1
        _RowD ("First Debris Row", Float) = 478
        _RowB ("First Hail Row", Float) = 494
        _ParticleN ("Particles per Row", Float) = 500
        _Sabotage ("Test Error (0 to disable)", Float) = 0
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            Name "Update"
            CGPROGRAM
            #include "UnityCustomRenderTexture.cginc"
            #include "WFCommon.cginc"
            #pragma vertex CustomRenderTextureVertexShader
            #pragma fragment frag
            #pragma target 4.0

            float4 ReadState(int x, int y, int half_)
            {
                float2 size = _CustomRenderTextureInfo.xy;
                return tex2Dlod(_SelfTexture2D, float4((float2(x * 2 + half_, y) + 0.5) / size, 0, 0));
            }

            float4 frag(v2f_customrendertexture i) : SV_Target
            {
                float2 size = _CustomRenderTextureInfo.xy;
                int2 px = (int2)floor(i.localTexcoord.xy * size);
                int x = px.x >> 1, y = px.y, hv = px.x & 1;
                int2 tx = int2(x, y);
                int kind = wf_kindOfRow((float)y);
                float4 P = ReadState(x, y, 0), V = ReadState(x, y, 1);
                bool dead = wf_isDead(P.xyz, P.w, wf_lifeOf(tx, kind), kind);
                float4 outP, outV;
                if (kind == 0)
                {
                    outV = float4(dead ? float3(0, 0, 0) : wf_wind(P.xyz, _SimTime), 0.0);
                    if (dead) outP = float4(wf_spawnPos(tx, 0), 0.0);
                    else
                    {
                        float3 p = P.xyz;
                        float h = 0.5 * _Dt;
                        [unroll] for (int s = 0; s < 2; s++)
                        {
                            float3 k1 = wf_wind(p, _SimTime + float(s) * h);
                            float3 k2 = wf_wind(p + 0.5 * h * k1, _SimTime + (float(s) + 0.5) * h);
                            p += h * k2;
                        }
                        uint f = (uint)_FrameI;
                        p += (float3(wf_rnd(tx, f, 20u), wf_rnd(tx, f, 21u), wf_rnd(tx, f, 22u)) - 0.5) * _WalkAmp * sqrt(_Dt * 60.0);
                        p.y = max(p.y, WF_GROUND);
                        outP = float4(p, P.w + _Dt);
                    }
                }
                else
                {
                    outV = float4(wf_debrisVel(P.xyz, V.xyz, V.w, tx, dead), V.w);
                    if (dead) outP = float4(wf_spawnPos(tx, kind), 0.0);
                    else
                    {
                        float3 p = P.xyz + wf_debrisVel(P.xyz, V.xyz, V.w, tx, false) * _Dt;
                        p.y = max(p.y, WF_GROUND);
                        outP = float4(p, P.w + _Dt);
                    }
                }
                return hv == 0 ? outP : outV;
            }
            ENDCG
        }
    }
}
