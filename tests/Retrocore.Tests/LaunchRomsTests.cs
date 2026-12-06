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

    /// <summary>
    ///  <c>roms</c> <c>sdk</c> builds each TRS-80's ROMs from the SDK's sources, even with a <c>romDirectory</c> that,
    ///  holding no chips, refuses the launch without it, and the Machine view's ROM row says so. A folder holding some
    ///  of the TRS-80s' sets and not the one a launch needs refuses it with the <see cref="ArgumentException"/> that
    ///  <c>auto</c> falls back from in the cache's folder.
    /// </summary>
    [TestMethod]
    public void SdkForcesTheBuildOnEachTrs80()
    {
        string empty = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        Directory.CreateDirectory(empty);
        try
        {
            Action modelI = () => Trs80DebugTarget.Launch(Args(sdk: false));
            modelI.Should().Throw<ArgumentException>().WithMessage("rom-a_alt.z1 is missing; romDirectory needs*");
            Trs80DebugTarget level2 = Trs80DebugTarget.Launch(Args(sdk: true));
            level2.SdkRoms.Should().BeTrue();
            Rom(level2.Hardware()).Should().Be("Level II BASIC 1.3, from the SDK's sources");

            Action level1 = () => Trs80DebugTarget.Launch(Args(sdk: false, ("rom", "level1")));
            level1.Should().Throw<ArgumentException>().WithMessage("level1.rom is missing*");
            Rom(Trs80DebugTarget.Launch(Args(sdk: true, ("rom", "level1"))).Hardware())
                .Should().Be("Level I BASIC, from the SDK's sources");

            Action model3 = () => Trs80Model3DebugTarget.Launch(Args(sdk: false));
            model3.Should().Throw<ArgumentException>().WithMessage("8040316c.u106 (or 8040316b.u106) is missing*");
            Trs80Model3DebugTarget modelIII = Trs80Model3DebugTarget.Launch(Args(sdk: true));
            modelIII.SdkRoms.Should().BeTrue();
            Rom(modelIII.Hardware()).Should().Be("Model III ROM (14K), from the SDK's sources");
            Action model4P = () => Trs80Model3DebugTarget.Launch(Args(sdk: false, ("model", "4p")));
            model4P.Should().Throw<ArgumentException>().WithMessage("8075332.u69 is missing*");

            Action model2 = () => Trs80Model2DebugTarget.Launch(Args(sdk: false));
            model2.Should().Throw<ArgumentException>().WithMessage("The boot ROM is missing*");
            Trs80Model2DebugTarget modelII = Trs80Model2DebugTarget.Launch(Args(sdk: true));
            modelII.SdkRoms.Should().BeTrue();
            Rom(modelII.Hardware()).Should().Be("Boot ROM (2K), from the SDK's sources");
            Action named = () => Trs80Model2DebugTarget.Launch(Args(sdk: true, ("bootRom", "u54.u11")));
            named.Should().Throw<ArgumentException>().WithMessage("bootRom names a dump, u54.u11, but roms is sdk.");

            // A Model III set only: the Model I's ROM and the Model II's boot ROM are still missing.
            File.WriteAllBytes(Path.Join(empty, "trs80m3.rom"), new byte[0x3800]);
            modelI.Should().Throw<ArgumentException>().WithMessage("rom-a_alt.z1 is missing*");
            model2.Should().Throw<ArgumentException>().WithMessage("The boot ROM is missing*");
            Trs80Model3DebugTarget dumps = Trs80Model3DebugTarget.Launch(Args(sdk: false));
            dumps.SdkRoms.Should().BeFalse();
            Rom(dumps.Hardware()).Should().Be("Model III ROM (14K)");
            Trs80Model3DebugTarget.Launch(Args(sdk: false, ("model", "4"))).SdkRoms
                .Should().BeFalse("a Model 4 takes the Model III's parts from a folder the launch names");

            // A chip of the wrong size cannot be read.
            File.WriteAllBytes(Path.Join(empty, "rom-a_alt.z1"), new byte[0x2000]);
            File.WriteAllBytes(Path.Join(empty, "rom-b_alt.z2"), new byte[0x0800]);
            File.WriteAllBytes(Path.Join(empty, "rom-c_alt.z3"), new byte[0x0400]);
            modelI.Should().Throw<ArgumentException>().WithMessage("romDirectory's chips cannot be read: *");
            File.WriteAllBytes(Path.Join(empty, "u54.u11"), new byte[0x0400]);
            model2.Should().Throw<ArgumentException>().WithMessage("*u54.u11 is 1024 bytes; it should be 2048.");
        }
        finally
        {
            Directory.Delete(empty, recursive: true);
        }

        JsonObject Args(bool sdk, (string Name, string Value)? option = null)
        {
            JsonObject args = new() { ["romDirectory"] = empty, ["diskController"] = false };
            if (sdk) { args["roms"] = "sdk"; }
            if (option is { } given) { args[given.Name] = given.Value; }
            return args;
        }

        static string Rom(IReadOnlyList<HardwareRow> rows) => rows.Single(row => row.Id == "rom").Value;
    }

    /// <summary>
    ///  Under <c>auto</c>, the cache's <c>trs80-roms/extract</c> serves each TRS-80 only a set it holds whole: a Model 4
    ///  does not take the Model III's parts from it, and a character generator of the wrong size fails its set as a ROM
    ///  does; either gives the SDK's build, which <c>dumps</c> refuses. A <c>bootRom</c> no folder holds says so.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void AutoServesEachTrs80OnlyASetTheCacheHoldsWhole()
    {
        string cache = Path.Join(Path.GetTempPath(), $"retrocore-cache-{Guid.NewGuid():N}");
        string extract = Path.Join(cache, "trs80-roms", "extract");
        Directory.CreateDirectory(extract);
        string? savedCache = Environment.GetEnvironmentVariable("RETROCORE_CACHE");
        string? savedRoms = Environment.GetEnvironmentVariable(Trs80DebugTarget.RomVariable);
        Environment.SetEnvironmentVariable("RETROCORE_CACHE", cache);
        Environment.SetEnvironmentVariable(Trs80DebugTarget.RomVariable, value: null);
        try
        {
            // The Model III's set alone: the Model III runs it, and the Model 4 the SDK's build of its own ROM.
            Write("trs80m3.rom", 0x3800);
            Trs80Model3DebugTarget.Launch(Args()).SdkRoms.Should().BeFalse("the cache holds the Model III's set");
            Trs80Model3DebugTarget model4 = Trs80Model3DebugTarget.Launch(Args(("model", "4")));
            model4.SdkRoms.Should().BeTrue("the Model III's parts are not the Model 4's ROM");
            Rom(model4.Hardware()).Should().EndWith(", from the SDK's sources");
            Action model4Dumps = () => Trs80Model3DebugTarget.Launch(Args(("model", "4"), ("roms", "dumps")));
            model4Dumps.Should().Throw<ArgumentException>().WithMessage("trs80m4.rom is missing*");

            // A character generator of the wrong size fails the Model III's set.
            Write("8044316a.u36", 3);
            Trs80Model3DebugTarget.Launch(Args()).SdkRoms.Should().BeTrue("its character generator cannot be read");
            Action model3Dumps = () => Trs80Model3DebugTarget.Launch(Args(("roms", "dumps")));
            model3Dumps.Should().Throw<ArgumentException>().WithMessage("*8044316a.u36 is 3 bytes; it should be 2048.");

            // And the Model I's.
            Write("rom-a_alt.z1", 0x2000);
            Write("rom-b_alt.z2", 0x0800);
            Write("rom-c_alt.z3", 0x0800);
            Trs80DebugTarget.Launch(Args()).SdkRoms.Should().BeTrue("one chip's extra bytes do not make up another's");
            Write("rom-a_alt.z1", 0x1000);
            Write("rom-b_alt.z2", 0x1000);
            Write("rom-c_alt.z3", 0x1000);
            Trs80DebugTarget.Launch(Args()).SdkRoms.Should().BeFalse("the cache holds the Model I's set");
            Write("mcm6670p.z29", 3);
            Trs80DebugTarget.Launch(Args()).SdkRoms.Should().BeTrue("its character generator cannot be read");
            Action modelIDumps = () => Trs80DebugTarget.Launch(Args(("roms", "dumps")));
            modelIDumps.Should().Throw<ArgumentException>()
                .WithMessage("romDirectory's chips cannot be read: mcm6670p.z29 is 3 bytes; it should be 1024.");

            // And the Model II's.
            Write("u54.u11", 0x0800);
            Trs80Model2DebugTarget.Launch(Args()).SdkRoms.Should().BeFalse("the cache holds the Model II's set");
            Write("8043316.u9", 3);
            Trs80Model2DebugTarget.Launch(Args()).SdkRoms.Should().BeTrue("its character generator cannot be read");
            Action modelIIDumps = () => Trs80Model2DebugTarget.Launch(Args(("roms", "dumps")));
            modelIIDumps.Should().Throw<ArgumentException>().WithMessage("*8043316.u9 is 3 bytes; it should be 2048.");

            // A boot ROM the cache does not hold.
            Action bootRom = () => Trs80Model2DebugTarget.Launch(Args(("bootRom", "cpu_fc86.u11")));
            bootRom.Should().Throw<ArgumentException>().WithMessage(
                "bootRom names a dump, cpu_fc86.u11, that no folder of dumps holds: set romDirectory or RETROCORE_TRS80_ROMS*");
        }
        finally
        {
            Environment.SetEnvironmentVariable("RETROCORE_CACHE", savedCache);
            Environment.SetEnvironmentVariable(Trs80DebugTarget.RomVariable, savedRoms);
            Directory.Delete(cache, recursive: true);
        }

        void Write(string name, int size) => File.WriteAllBytes(Path.Join(extract, name), new byte[size]);

        static JsonObject Args(params (string Name, string Value)[] options)
        {
            JsonObject args = new() { ["diskController"] = false };
            foreach ((string name, string value) in options) { args[name] = value; }
            return args;
        }

        static string Rom(IReadOnlyList<HardwareRow> rows) => rows.Single(row => row.Id == "rom").Value;
    }
}
