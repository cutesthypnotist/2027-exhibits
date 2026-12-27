Shader "Redisco/Charged/Update"
{
    Properties
    {
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        _N0 ("Coil 0 Axis", Vector) = (1, 0, 0, 0)
        _N1 ("Coil 1 Axis", Vector) = (1, 0, 0, 0)
        _I ("Coil Current", Float) = 1
        _EC ("Earth Center", Vector) = (1.9, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _Dt ("Time Step (s)", Float) = 0.008333333
        _Seed ("Random Seed", Float) = 1
        _Flags ("Test Flags", Float) = 0
        _PitchScale ("Test Pitch Scale", Float) = 1
        _Sab ("Test Error (0 to disable)", Float) = 0
        _PuffHead ("Puff Ring Head", Float) = 0
        _PuffCount ("Puff Count", Float) = 0
        [Enum(Bottle, 0, Earth, 1)] _PuffType ("Puff Type", Float) = 0
        _PuffPos ("Puff Position", Vector) = (0, 0, 0, 0)
        _PuffLead ("Strand Batch Age (1/120 s)", Float) = 0
        _PuffTicks ("Frame Length (1/120 s)", Float) = 1
        _Hold ("Hold State", Float) = 0
        _Reset ("Reset", Float) = 0
        _TestInit ("Test Initial State", Float) = 0
        _DipoleStrength ("Dipole Strength (rad/s)", Float) = 2000
        _DipoleMul ("Dipole Multiplier", Float) = 1
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        _Caustic ("Caustic Sheets", Float) = 0
        _Pulse ("Pulsating Patches", Float) = 0
        [Enum(Off, 0, Aurora, 1, With Belt, 2, With Belt and Bottle, 3)] _SheetOn ("Aurora Sheet", Float) = 0
        _SheetTab ("Sheet Spawn Table", 2D) = "black" {}
        _Oval ("Auroral Oval", Float) = 0
        _TimeScale ("Time Scale", Float) = 1
        _PuffBurst ("Puff Burst Size", Float) = 3000
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 0
        _Count ("Particle Count (x 42,000)", Float) = 1
        [Enum(Boris, 0, Yoshida 4th Order, 4)] _Solver ("Integrator", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 0
        _KillB ("Bottle Kill Radius", Float) = 3.4
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 0
        _FlockK ("Flocking Strength", Float) = 6
        _Disperse ("Dispersion Force", Float) = 0
        _Center ("Centering Force", Float) = 0
        _SeedT ("Seed Period (s)", Float) = 3
        _SeedShare ("Seed Share", Float) = 0.3333333
        _SimT ("Time (s)", Float) = 0
        _Turnover ("Fast Respawn", Float) = 0
        _FlockGrid ("Flock Grid", 2D) = "black" {}
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 1
        _ChainJit ("Strand Spread", Float) = 0.015
        _ChainFrame ("Time (1/120 s)", Float) = 0
        _ChainFrac ("Step Start (1/120 s)", Float) = 0
        _ChainEnd ("Step End (1/120 s)", Float) = 1
        _RowShare ("Row Share", Float) = 0
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        CGINCLUDE
            #include "../../Common/BlitAsCrt.cginc"
            #include "ChargedCommon.cginc"

            float _Dt, _Flags, _PuffHead, _PuffCount, _PuffType, _Hold, _Reset, _TestInit, _TimeScale, _PuffBurst, _PuffLead, _PuffTicks;
            float4 _PuffPos;
            float _RowShare;
            float _Solver, _KillB, _FlockK, _Disperse, _Center, _SeedT, _SeedShare, _Turnover;
            Texture2D<float4> _FlockGrid;

            float4 CHFlockAt(int3 c, int g) { return _FlockGrid.Load(int3(c.x + 32 * (c.z & 7), c.y + 32 * (c.z >> 3) + g, 0)); }

            void CHFlock(float3 x, inout float3 v, float typ, float sg, float dt)
            {
                float3 q = (x - (typ < 0.5 ? 0.5 * (_C0.xyz + _C1.xyz) : _EC.xyz)) / 3.2 + 0.5;
                float3 cf = floor(q * 32.0);
                bool inside = all(cf >= 1.0) && all(cf <= 30.0);
                int3 c = (int3)clamp(cf, 1.0, 30.0);
                int g = typ < 0.5 ? 0 : 128;
                float4 m = CHFlockAt(c, g);
                [branch] if (inside && m.a >= 2.0)
                {
                    float sp = length(v);
                    bool go = true;
                    bool sync = _Flock > 1.5 && abs(_Flock - 3.0) > 0.5 && abs(_Flock - 5.0) > 0.5;
                    [branch] if (sync)
                    {
                        float3 W = CHQmB(x, typ, sg), b = W / max(length(W), 1e-9), e1 = normalize(cross(b, float3(0.31, 0.87, 0.38))), e2 = cross(b, e1);
                        float3 vp = v - b * dot(v, b);
                        float vn = length(vp);
                        go = vn >= 1e-5;
                        if (go)
                        {
                            float phi = atan2(dot(vp, e2), dot(vp, e1)), psi = atan2(m.y, m.x), r = length(m.xy) / m.a;
                            float d = _FlockK * r * sin(psi - phi) * dt;
                            v = b * dot(v, b) + vn * (cos(phi + d) * e1 + sin(phi + d) * e2);
                        }
                    }
                    [branch] if (go && _Disperse + _Center > 0.0)
                    {
                        int3 ex = int3(1, 0, 0), ey = int3(0, 1, 0), ez = int3(0, 0, 1);
                        float3 nearG = float3(CHFlockAt(c + ex, g).a - CHFlockAt(c - ex, g).a, CHFlockAt(c + ey, g).a - CHFlockAt(c - ey, g).a, CHFlockAt(c + ez, g).a - CHFlockAt(c - ez, g).a) / (m.a + 2.0);
                        float3 wideG = float3(0.0, 0.0, 0.0);
                        if (all(c >= 3) && all(c <= 28))
                            wideG = float3(CHFlockAt(c + 3 * ex, g).a - CHFlockAt(c - 3 * ex, g).a, CHFlockAt(c + 3 * ey, g).a - CHFlockAt(c - 3 * ey, g).a, CHFlockAt(c + 3 * ez, g).a - CHFlockAt(c - 3 * ez, g).a) / (m.a + 2.0);
                        v += dt * sp * (_Center * wideG - _Disperse * nearG);
                        v *= sp / max(length(v), 1e-6);
                    }
                }
            }

            void CHStep(int2 px, uint col, out float4 Po, out float4 Vo)
            {
                Po = float4(0.0, 0.0, 0.0, 0.0); Vo = Po;
                uint id = (uint)px.y * CHRowN() + col;
                float idf = float(id);
                float2 size = _CustomRenderTextureInfo.xy;
                float4 P, V;
                [branch] if (_StateSplit > 0.5) { P = _StateP.Load(int3(col, px.y, 0)); V = _StateV.Load(int3(col, px.y, 0)); }
                else
                {
                    P = tex2Dlod(_SelfTexture2D, float4((float2(col * 2u, px.y) + 0.5) / size, 0, 0));
                    V = tex2Dlod(_SelfTexture2D, float4((float2(col * 2u + 1u, px.y) + 0.5) / size, 0, 0));
                }
                uint flags = (uint)_Flags;
                float dt = _Dt * _TimeScale;

                if (_Reset > 0.5)
                {
                    float4 P0, V0;
                    CHInit(id, _TestInit > 0.5, P0, V0);
                    { Po = P0; Vo = V0; return; }
                }
                if (all(P == 0.0) && all(V == 0.0))
                {
                    float4 P0, V0;
                    CHInit(id, _TestInit > 0.5, P0, V0);
                    P = P0; V = V0;
                }
                if (_Hold > 0.5) { Po = P; Vo = V; return; }

                CHS s;
                s.x = P.xyz; s.t = P.w; s.v = V.xyz; s.f = V.w;
                bool pool = CHIsPool(idf);
                float poolN = CHPoolNF();
                float rel = CHMod(idf - CH_POOL0 - _PuffHead + poolN, poolN);
                bool step = false;
                uint cc = 0u, cm = 0u, fc = 0u, cycT = 0u;
                bool chain = false, emit = false;
                float dS = dt;
                [branch] if (_Chains > 0.5 && CHIsActive(idf))
                {
                    chain = CHInChain(id, s.t, cc, cm);
                    CHChainClock(cc, fc, cycT);
                    float a = float(fc) + _ChainFrac, b = float(fc) + _ChainEnd, r = float(cm) / float(CH_CHAIN_R);
                    if (r + float(CH_CHAIN_CYC) < b) { r += float(CH_CHAIN_CYC); cycT += 1u; }
                    emit = chain && r >= a && r < b; if (emit) dS = dt * ((b - r) / (_ChainEnd - _ChainFrac));
                }
                [branch] if (emit)
                {
                    s = CHChainEmit(cc, s.t, cycT, cm);
                    step = true;
                }
                else if (!CHIsActive(idf))
                {
                    s = CHUnborn(s.t);
                }
                else if (!pool && s.f >= 1e8 && !chain)
                {
                    if (s.t > 1.5) s.f = 0.001 + 3.0 * CHRnd4(id, 6u).x; else s = CHSpawn(id, s.t);
                }
                else if (pool && rel < _PuffCount)
                {
                    float batch = _Chains > 0.5 ? floor(rel / 150.0) : 0.0, sh = _Chains > 0.5 ? (_PuffLead - batch) / _PuffTicks : 0.0;
                    s = CHSpawnPuff(id, _PuffType, _PuffPos.xyz, rel - 150.0 * batch, _SimT);
                    if (sh > 0.0) { dS = dt * sh; step = true; }
                }
                else if (s.f > 0.0)
                {
                    bool hold = (flags & 2u) != 0u && s.f > 0.001 && s.f < 1.0e8;
                    if (!hold)
                    {
                        s.f -= dt;
                        if (s.f <= 0.0) s = CHSpawn(id, s.t);
                    }
                }
                else step = true;
                [branch] if (step)
                {
                    float sg = CHSign(id, s.t);
                    float3 B = CHQmB(s.x, s.t, sg);
                    bool yo = _Solver > 3.5;
                    float n = yo ? clamp(ceil(length(B) * dS / 1.2), 1.0, 21.0) : clamp(ceil(length(B) * dS / 0.4), 1.0, 64.0);
                    float h = dS / n;
                    bool hit = false;
                    [loop] for (int i = 0; i < 64; i++)
                    {
                        if (float(i) >= n) break;
                        [branch] if (yo)
                        {
                            CHYoshida(s.x, s.v, s.t, sg, h);
                        }
                        else
                        {
                            s.x += s.v * (0.5 * h);
                            B = CHQmB(s.x, s.t, sg);
                            if (_Sab > 0.5 && _Sab < 1.5)
                            {
                                s.v += cross(s.v, B * h);
                            }
                            else if (_Sab < 1.5 || _Sab > 2.5)
                            {
                                float3 tt = B * (0.5 * h);
                                float3 ss = 2.0 * tt / (1.0 + dot(tt, tt));
                                float3 vp = s.v + cross(s.v, tt);
                                s.v += cross(vp, ss);
                            }
                            s.x += s.v * (0.5 * h);
                        }
                        if ((s.t > 0.5 || _Shared > 0.5) && length(s.x - _EC.xyz) < CH_RE) { hit = true; break; }
                    }
                    if (hit)
                    {
                        s.x = _EC.xyz + normalize(s.x - _EC.xyz) * CH_RE; s.v = float3(0.0, 0.0, 0.0); s.f = CH_FLARE_T;
                    }
                    else
                    {
                        if (!chain && ((_Flock > 1.5 && abs(_Flock - 5.0) > 0.5 && abs(_Flock - 7.0) > 0.5) || _Disperse + _Center > 0.0)) CHFlock(s.x, s.v, s.t, sg, dt);
                        float3 mid = 0.5 * (_C0.xyz + _C1.xyz);
                        float dE = length(s.x - _EC.xyz);
                        bool outside = (flags & 1u) == 0u && (s.t < 0.5 ? length(s.x - mid) > _KillB && (_Shared < 0.5 || dE > 16.0 * CH_RE) : dE > 16.0 * CH_RE);
                        float rate = pool ? 0.0 : (s.t < 0.5 ? 0.08 : (s.t < 1.5 ? 0.03 : 0.05)) + _Turnover;
                        bool churn = !chain && (flags & 1u) == 0u && CHRnd4(id, 5u).x < rate * dt;
                        float seedAt = _SimT / _SeedT + float(id & 63u) / 64.0;
                        float3 bAx = _C1.xyz - _C0.xyz; float bHalf = 0.5 * length(bAx);
                        bool escaped = s.t < 0.5 && abs(dot(s.x - mid, bAx / max(bHalf * 2.0, 1e-6))) > bHalf;
                        float cyc = floor(seedAt + dt / _SeedT);
                        bool released = _Flock > 4.5 && !pool && !chain && (!escaped || _Caustic > 0.5) && cyc != floor(seedAt) && (_Caustic > 0.5 || float(CHPcg(id ^ ((uint)cyc * 2654435761u)) >> 8u) * (1.0 / 16777216.0) < _SeedShare);
                        if (outside || churn || released)
                        {
                            s = CHSpawn(id, s.t);
                        }
                        else
                        {
                            float3 Bn = CHSysB(s.x, s.t);
                            s.f = -(0.001 + length(cross(s.v, Bn)) / (length(s.v) * length(Bn) + 1e-6));
                        }
                    }
                }
                Po = float4(s.x, s.t); Vo = float4(s.v, s.f);
            }

            float4 frag(v2f_customrendertexture IN) : SV_Target
            {
                int2 px = int2(IN.vertex.xy);
                float4 Po, Vo;
                CHStep(px, (uint)px.x >> 1, Po, Vo);
                return (px.x & 1) != 0 ? Vo : Po;
            }

            struct v2f_mrt { float4 vertex : SV_POSITION; };
            v2f_mrt vertCam(appdata_img v)
            {
                v2f_mrt o;
                bool mine = unity_OrthoParams.w > 0.5 && abs(_ScreenParams.x - 0.5 * _CustomRenderTextureInfo.x) < 0.5 && abs(_ScreenParams.y - _CustomRenderTextureInfo.y) < 0.5;
                float ys = _RowShare > 0.0 ? _RowShare : 1.0;
                o.vertex = mine ? float4(v.texcoord.x * 2.0 - 1.0, 1.0 - 2.0 * ys * (1.0 - v.texcoord.y), 0.5, 1.0) : float4(2.0, 2.0, 2.0, 1.0);
                return o;
            }
            struct PV { float4 p : SV_Target0; float4 v : SV_Target1; };
            PV fragMRT(v2f_mrt IN)
            {
                int2 px = int2(IN.vertex.xy);
                PV o;
                CHStep(px, (uint)px.x, o.p, o.v);
                return o;
            }
        ENDCG
        Pass
        {
            Name "Update"
            Tags { "LightMode" = "ChargedBlit" }
            CGPROGRAM
            #pragma vertex CustomRenderTextureVertexShader
            #pragma fragment frag
            #pragma target 4.0
            ENDCG
        }
        Pass
        {
            Name "Update into two targets"
            CGPROGRAM
            #pragma vertex vertCam
            #pragma fragment fragMRT
            #pragma target 4.0
            ENDCG
        }
    }
}
