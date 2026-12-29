using System.Collections.ObjectModel;
using System.Globalization;
using System.Collections.Generic;

namespace X52.CustomDriver.Core.Models
{
    public class X52Profile
    {
        public string Name { get; set; } = "Default";
        public string? ProcessName { get; set; } // e.g. "DCS", "FlightSimulator"
        public ObservableCollection<ButtonMapping> Mappings { get; set; } = new();
        private AxisSettings _axes = new();
        public AxisSettings AxisSettings
        {
            get => _axes;
            set => _axes = value ?? new AxisSettings();
        }
    }

    public class ButtonMapping
    {
        public string ButtonName { get; set; } = ""; // e.g. "Trigger", "ButtonD"
        public bool EnableVJoy { get; set; } = true;
        public List<string>? KeySequence { get; set; } // e.g. ["LSHIFT", "G"]
        public bool IsToggle { get; set; } = false;
        public int Mode { get; set; } = 0; // 0 = All, 1, 2, 3

        [System.Text.Json.Serialization.JsonIgnore]
        public string KeySequenceString
        {
            get => KeySequence != null ? string.Join("+", KeySequence) : "";
            set
            {
                if (string.IsNullOrWhiteSpace(value)) KeySequence = null;
                else KeySequence = new List<string>(value.Split('+', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries));
            }
        }
    }

    public class AxisSettings
    {
        private const double MinGain = 0.1, MaxGain = 3.0;
        private double _x = 1.0, _y = 1.0;
        public double SensitivityX { get => _x; set => _x = LimitGain(value); }
        public double SensitivityY { get => _y; set => _y = LimitGain(value); }

        private static double LimitGain(double value) =>
            double.IsFinite(value) ? Math.Clamp(value, MinGain, MaxGain) : 1.0;

        public static bool TryParseGain(string text, out double gain) =>
            double.TryParse(text.Trim().Replace(',', '.'), NumberStyles.AllowDecimalPoint,
                CultureInfo.InvariantCulture, out gain) && gain >= MinGain && gain <= MaxGain;

        // Preserve the 1.1.7 order: scale about neutral, truncate to a stick step, then convert.
        private static int ScaleXY(int position, double gain)
        {
            double scaled = 1024.0 + (position - 1024.0) * gain;
            return (int)Math.Clamp(scaled, 0.0, 2048.0) * 16;
        }

        public (int X, int Y) MapXY(int x, int y) =>
            (ScaleXY(x, SensitivityX), ScaleXY(y, SensitivityY));

        public double DeadzoneZ { get; set; } = 40;
        public bool InvertThrottle { get; set; } = false;
    }
}
