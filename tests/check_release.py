"""Portable preflight. Run with Python 3.10+ from any directory."""
from pathlib import Path
import json
import re
import struct
import unittest
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
VER = "1.1.8"
EXE = f"AerakonX52Driver_Setup_v{VER}.exe"
URL = "https://github.com/d2ndsky/x52-custom-driver"
PROJS = [f"X52.CustomDriver.{part}" for part in ("App", "Console", "Core")]

def read(name):
    return (ROOT / name).read_text(encoding="utf-8-sig")

ISS = read("setup.iss")
FLOW = read(".github/workflows/build-installer.yml")
BUILD = read("build_installer.ps1")

class ReleaseChecks(unittest.TestCase):
    def test_metadata(self):
        props = ET.parse(ROOT / "Directory.Build.props")
        self.assertEqual(props.findtext(".//Version"), VER)
        self.assertEqual(props.findtext(".//RepositoryUrl"), URL)
        self.assertIn(f'#define MyAppVersion "{VER}"', ISS)
        self.assertIn(f'#define MyAppURL "{URL}"', ISS)
        self.assertIn("AppSupportURL={#MyAppURL}/issues", ISS)
        self.assertIn("AppUpdatesURL={#MyAppURL}/releases", ISS)
        base = re.search(r"(?m)^OutputBaseFilename=(.+)$", ISS)[1]
        self.assertEqual(base.replace("{#MyAppVersion}", VER) + ".exe", EXE)

    def test_docs(self):
        for path in ["README.md", "INSTRUCTIONS.txt", f"docs/RELEASE-v{VER}.md"]:
            doc = read(path)
            self.assertIn(VER, doc)
            self.assertIn("Desktop Runtime", doc)
            self.assertIn("vJoy", doc)
            self.assertIn("#1", doc)
            self.assertNotIn("github.com/aera/", doc)
            if path.endswith(".md"):
                self.assertIn(EXE, doc)
                self.assertIn(".sha256", doc)
                self.assertIn("Español", doc)
                self.assertIn("English", doc)
        self.assertIn(URL + "/releases", read("README.md"))
        self.assertIn(URL + "/issues/2", read(f"docs/RELEASE-v{VER}.md"))

    def test_sdk_and_packages(self):
        sdk = json.loads(read("global.json"))["sdk"]
        self.assertEqual(sdk["version"], "10.0.405")
        self.assertEqual(sdk["rollForward"], "disable")
        config = ET.parse(ROOT / "NuGet.Config")
        self.assertIsNotNone(config.find("packageSources/clear"))
        self.assertEqual([n.get("value") for n in config.findall("packageSources/add")],
                         ["https://api.nuget.org/v3/index.json"])
        for proj in PROJS:
            tree = ET.parse(ROOT / proj / (proj + ".csproj"))
            self.assertEqual(tree.findtext(".//TargetFramework"), "net10.0-windows")
            expected = {"CoreDX.vJoy.Wrapper": "[1.2.3]"}
            if proj.endswith(".Core"):
                expected["hidlibrary"] = "[3.3.40]"
            self.assertEqual({e.get("Include"): e.get("Version") for e in
                              tree.findall(".//PackageReference")}, expected)
        test = ET.parse(ROOT / "tests/DriverChecks/DriverChecks.csproj")
        self.assertEqual({Path(p.get("Include")).stem for p in test.findall(".//ProjectReference")}, set(PROJS))
        for ref in test.findall(".//ProjectReference"):
            self.assertTrue((ROOT / "tests/DriverChecks" / ref.get("Include")).is_file())

    def test_windows_assets(self):
        icon = (ROOT / "X52.CustomDriver.App/app.ico").read_bytes()
        reserved, kind, count = struct.unpack_from("<HHH", icon)
        self.assertEqual((reserved, kind), (0, 1))
        self.assertGreater(count, 0)
        for i in range(count):
            size, start = struct.unpack_from("<II", icon, 14 + i*16)
            self.assertGreater(size, 0)
            self.assertLessEqual(start + size, len(icon))
        for path in (ROOT / "X52.CustomDriver.App").glob("*.xaml"):
            ET.parse(path)
        self.assertIn("{Binding DriverTitle}", read("X52.CustomDriver.App/MainWindow.xaml"))
        for path in ["X52.CustomDriver.App/ViewModels/X52ViewModel.cs", "X52.CustomDriver.Console/Program.cs"]:
            self.assertIn("Assembly.GetName().Version!.ToString(3)", read(path))
        self.assertNotIn(":\\users\\", read("X52.CustomDriver.Core/Services/VJoyService.cs").lower())

    def test_iss_files(self):
        for name in ("INSTRUCTIONS.txt", "setup.iss"):
            self.assertTrue((ROOT / name).read_bytes().startswith(b"\xef\xbb\xbf"))
        self.assertIn("ArchitecturesAllowed=x64os", ISS)
        self.assertIn("PrivilegesRequired=lowest", ISS)
        self.assertIn("AppId={{D3F7D5C2-4E8F-4B9A-9C7D-2E5F8A1B3C4D}}", ISS)
        self.assertNotIn("uninsdeletekey", ISS.lower())
        self.assertNotIn("RegDeleteKey", ISS)
        self.assertIn("skipifsilent", ISS)
        sources = re.findall(r'(?m)^Source: "([^"]+)"', ISS)
        for name in ("LICENSE", "THIRD-PARTY-NOTICES.txt", "INSTRUCTIONS.txt"):
            self.assertIn(name, sources)
            self.assertGreater((ROOT / name).stat().st_size, 50)
        for macro, kind in [("BuildPath","App"), ("ConsoleBuildPath","Console")]:
            self.assertIn(f'#define {macro} ".artifacts\\publish\\{kind}"', ISS)
            self.assertEqual(sources.count("{#" + macro + "}\\*"), 1)
        self.assertIn('DestDir: "{app}\\Diagnostics"', ISS)

    def test_build(self):
        for token in ("win-x64", "--locked-mode", "--no-restore", "DriverChecks.dll",
                      "Invoke-DotNet publish", "PublishSingleFile=false", "SelfContained=false",
                      "x64\\vJoyInterface.dll", "x64\\vJoyInterfaceWrap.dll", "Assert-X64",
                      "CoreDX.vJoy.Wrapper.dll", "HidLibrary.dll", "ISCC.exe", "Get-FileHash"):
            self.assertIn(token, BUILD)
        # PowerShell splits unquoted -p: arguments when calling a script function.
        self.assertIn("'-p:PublishSingleFile=false'", BUILD)
        self.assertNotRegex(BUILD, r"(?m)^ +Invoke-DotNet .* -p:")
        self.assertRegex(BUILD, r"\$expected = '[0-9a-f]{64}'")
        self.assertLess(BUILD.index("Get-FileHash $setup"), BUILD.index("Start-Process"))
        self.assertLess(BUILD.index("DriverChecks.dll"), BUILD.index("& $iscc"))

    def test_sensitivity_wiring(self):
        vm = read("X52.CustomDriver.App/ViewModels/X52ViewModel.cs")
        self.assertIn("CurrentProfile.AxisSettings.MapXY(e.X, e.Y)", vm)
        self.assertIn("UpdateVJoy(e, vX, vY);", vm)
        for axis in "XY":
            self.assertIn(f"_vJoyService.SetAxis{axis}(v{axis});", vm)
            self.assertIn(f"int v{axis} = state.{axis} * 16;", read("X52.CustomDriver.Console/Program.cs"))
        sliders = [e for e in ET.parse(ROOT / "X52.CustomDriver.App/MainWindow.xaml").iter()
                   if e.tag.endswith("}Slider") and "Sensitivity" in e.get("Value", "")]
        self.assertEqual(len(sliders), 2)
        for axis, slider in zip("XY", sliders):
            self.assertIn(f"Sensitivity{axis}, Mode=TwoWay", slider.get("Value"))
            self.assertEqual((slider.get("Minimum"), slider.get("Maximum")), ("0.1", "3.0"))

    def test_gain_contract(self):
        model = read("X52.CustomDriver.Core/Models/X52Profile.cs")
        self.assertIn("(ScaleXY(x, SensitivityX), ScaleXY(y, SensitivityY))", model)
        self.assertIn("MinGain = 0.1, MaxGain = 3.0", model)
        self.assertIn("double.IsFinite(value)", model)
        self.assertIn("1024.0 + (position - 1024.0) * gain", model)
        self.assertIn("(int)Math.Clamp(scaled, 0.0, 2048.0) * 16", model)
        self.assertIn("NumberStyles.AllowDecimalPoint", model)
        self.assertIn("Replace(',', '.')", model)

    def test_profile_sensitivity(self):
        vm = read("X52.CustomDriver.App/ViewModels/X52ViewModel.cs")
        editor = read("X52.CustomDriver.App/MappingEditorWindow.xaml.cs")
        startup = read("X52.CustomDriver.App/App.xaml.cs")
        self.assertIn("_currentProfile = profileService.ActiveProfile;", vm)
        self.assertLess(startup.index("new X52ViewModel("), startup.index("StartWatcher()"))
        self.assertIn("TryApplySensitivity(profile, SensitivityXBox.Text, SensitivityYBox.Text)", editor)
        self.assertLess(vm.index("TryParseGain(yText"), vm.index("profile.AxisSettings.SensitivityX = x;"))
        self.assertNotIn('ToString("0.0")', editor)
        for path in ["README.md", "INSTRUCTIONS.txt", f"docs/RELEASE-v{VER}.md"]:
            self.assertIn("0,1×", read(path))
            self.assertIn("3.0×", read(path))

    def test_workflow(self):
        self.assertRegex(FLOW, r"(?m)^on:\n  push:\n    branches: \[ci/x52-1\.1\.8-windows\]\n\npermissions:\n  contents: read\n")
        self.assertNotRegex(FLOW, r"(?i)contents: write|gh release|git push|create-release|secrets\.")
        self.assertIn("persist-credentials: false", FLOW)
        actions = re.findall(r"uses:\s+(\S+)", FLOW)
        self.assertEqual(len(actions), 2)
        for action in actions:
            self.assertRegex(action, r"^actions/(checkout|setup-dotnet)@[a-f0-9]{40}$")
        self.assertLess(FLOW.index("Compare-Builds.ps1"), FLOW.index("Test-Installer.ps1"))
        self.assertNotIn("upload-artifact", FLOW)
        self.assertIn("run: ./tests/Test-Installer.ps1", FLOW)
        self.assertIn(EXE, read("tests/Test-Installer.ps1"))

if __name__ == "__main__":
    unittest.main(verbosity=2)
