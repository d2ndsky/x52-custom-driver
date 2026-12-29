using System;
using System.Collections.Generic;
using System.Linq;
using System.IO;
using System.Reflection;
using X52.CustomDriver.App.ViewModels;
using X52.CustomDriver.Core.Interfaces;
using X52.CustomDriver.Core.Models;
using X52.CustomDriver.Core.Services;

// Exercise the real private entry points with the WPF dispatcher but no windows, USB, vJoy or process watcher.
// Fail on missing members so a refactor cannot silently skip a check.
internal static class DriverChecks
{
    const BindingFlags Instance = BindingFlags.Instance | BindingFlags.NonPublic;
    const BindingFlags Static = BindingFlags.Static | BindingFlags.NonPublic;

    static void Check(bool ok, string description)
    {
        if (!ok) throw new InvalidOperationException(description);
    }

    [STAThread]
    static void Main()
    {
        var app = new System.Windows.Application();
        var directory = Directory.CreateTempSubdirectory("X52-checks-");
        try { Run(Path.Combine(directory.FullName, "profiles.json")); }
        finally
        {
            directory.Delete(true);
            app.Shutdown();
        }
    }

    static void Run(string path)
    {
        var hid = new X52HidService();
        var input = new Replay();
        var output = new Recorder();
        var profiles = new ProfileService(path);
        var vm = new X52ViewModel(input, output, profiles, new SettingsService());
        var console = Assembly.Load("X52.CustomDriver.Console")
            .GetType("X52.CustomDriver.ConsoleHost.Program", true)!;
        console.GetField("_vJoyService", Static)!.SetValue(null, output);
        var buttons = console.GetMethod("UpdateVirtualButtons", Static)!;
        var parse = typeof(X52HidService).GetMethod("ParseReport", Instance)!;
        typeof(X52HidService).GetField("_currentPid", Instance)!.SetValue(hid, 0x075C);

        void Both(X52State state, params int[] expected)
        {
            foreach (var host in new[] {"App", "Console"})
            {
                output.Buttons.Clear();
                if (host == "App") input.Send(state);
                else buttons.Invoke(null, new object[] {state});
                int offset = 32 * (state.CurrentMode - 1);
                string info = $"{host}, mode {state.CurrentMode}";
                Check(output.Buttons.Keys.All(id => id > offset && id <= offset + 32 &&
                    id - offset is not (24 or 25 or 26)), "Reserved or wrong button bank " + info);
                Check(output.Buttons.Where(p => p.Value).Select(p => p.Key).Order()
                    .SequenceEqual(expected), "Wrong pressed buttons " + info);
            }
        }

        for (int mode = 1; mode <= 3; mode++)
        {
            int bank = (mode - 1) * 32;
            var raw = new byte[14];
            raw[10] = (byte)(mode == 1 ? 128 : 0);
            raw[11] = (byte)(mode == 1 ? 0 : mode - 1);
            raw[13] = 255; // noisy nub
            X52State Read() => (X52State)parse.Invoke(hid, new object[] {raw})!;
            var idle = Read();
            Check(idle.CurrentMode == mode, "Wrong mode");
            Both(idle);
            raw[8] = 1;
            raw[10] |= 64;
            raw[11] |= 12;
            Both(Read(), bank + 1, bank + 23, bank + 27, bank + 28);
            raw[8] = 0;
            raw[10] &= 128;
            raw[11] &= 3;
            foreach (var (hat, id) in new[] {(16,29), (80,30), (112,31), (48,32)})
            {
                raw[12] = (byte)hat;
                Both(Read(), bank + id);
            }
            raw[12] = 0;
            Both(Read());
        }
        Both(new X52State());
        Both(new X52State { RawData = new byte[9] });
        foreach (var (x, y, z, t) in new[] {(0,2048,0,255), (1024,1024,512,127), (2048,0,1024,0)})
        {
            var s = new X52State { X=x, Y=y, Z=z, Throttle=t, Rotary1=1, Rotary2=127, Slider=255 };
            output.Axes.Clear();
            input.Send(s);
            Check(output.Axes.SequenceEqual(new[] {x*16,y*16,z*32,(255-t)*128,128,16256,32640}),
                "Wrong App scaling before VJoyService clamping");
        }
        Console.WriteLine("PASS: HID Standard, App + Console buttons, Hat 2, App axes");

        void ExpectXY(int x, int y, int vx, int vy)
        {
            var state = new X52State { X=x, Y=y, Z=321, Throttle=200, Rotary1=1, Rotary2=127, Slider=255 };
            output.Axes.Clear();
            input.Send(state);
            Check(output.Axes.SequenceEqual(new[] {vx, vy, 10272, 7040, 128, 16256, 32640}),
                $"Axes {x}/{y} expected {vx}/{vy}, got {string.Join(",", output.Axes)}");
            Check(state.X == x && state.Y == y, "Changed physical readings");
        }

        Check(ReferenceEquals(vm.CurrentProfile, profiles.ActiveProfile), "Detached startup profile");
        vm.SensitivityX = 0.5;
        ExpectXY(1536,768,20480,12288);
        vm.SensitivityY = 2;
        ExpectXY(1536,768,20480,8192);
        ExpectXY(1024,1024,16384,16384);
        ExpectXY(1023,1025,16368,16416);
        Both(new X52State { RawData = new byte[] {0,0,0,0,0,0,0,0,1,0,128,0} }, 1);

        var reloaded = new ProfileService(path);
        Check(reloaded.ActiveProfile.AxisSettings.SensitivityX == 0.5 &&
              reloaded.ActiveProfile.AxisSettings.SensitivityY == 2, "Slider changes were not saved");
        var original = vm.CurrentProfile;
        var sim = profiles.Profiles.Single(p => p.Name == "MSFS 2020");
        vm.CurrentProfile = sim;
        ExpectXY(1536,768,22928,13104);
        var notified = new HashSet<string?>();
        vm.PropertyChanged += (_, e) => notified.Add(e.PropertyName);
        Check(vm.TryApplySensitivity(sim, "0,75", "1.25"), "Decimal format");
        Check(notified.Contains("SensitivityX") && notified.Contains("SensitivityY"), "Slider refresh");
        ExpectXY(1536,768,22528,11264);
        foreach (var invalid in new[] {"", "0", "0.09", "-1", "3,01", "NaN", "Infinity", "0,1.2", "xyz"})
        {
            Check(!vm.TryApplySensitivity(sim, "2", invalid) &&
                  !vm.TryApplySensitivity(sim, invalid, "2"), "Invalid gain accepted");
            ExpectXY(1536,768,22528,11264);
        }
        Check(profiles.SaveProfiles(), "Could not save edited gains");
        vm.CurrentProfile = original;
        ExpectXY(1536,768,20480,8192);
        var restart = new ProfileService(path);
        var secondInput = new Replay();
        var second = new X52ViewModel(secondInput, output, restart, new SettingsService());
        output.Axes.Clear();
        secondInput.Send(new X52State {X=1536, Y=768});
        Check(output.Axes.Take(2).SequenceEqual(new[] {20480,8192}), "Startup did not apply saved gains");
        var saved = restart.Profiles.Single(p => p.Name == "MSFS 2020").AxisSettings;
        Check(saved.SensitivityX == 0.75 && saved.SensitivityY == 1.25, "Edited profile lost precision");
        profiles.UpdateProfile(new X52Profile { Name="Default",
            AxisSettings = new AxisSettings { SensitivityX=3, SensitivityY=0.1 } });
        ExpectXY(0,2048,0,18016);
        ExpectXY(2048,0,32768,14736);
        ExpectXY(1024,1024,16384,16384);
        Check(vm.TryApplySensitivity(vm.CurrentProfile, "0.1", "3"), "Boundary rejected");
        ExpectXY(2048,0,18016,0);
        ExpectXY(0,2048,14736,32768);

        var axes = new AxisSettings { SensitivityX=0, SensitivityY=9 };
        Check(axes.SensitivityX == 0.1 && axes.SensitivityY == 3, "Clamp malformed profile");
        axes.SensitivityX = double.NaN;
        axes.SensitivityY = double.PositiveInfinity;
        Check(axes.SensitivityX == 1 && axes.SensitivityY == 1, "Nonfinite gain");
        static int Legacy(int position, double gain) =>
            Math.Clamp((int)((position - 1024) * gain + 1024), 0, 2048) * 16;
        for (int step = 10; step <= 300; step++)
        {
            double gx = step / 100.0, gy = (310 - step) / 100.0;
            axes.SensitivityX = gx;
            axes.SensitivityY = gy;
            int lastX = -1, lastY = 32769;
            for (int i = 0; i <= 2048; i++)
            {
                var (x, y) = axes.MapXY(i, 2048 - i);
                if (x != Legacy(i, gx) || y != Legacy(2048 - i, gy) ||
                    x < lastX || y > lastY || (i == 1024 && (x != 16384 || y != 16384)))
                    throw new InvalidOperationException($"XY regression at step {step}, position {i}");
                lastX = x;
                lastY = y;
            }
        }
        Console.WriteLine("PASS: X/Y gain, editor validation, persistence, profile switching and 1192518 axis values");
    }

