using UdonSharp;
using UnityEngine;

namespace Redisco.WindField
{
    [UdonBehaviourSyncMode(BehaviourSyncMode.None)]
    public class WFPickupRelay : UdonSharpBehaviour
    {
        public UdonSharpBehaviour target;

        public override void OnPickup() { target.SendCustomEvent("RelayPickup"); }
        public override void OnDrop() { target.SendCustomEvent("RelayDrop"); }
        public override void OnPickupUseDown() { target.SendCustomEvent("RelayUse"); }
    }
}
