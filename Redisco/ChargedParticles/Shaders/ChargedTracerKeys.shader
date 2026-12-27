Shader "Redisco/Charged/TracerKeys"
{
    Properties
    {
        _ChainShare ("Strand Share", Float) = 1
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _State ("Particle State", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _Prev ("Previous Frame", 2D) = "black" {}
        [ToggleUI] _Shift ("Shift Rows", Float) = 1
        _TrClear ("Clear Old Rows", Float) = 0
        _StepDt ("Step Length (s)", Float) = 0.008333333
        _TrCount ("Tracer Count", Float) = 48
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        _I ("Coil Current", Float) = 1
        _DipoleStrength ("Dipole Strength (rad/s)", Float) = 300
        _DipoleMul ("Dipole Multiplier", Float) = 1
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        _N0 ("Coil 0 Axis", Vector) = (1, 0, 0, 0)
        _N1 ("Coil 1 Axis", Vector) = (1, 0, 0, 0)
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            Name "Keys"
            CGPROGRAM
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 5.0
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedTracer.cginc"
            Texture2D<float4> _State, _Prev;
            float _Shift, _TrClear, _StepDt;

            float4 Key(uint2 q)
            {
                float4 o = float4(1000.0, 0.0, 0.0, 0.0);
                uint j = q.x >> 1u, id = TracerId(j);
                [branch] if (float(j) < _TrCount)
                {
                    int2 c = int2(id % CHRowN(), id / CHRowN());
                    float4 P = CHLoadP(_State, c), V = CHLoadV(_State, c);
                    [branch] if (P.x < 500.0 && V.w <= 0.0)
                    {
                        float3 W = CHQmB(P.xyz, P.w, CHSign(id, P.w));
                        float w = max(length(W), 1e-6);
                        float3 r = cross(W, V.xyz) / (w * w);
                        o = (q.x & 1u) == 0u ? float4(P.xyz - r, w) : float4(r, PackOct(W / w));
                    }
                }
                return o;
            }

            float4 frag(v2f_img i) : SV_Target
            {
                uint2 q = (uint2)i.pos.xy;
                float4 o;
                if (q.y == 0u) o = q.x < 2u * TR_MAX ? Key(q) : float4(0.0, 0.0, 0.0, 0.0);
                else if (_TrClear > 0.5) o = q.x < 2u * TR_MAX ? float4(1000.0, 0.0, 0.0, 0.0) : float4(1000.0, 0.0, 0.0, 0.0);
                else
                {
                    o = _Prev.Load(int3(q.x, _Shift > 0.5 ? q.y - 1u : q.y, 0));
                    if (q.x >= 2u * TR_MAX) o.x += _StepDt;
                }
                return o;
            }
            ENDCG
        }
    }
}
