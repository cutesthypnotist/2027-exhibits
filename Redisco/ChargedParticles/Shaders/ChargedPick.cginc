#ifndef CHARGED_PICK
#define CHARGED_PICK
struct appdata { float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
struct v2g { float index : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO_EYE_INDEX };
struct pcf_t { float tess[2] : SV_TessFactor; uint mask : TEXCOORD1; };
struct d2g { float index : TEXCOORD0; float on : TEXCOORD1; UNITY_VERTEX_OUTPUT_STEREO_EYE_INDEX };
v2g vert(appdata v)
{
    v2g o;
    UNITY_SETUP_INSTANCE_ID(v);
    UNITY_INITIALIZE_OUTPUT(v2g, o);
    UNITY_INITIALIZE_OUTPUT_STEREO_EYE_INDEX(o);
    o.index = v.uv.x + 2048.0 * v.uv.y;
    return o;
}
pcf_t pcf(InputPatch<v2g, 1> ip)
{
    pcf_t o;
    UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(ip[0]);
    float3 eye = CHEyeObj();
    uint id0 = (uint)(ip[0].index + 0.5) * 32u, mask = 0u;
    [loop] for (uint k = 0u; k < 32u; k++) if (Drawn(id0 + k, eye)) mask |= 1u << k;
    o.mask = mask;
    o.tess[0] = (float)((countbits(mask) + 3u) >> 2);
    o.tess[1] = 3.0;
    return o;
}
[domain("isoline")] [partitioning("integer")] [outputtopology("point")] [outputcontrolpoints(1)] [patchconstantfunc("pcf")]
v2g hull(InputPatch<v2g, 1> ip, uint i : SV_OutputControlPointID) { return ip[0]; }
[domain("isoline")]
d2g dom(pcf_t pc, float2 dl : SV_DomainLocation, const OutputPatch<v2g, 1> ip)
{
    d2g o;
    UNITY_INITIALIZE_OUTPUT(d2g, o);
    UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(ip[0]);
    UNITY_INITIALIZE_OUTPUT_STEREO_EYE_INDEX(o);
    uint n = countbits(pc.mask), lines = (n + 3u) >> 2;
    uint k = (uint)(dl.y * (float)lines + 0.5) * 4u + (uint)(dl.x * 3.0 + 0.5), lo = 0u;
    [unroll] for (uint st = 16u; st > 0u; st >>= 1u) { uint mid = lo + st; if (mid <= 31u && countbits(pc.mask & ((1u << mid) - 1u)) <= k) lo = mid; }
    o.index = (float)((uint)(ip[0].index + 0.5) * 32u + lo);
    o.on = k < n ? 1.0 : 0.0;
    return o;
}
#endif
