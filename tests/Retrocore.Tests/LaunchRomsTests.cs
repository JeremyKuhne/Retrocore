// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The rule machines choose their ROMs by: <c>roms</c>, then <c>romDirectory</c>, the machine's
///  variable and the cache's folder for the dumps, else the SDK's build.
/// </summary>
[TestClass]
public sealed class LaunchRomsTests
{
    /// <summary>
    ///  <c>auto</c> takes a named folder's dumps, else the cache's when they load, else the SDK's build; <c>sdk</c>
    ///  always builds; <c>dumps</c> refuses without them; and a named folder must hold them.
    /// </summary>
    [TestMethod]
    public void ChoosesDumpsOrTheSdk()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        string variable = $"RETROCORE_TEST_ROMS_{Guid.NewGuid():N}";
        string named = Path.Join(root, "named");
        string cached = Path.Join(root, "cache", "test-roms", "extract");
        Directory.CreateDirectory(named);
        try
        {
            File.WriteAllText(Path.Join(named, "chip"), "");
            Choose([], root).Should().Be(("sdk", null), "no folder in the cache");
            Choose(new() { ["romDirectory"] = named }, root).Should().Be(("dumps", named));
            Choose(new() { ["romDirectory"] = "  " }, root).Should().Be(("sdk", null), "a blank romDirectory");
            Choose(new() { ["romDirectory"] = named, ["roms"] = "sdk" }, root).Should().Be(("sdk", null));

            Environment.SetEnvironmentVariable(variable, named);
            Choose([], root).Should().Be(("dumps", named), "the variable names them");
            Choose(new() { ["romDirectory"] = "" }, root).Should().Be(("dumps", named), "a blank romDirectory");
            Environment.SetEnvironmentVariable(variable, value: null);

            // The variable over the cache's folder, and roms over both.
            Directory.CreateDirectory(cached);
            File.WriteAllText(Path.Join(cached, "chip"), "");
            Environment.SetEnvironmentVariable(variable, named);
            Choose([], root).Should().Be(("dumps", named), "the variable before the cache");
            Choose(new() { ["roms"] = "dumps" }, root).Should().Be(("dumps", named));
            Choose(new() { ["roms"] = "sdk" }, root).Should().Be(("sdk", null));
            Environment.SetEnvironmentVariable(variable, value: null);
            File.Delete(Path.Join(cached, "chip"));

            // The cache's folder: its dumps when they load, else the SDK's build, which dumps refuses.
            Directory.CreateDirectory(cached);
            Choose([], root).Should().Be(("sdk", null), "the cache's folder holds no set");
            Action refused = () => Choose(new() { ["roms"] = "dumps" }, root);
            refused.Should().Throw<ArgumentException>().WithMessage("chip is missing");
            File.WriteAllText(Path.Join(cached, "chip"), "");
            Choose([], root).Should().Be(("dumps", cached));
            Choose(new() { ["roms"] = "dumps" }, root).Should().Be(("dumps", cached));
            Directory.Delete(Path.Join(root, "cache"), recursive: true);

            Action none = () => Choose(new() { ["roms"] = "dumps" }, root);
            string noDumps = $"roms is dumps, but there are none: set romDirectory or {variable}, *";
            none.Should().Throw<ArgumentException>().WithMessage(noDumps);
            Action missing = () => Choose(new() { ["romDirectory"] = root }, root);
            missing.Should().Throw<ArgumentException>().WithMessage("chip is missing");
            Action unknown = () => Choose(new() { ["roms"] = "rom" }, root);
            unknown.Should().Throw<ArgumentException>().WithMessage("roms must be auto, sdk or dumps.");
        }
        finally
        {
            Environment.SetEnvironmentVariable(variable, value: null);
            Directory.Delete(root, recursive: true);
        }

