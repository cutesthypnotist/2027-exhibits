using UdonSharp;
using UnityEngine;

namespace Redisco.Charged
{
    [UdonBehaviourSyncMode(BehaviourSyncMode.None)]
    public class ChPickupRelay : UdonSharpBehaviour
    {
        public UdonSharpBehaviour target;
        public int index;

        public override void OnPickup() { target.SetProgramVariable("relayIndex", index); target.SendCustomEvent("RelayPickup"); }
        public override void OnDrop() { target.SetProgramVariable("relayIndex", index); target.SendCustomEvent("RelayDrop"); }
        public override void OnPickupUseDown() { target.SetProgramVariable("relayIndex", index); target.SendCustomEvent("RelayUse"); }
        public override void OnPickupUseUp() { target.SetProgramVariable("relayIndex", index); target.SendCustomEvent("RelayUseUp"); }
    }
}
