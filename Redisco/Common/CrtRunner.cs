using UdonSharp;
using UnityEngine;

namespace Redisco
{
    [UdonBehaviourSyncMode(BehaviourSyncMode.None)]
    public class CrtRunner : UdonSharpBehaviour
    {
        public CustomRenderTexture[] textures;

        void OnEnable() { foreach (CustomRenderTexture t in textures) t.Initialize(); }

        void Update() { foreach (CustomRenderTexture t in textures) t.Update(1); }
    }
}
