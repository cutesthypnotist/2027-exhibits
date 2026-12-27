Shader "Redisco/WindField/CoreUpdate (CRT)"
{
    Properties
    {
        _BaseXZ ("Base (x, z)", Vector) = (0.15, 0.10, 0, 0)
        _AnchorXZ ("Anchor (x, z)", Vector) = (0, 0, 0, 0)
        _Dt ("Time Step (s)", Float) = 0.016666
        _SimTime ("Time (s)", Float) = 0
        _LagRate ("Lag Rate (1/s)", Float) = 32
        _Wobble ("Meander Amplitude", Float) = 0.07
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
            #pragma vertex CustomRenderTextureVertexShader
            #pragma fragment frag
            #pragma target 4.0

            float4 _BaseXZ, _AnchorXZ;
            float _Dt, _SimTime, _LagRate, _Wobble, _Sabotage;

            float2 restPos(float k)
            {
                float t = k / 31.0;
                float2 r = _BaseXZ.xy + (_AnchorXZ.xy - _BaseXZ.xy) * (0.85 * pow(t, 1.5));
                r += _Wobble * t * t * float2(sin(_SimTime * 0.9 + 3.0 * t), cos(_SimTime * 0.7 + 2.0 * t + 1.0));
                return r;
            }

            float4 frag(v2f_customrendertexture i) : SV_Target
            {
                float k = floor(i.localTexcoord.x * 32.0);
                float2 x = tex2Dlod(_SelfTexture2D, float4((k + 0.5) / 32.0, 0.5, 0, 0)).xy;
                float2 target; float rate;
                if (k < 0.5) { target = _BaseXZ.xy; rate = 30.0; }
                else
                {
                    float2 prev = tex2Dlod(_SelfTexture2D, float4((k - 0.5) / 32.0, 0.5, 0, 0)).xy;
                    target = (prev + restPos(k)) - restPos(k - 1.0);
                    rate = _LagRate;
                }
                float a = (int)_Sabotage == 3 ? 1.0 - exp(-rate * _Dt) : min(rate * _Dt, 1.0);
                x += (target - x) * a;
                return float4(x, 0.0, 1.0);
            }
            ENDCG
        }
    }
}
