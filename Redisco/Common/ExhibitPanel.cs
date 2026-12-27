using UdonSharp;
using UnityEngine;
using UnityEngine.UI;
using VRC.SDKBase;

namespace Redisco
{
    [UdonBehaviourSyncMode(BehaviourSyncMode.Manual)]
    public class ExhibitPanel : UdonSharpBehaviour
    {
        public Material[] materials;
        public string[] properties;
        public Slider[] sliders;
        public Toggle[] toggles;
        public Text[] numbers;
        [UdonSynced] float[] values;
        bool showing;

        void Start()
        {
            if (values == null || values.Length != properties.Length)
            {
                values = new float[properties.Length];
                Read();
            }
            Show();
        }

        public void OnUi()
        {
            if (showing) return;
            Networking.SetOwner(Networking.LocalPlayer, gameObject);
            Read();
            RequestSerialization();
            Show();
        }

        public override void OnDeserialization() { Show(); }

        void Read()
        {
            for (int i = 0; i < values.Length; i++) values[i] = sliders[i] != null ? sliders[i].value : toggles[i].isOn ? 1f : 0f;
        }

        void Show()
        {
            if (values == null || values.Length != properties.Length) return;
            showing = true;
            for (int i = 0; i < values.Length; i++)
            {
                materials[i].SetFloat(properties[i], values[i]);
                if (sliders[i] != null) sliders[i].value = values[i];
                else toggles[i].isOn = values[i] > 0.5f;
                if (numbers[i] != null) numbers[i].text = values[i].ToString("0.##");
            }
            showing = false;
        }
    }
}
