#ifndef CHARGED_PICKTEX
#define CHARGED_PICKTEX
Texture2D<float> _PickTex;
uint CHPickOf(uint id) { return (uint)(_PickTex.Load(int3(id % CHRowN(), id / CHRowN(), 0)) * 255.0 + 0.5); }
#endif
