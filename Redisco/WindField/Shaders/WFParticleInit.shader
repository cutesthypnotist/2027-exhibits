Shader "Redisco/WindField/ParticleInit"
{
    Properties
    {
        _RowD ("First Debris Row", Float) = 478
        _RowB ("First Hail Row", Float) = 494
        _ParticleN ("Particles per Row", Float) = 500
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            CGPROGRAM
            #include "UnityCG.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 4.0
            float _RowD, _RowB, _ParticleN;
            uint wf_pcg(uint v) { uint s = v * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return (w >> 22u) ^ w; }
            float wf_rnd(int2 t, uint frame, uint salt) { return float(wf_pcg(uint(t.x) + wf_pcg(uint(t.y) + wf_pcg(frame + wf_pcg(salt)))) >> 8u) * (1.0 / 16777216.0); }

            float4 frag(v2f_img i) : SV_Target
            {
                float2 size = float2(_ParticleN * 2.0, _ParticleN);
                int2 px = (int2)floor(i.uv * size);
                int x = px.x >> 1, y = px.y, hv = px.x & 1;
                int2 tx = int2(x, y);
                float a = 6.2832 * wf_rnd(tx, 0u, 40u), rad = sqrt(wf_rnd(tx, 0u, 41u));
                float cx = 0.15 + 0.3 * rad * cos(a), cz = 0.10 + 0.3 * rad * sin(a);
                float age = wf_rnd(tx, 0u, 42u) * 5.0, tau = 0.0, py;
                if (y < _RowD) { py = wf_rnd(tx, 0u, 43u) * 1.5; }
                else if (y < _RowB) { py = 0.004; tau = 0.02 + 0.05 * wf_rnd(tx, 0u, 44u); }
                else { py = 0.8 + wf_rnd(tx, 0u, 43u) * 0.5; tau = 0.10 + 0.12 * wf_rnd(tx, 0u, 44u); }
                return hv == 0 ? float4(cx, py, cz, age) : float4(0, 0, 0, tau);
            }
            ENDCG
        }
    }
}
