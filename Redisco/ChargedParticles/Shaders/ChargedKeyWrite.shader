Shader "Redisco/Charged/KeyWrite"
{
    Properties
    {
        _MainTex ("Particle State", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _Back ("Time Offset (s)", Float) = 0
        _ShareTex ("Field Texture", 2D) = "black" {}
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 1
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        _Count ("Particle Count (x 42,000)", Float) = 23.8095
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            CGPROGRAM
            #define CH_KEY_WRITE
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedKeys.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 5.0
            Texture2D<float4> _MainTex, _ShareTex;
            float _Back;
            int4 frag(v2f_img i) : SV_Target
            {
                uint id = CHKeyId((uint)i.pos.y * CHRowN() + (uint)i.pos.x); int2 c = int2(id % CHRowN(), id / CHRowN());
                float4 P = CHLoadP(_MainTex, c), V = CHLoadV(_MainTex, c);
                CHKey k = CHKeyOf(P, V, CHSign(id, P.w) * _ShareTex.Load(int3(c, 0)).yzw);
                k.ok = k.ok && CHKeyIn(id);
                if (k.ok && V.w <= 0.0)
                {
                    float s, q; sincos(k.w * _Back, s, q);
                    k.R -= k.b * (dot(V.xyz, k.b) * _Back); k.r = q * k.r + s * cross(k.b, k.r);
                }
                return CHKeyPack(k, P.w);
            }
            ENDCG
        }
    }
}
