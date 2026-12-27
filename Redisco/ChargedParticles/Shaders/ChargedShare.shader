Shader "Redisco/Charged/Share"
{
    Properties
    {
        _MainTex ("Particle State", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _ShareOn ("Enabled", Float) = 0
        _SectionOn ("Cross-Section", Float) = 0
        _HelixOn ("Helices", Float) = 0
        _KeysOn ("Orbit Keys", Float) = 0
        [Enum(Off, 0, Aurora, 1, With Belt, 2, With Belt and Bottle, 3)] _SheetOn ("Aurora Sheet", Float) = 0
        [Enum(Off, 0, Volume, 2, Photochemistry, 3)] _Plate ("Aurora Plate", Float) = 0
        _RedWide ("Red Halo", Float) = 0
        _RaysOn ("Aurora Rays", Float) = 0
        _Caustic ("Caustic Sheets", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        _I ("Coil Current", Float) = 1
        _DipoleStrength ("Dipole Strength (rad/s)", Float) = 2000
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
            CGPROGRAM
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 4.0
            Texture2D<float4> _MainTex;
            float4 frag(v2f_img i) : SV_Target
            {
                float4 P = CHLoadP(_MainTex, int2(i.pos.xy)), r = float4(P.w < 0.5 ? 1.0 : 0.0, 0.0, 0.0, 0.0);
                [branch] if (P.x < 500.0)
                {
                    float3 bc = CH_BQ * CHBottleB(P.xyz), be = CHOM0() * CHDipoleB(P.xyz);
                    r.yzw = _Shared > 0.5 ? bc + be : (P.w < 0.5 ? bc : be);
                    if (_Shared > 0.5) r.x = length(bc) / max(length(bc) + length(be), 1e-9);
                }
                return r;
            }
            ENDCG
        }
    }
}
