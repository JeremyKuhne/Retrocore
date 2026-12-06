// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug;
using Retrocore.Machines.Coco;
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
    ///  <c>roms</c> <c>sdk</c> builds the Color Computer's and the Kaypro II's ROMs from the SDK's sources, even with a
    ///  <c>romDirectory</c> that, holding no chips, refuses the launch without it, and the Machine view's ROM row says
    ///  so. The CoCo's disk controller builds Disk BASIC when its dump is not beside the machine's.
    /// </summary>
    [TestMethod]
    public void SdkForcesTheBuildOnTheCocoAndKaypro()
    {
        string empty = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        Directory.CreateDirectory(empty);
        try
        {
            Action coco = () => CocoDebugTarget.Launch(Args(sdk: false));
            coco.Should().Throw<ArgumentException>().WithMessage("bas12.rom is missing; romDirectory needs*");
            CocoDebugTarget target = CocoDebugTarget.Launch(Args(sdk: true));
            target.SdkRoms.Should().BeTrue();
            Rom(target.Hardware()).Should().Be("Color BASIC 1.2, Extended Color BASIC 1.1, from the SDK's sources");
            target.Machine.Bus.DiskController.Should().NotBeNull("Disk BASIC is built when its dump is not there");

            Action kaypro = () => KayproDebugTarget.Launch(Args(sdk: false));
            kaypro.Should().Throw<ArgumentException>().WithMessage("81-149c.u47 is missing; romDirectory*");
            KayproDebugTarget kayproTarget = KayproDebugTarget.Launch(Args(sdk: true));
            kayproTarget.SdkRoms.Should().BeTrue();
            Rom(kayproTarget.Hardware()).Should().Be("Monitor ROM 81-149C (2K), from the SDK's sources");
        }
        finally
        {
            Directory.Delete(empty);
        }

        JsonObject Args(bool sdk)
        {
            JsonObject args = new() { ["romDirectory"] = empty, ["diskController"] = true };
            if (sdk) { args["roms"] = "sdk"; }
            return args;
        }

        static string Rom(IReadOnlyList<HardwareRow> rows) => rows.Single(row => row.Id == "rom").Value;
    }

    /// <summary>
    ///  A cartridge's or the Kaypro's character generator's dump in the cache that is the wrong size is passed over for
    ///  the SDK's build, and refuses the launch from a folder the launch names.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void PassesOverABadDumpInTheCache()
    {
        string cache = Path.Join(Path.GetTempPath(), $"retrocore-cache-{Guid.NewGuid():N}");
        string? oldCache = Environment.GetEnvironmentVariable("RETROCORE_CACHE");
        string? oldCoco = Environment.GetEnvironmentVariable("RETROCORE_COCO_ROMS");
        string? oldKaypro = Environment.GetEnvironmentVariable("RETROCORE_KAYPRO_ROMS");
        try
        {
            Environment.SetEnvironmentVariable("RETROCORE_CACHE", cache);
            Environment.SetEnvironmentVariable("RETROCORE_COCO_ROMS", value: null);
            Environment.SetEnvironmentVariable("RETROCORE_KAYPRO_ROMS", value: null);

            string coco = Path.Join(cache, "coco-roms", "extract");
            Directory.CreateDirectory(coco);
            File.WriteAllBytes(Path.Join(coco, "disk11.rom"), new byte[100]);
            File.WriteAllBytes(Path.Join(coco, CocoRs232Pak.RomFileName), new byte[100]);
            JsonObject cartridges = new() { ["diskController"] = true, ["rs232Pak"] = true };
            CocoDebugTarget target = CocoDebugTarget.Launch(cartridges);
            target.SdkRoms.Should().BeTrue();
            target.Machine.Bus.DiskController.Should().NotBeNull("Disk BASIC's bad dump is passed over for its build");

            JsonObject fromCoco = new() { ["romDirectory"] = coco, ["roms"] = "sdk", ["diskController"] = true };
            Action named = () => CocoDebugTarget.Launch(fromCoco);
            named.Should().Throw<ArgumentException>().WithMessage("*disk11.rom is 100 bytes*");

            string kaypro = Path.Join(cache, "kaypro");
            Directory.CreateDirectory(kaypro);
            File.WriteAllBytes(Path.Join(kaypro, "81-149c.u47"), new byte[0x800]);
            File.WriteAllBytes(Path.Join(kaypro, "81-146.u43"), new byte[100]);
            KayproDebugTarget.Launch([]).SdkRoms.Should().BeTrue("a bad character generator fails the cache's set");
            Action dumps = () => KayproDebugTarget.Launch(new JsonObject { ["roms"] = "dumps" });
            dumps.Should().Throw<ArgumentException>();
            Action kayproNamed = () => KayproDebugTarget.Launch(new JsonObject { ["romDirectory"] = kaypro });
            kayproNamed.Should().Throw<ArgumentException>().WithMessage("*81-146.u43 is 100 bytes*");
        }
        finally
        {
            Environment.SetEnvironmentVariable("RETROCORE_CACHE", oldCache);
            Environment.SetEnvironmentVariable("RETROCORE_COCO_ROMS", oldCoco);
            Environment.SetEnvironmentVariable("RETROCORE_KAYPRO_ROMS", oldKaypro);
            Directory.Delete(cache, recursive: true);
        }
    }
}