        // A folder with a file named chip holds the set; the SDK's build is the word sdk.
        (string Roms, string? Directory) Choose(JsonObject args, string root) => LaunchRoms.Choose(
            args,
            variable,
            "test-roms/extract",
            directory => File.Exists(Path.Join(directory, "chip"))
                ? "dumps"
                : throw new ArgumentException("chip is missing"),
            () => "sdk",
            Path.Join(root, "cache"));
    }

    /// <summary>
    ///  The cache's folder is any path under the cache, such as a machine's set's folder, and a chip there that is
    ///  missing or cannot be read falls back to the SDK's build under <c>auto</c>, through <see cref="LaunchRoms.Load"/>.
    /// </summary>
    [TestMethod]
    public void FallsBackFromAChipTheCacheCannotLoad()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        string variable = $"RETROCORE_TEST_ROMS_{Guid.NewGuid():N}";
        string cached = Path.Join(root, "test-roms", "mame", "set");
        Directory.CreateDirectory(cached);
        try
        {
            string chip = Path.Join(cached, "chip.bin");
            Choose("auto").Should().Be(("sdk", null), "the chip is missing");
            Action missing = () => Choose("dumps");
            missing.Should().Throw<ArgumentException>().WithMessage("chip.bin is missing; romDirectory needs the test set.");

            File.WriteAllBytes(chip, new byte[3]);
            Choose("auto").Should().Be(("sdk", null), "the chip is the wrong size");
            Action wrong = () => Choose("dumps");
            wrong.Should().Throw<ArgumentException>().WithMessage("romDirectory's chips cannot be read: chip.bin is 3 bytes.");

            // A size the ROMs' constructor refuses, and a folder that is not there, say what is wrong.
            Action refused = () => LaunchRoms.Load(WrongSize, "the test set");
            string size = "romDirectory's chips cannot be read: BASIC is 8,192 bytes.*";
            refused.Should().Throw<ArgumentException>().WithMessage(size);
            string gone = Path.Join(root, "gone");
            Action folder = () => LaunchRoms.Load(() => File.ReadAllBytes(Path.Join(gone, "chip.bin")), "the test set");
            folder.Should().Throw<ArgumentException>().WithMessage($"romDirectory's chips cannot be read: *{gone}*");

            File.WriteAllBytes(chip, new byte[2]);
            Choose("auto").Should().Be(("dumps", cached));
            LaunchRoms.Folder([], variable, "test-roms/mame/set", root).Should().Be(cached);
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }

        static string WrongSize() => throw new ArgumentException("BASIC is 8,192 bytes.", "basic");

        (string Roms, string? Directory) Choose(string roms) => LaunchRoms.Choose(
            new() { ["roms"] = roms },
            variable,
            "test-roms/mame/set",
            directory => LaunchRoms.Load(
                () => File.ReadAllBytes(Path.Join(directory, "chip.bin")) is { Length: 2 }
                    ? "dumps"
                    : throw new InvalidDataException("chip.bin is 3 bytes."),
                "the test set"),
            () => "sdk",
            root);
    }

    /// <summary>
    ///  <c>roms</c> <c>sdk</c> builds the Apple III's and the Apple-1's ROMs from the SDK's sources, even with a
    ///  <c>romDirectory</c> that, holding no chips, refuses the launch without it, and the Machine view's ROM row says
    ///  so.
    /// </summary>
    [TestMethod]
    public void SdkForcesTheBuildOnTheAppleIIIAndApple1()
    {
        string empty = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        Directory.CreateDirectory(empty);
        try
        {
            Action apple3 = () => Apple3DebugTarget.Launch(new() { ["romDirectory"] = empty, ["sound"] = "off" });
            apple3.Should().Throw<ArgumentException>().WithMessage("apple3.rom is missing; romDirectory needs MAME's apple3 set.");
            JsonObject sdk = new() { ["romDirectory"] = empty, ["roms"] = "sdk", ["sound"] = "off" };
            Apple3DebugTarget three = Apple3DebugTarget.Launch(sdk);
            three.BuiltRom.Should().BeTrue();
            Rom(three.Hardware()).Should().Be("Apple III boot ROM, from the SDK's sources");

            Action apple1 = () => Apple1DebugTarget.Launch(new() { ["romDirectory"] = empty });
            apple1.Should().Throw<ArgumentException>().WithMessage("wozmon.bin is missing; romDirectory needs the Monitor's dump, wozmon.bin.");
            Apple1DebugTarget one = Apple1DebugTarget.Launch(new() { ["romDirectory"] = empty, ["roms"] = "sdk" });
            one.SdkRoms.Should().BeTrue();
            Rom(one.Hardware()).Should().Be("Woz Monitor, from the SDK's sources");
        }
        finally
        {
            Directory.Delete(empty);
        }

        static string Rom(IReadOnlyList<HardwareRow> rows) => rows.Single(row => row.Id == "rom").Value;
    }

    /// <summary>
    ///  The cache's Apple III and Apple-1 dumps: a chip of the wrong size passes the set over for the SDK's build, a
    ///  chip the launch does not fit is not read, and an Apple III dump that differs from the build runs without its
    ///  source.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void PassesOverTheAppleIIIAndApple1sBadDumpsInTheCache()
    {
        string cache = Path.Join(Path.GetTempPath(), $"retrocore-cache-{Guid.NewGuid():N}");
        string[] variables = ["RETROCORE_CACHE", "RETROCORE_APPLE3_ROMS", "RETROCORE_APPLE1_ROMS"];
        string?[] before = [.. variables.Select(Environment.GetEnvironmentVariable)];
        foreach (string variable in variables) { Environment.SetEnvironmentVariable(variable, value: null); }
        Environment.SetEnvironmentVariable("RETROCORE_CACHE", cache);
        string three = Path.Join(cache, "apple3-roms", "mame", "apple3");
        string one = Path.Join(cache, "apple1-roms");
        Directory.CreateDirectory(three);
        Directory.CreateDirectory(one);
        try
        {
            File.WriteAllBytes(Path.Join(three, "apple3.rom"), new byte[3]);
            JsonObject quiet = new() { ["sound"] = "off" };
            Apple3DebugTarget.Launch(quiet).BuiltRom.Should().BeTrue("the boot ROM is the wrong size");

            File.WriteAllBytes(Path.Join(three, "apple3.rom"), new byte[0x1000]);
            File.WriteAllBytes(Path.Join(three, "341-0028-a.rom"), new byte[3]);
            Apple3DebugTarget.Launch(quiet).BuiltRom.Should().BeTrue("the sequencer is the wrong size");
            JsonObject named3 = new() { ["romDirectory"] = three, ["sound"] = "off" };
            Action badSequencer = () => Apple3DebugTarget.Launch(named3);
            badSequencer.Should().Throw<ArgumentException>().WithMessage("*: 341-0028-a.rom is 3 bytes, not 256.");
            File.Delete(Path.Join(three, "341-0028-a.rom"));

            Apple3DebugTarget differs = Apple3DebugTarget.Launch((JsonObject)quiet.DeepClone());
            differs.BuiltRom.Should().BeFalse();
            differs.RomMatchesSource.Should().BeFalse();
            Rom(differs.Hardware()).Should().Be("Apple III boot ROM, a dump that differs from BootRom.asm");

            File.WriteAllBytes(Path.Join(one, "wozmon.bin"), new byte[3]);
            Apple1DebugTarget.Launch([]).SdkRoms.Should().BeTrue("the Monitor is the wrong size");

            File.WriteAllBytes(Path.Join(one, "wozmon.bin"), new byte[256]);
            File.WriteAllBytes(Path.Join(one, "basic.bin"), new byte[3]);
            Apple1DebugTarget.Launch([]).SdkRoms.Should().BeTrue("BASIC, which the launch loads, is the wrong size");
            Apple1DebugTarget.Launch(new() { ["highRam"] = false }).SdkRoms.Should().BeFalse("BASIC is not loaded");
            Action named = () => Apple1DebugTarget.Launch(new() { ["romDirectory"] = one });
            named.Should().Throw<ArgumentException>().WithMessage("*basic.bin is 3 bytes, not 4096.");
        }
        finally
        {
            for (int i = 0; i < variables.Length; i++) { Environment.SetEnvironmentVariable(variables[i], before[i]); }
            Directory.Delete(cache, recursive: true);
        }

        static string Rom(IReadOnlyList<HardwareRow> rows) => rows.Single(row => row.Id == "rom").Value;
    }

    /// <summary>
    ///  <c>roms</c> <c>sdk</c> builds each Commodore's ROMs from the SDK's sources, even with a <c>romDirectory</c> that,
    ///  holding no chips, refuses the launch without it, and the Machine view's ROM row says so.
    /// </summary>
    [TestMethod]
    public void SdkForcesTheBuildOnEachCommodore()
    {
        string empty = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        Directory.CreateDirectory(empty);
        try
        {
            Action pet = () => PetDebugTarget.Launch(Args(sdk: false)).Dispose();
            pet.Should().Throw<ArgumentException>().WithMessage("*is missing*");
            using (PetDebugTarget target = PetDebugTarget.Launch(Args(sdk: true)))
            {
                target.SdkRoms.Should().BeTrue();
                Rom(target.Hardware()).Should().EndWith(", from the SDK's sources");
            }

            Action vic20 = () => Vic20DebugTarget.Launch(Args(sdk: false)).Dispose();
            vic20.Should().Throw<ArgumentException>().WithMessage("*is missing*");
            using (Vic20DebugTarget target = Vic20DebugTarget.Launch(Args(sdk: true)))
            {
                target.SdkRoms.Should().BeTrue();
                Rom(target.Hardware()).Should().EndWith(", from the SDK's sources");
            }

            Action c64 = () => C64DebugTarget.Launch(Args(sdk: false)).Dispose();
            c64.Should().Throw<ArgumentException>().WithMessage("*is missing*");
            using (C64DebugTarget target = C64DebugTarget.Launch(Args(sdk: true)))
            {
                target.SdkRoms.Should().BeTrue();
                Rom(target.Hardware()).Should().EndWith(", from the SDK's sources");
            }

            JsonObject unknown = new() { ["roms"] = "mame", ["controllers"] = false };
            Action mame = () => C64DebugTarget.Launch(unknown).Dispose();
            mame.Should().Throw<ArgumentException>().WithMessage("roms must be auto, sdk or dumps.");
        }
        finally
        {
            Directory.Delete(empty);
        }

        JsonObject Args(bool sdk)
        {
            JsonObject args = new()
            {
                ["romDirectory"] = empty,
                ["controllers"] = false,
                ["diskUnits"] = new JsonArray()
            };

            if (sdk) { args["roms"] = "sdk"; }
            return args;
        }

        static string Rom(IReadOnlyList<HardwareRow> rows) => rows.Single(row => row.Id == "rom").Value;
    }
}
