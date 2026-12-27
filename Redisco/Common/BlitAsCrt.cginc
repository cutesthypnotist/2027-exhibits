#ifndef BLIT_AS_CRT_INCLUDED
#define BLIT_AS_CRT_INCLUDED
#include "UnityCG.cginc"

float4 _CustomRenderTextureInfo;
#define _CustomRenderTextureWidth _CustomRenderTextureInfo.x
#define _CustomRenderTextureHeight _CustomRenderTextureInfo.y
#define _CustomRenderTextureDepth _CustomRenderTextureInfo.z
sampler2D _SelfTexture2D;
float4 _SelfTexture2D_TexelSize;

struct v2f_customrendertexture
{
    float4 vertex : SV_POSITION;
    float3 localTexcoord : TEXCOORD0;
    float3 globalTexcoord : TEXCOORD1;
};

v2f_customrendertexture CustomRenderTextureVertexShader(appdata_img v)
{
    v2f_customrendertexture o;
    o.vertex = UnityObjectToClipPos(v.vertex);
    o.localTexcoord = float3(v.texcoord.xy, 0.0);
    o.globalTexcoord = o.localTexcoord;
    return o;
}
#endif