    sealed class Replay : IHidService
    {
        public event EventHandler<X52State>? OnStateChanged;
        public event EventHandler<string> OnError { add { } remove { } }
        public bool IsConnected => true;
        public void Send(X52State state) => OnStateChanged?.Invoke(this, state);
        public void Initialize() => throw new NotSupportedException();
        public void StartListening() => throw new NotSupportedException();
        public void StopListening() => throw new NotSupportedException();
        public void SetLed(byte ledId, byte state) => throw new NotSupportedException();
        public void SetBrightness(byte brightness) => throw new NotSupportedException();
        public void CalibrateCenter() => throw new NotSupportedException();
        public void ResetCalibration() => throw new NotSupportedException();
    }

    sealed class Recorder : IVJoyService
    {
        public readonly Dictionary<int,bool> Buttons = new();
        public readonly List<int> Axes = new();
        public bool IsAvailable => true;
        public uint DeviceId => 1;
        public string DeviceName => "Test";
        public void SetButton(int id, bool pressed) => Buttons[id] = pressed;
        public void SetAxisX(int v) => Axes.Add(v);
        public void SetAxisY(int v) => Axes.Add(v);
        public void SetAxisZ(int v) => Axes.Add(v);
        public void SetRx(int v) => Axes.Add(v);
        public void SetRy(int v) => Axes.Add(v);
        public void SetRz(int v) => Axes.Add(v);
        public void SetSlider(int v, int index = 0) => Axes.Add(v);
        public bool Initialize(uint id) => throw new NotSupportedException();
        public void Shutdown() => throw new NotSupportedException();
        public void SetDial(int v) => throw new NotSupportedException();
        public void SetButtons(uint v) => throw new NotSupportedException();
    }
}
