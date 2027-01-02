// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Coleco;
using Retrocore.Machines.Trs80;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The rule machines choose their ROMs by: <c>roms</c>, then <c>romDirectory</c>, the machine's
///  variable and the cache's folder for the dumps, else the SDK's build.
/// </summary>
[TestClass]
public sealed class LaunchRomsTests
{
    // The variables a test of the cache's folder sets and restores.
    private static readonly string[] s_variables = ["RETROCORE_CACHE", "RETROCORE_ATARI_ROMS", "RETROCORE_BBC_ROMS"];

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
    ///  The user's folders are looked in in order, before the variable's and the cache's: one that is gone or has no set is
    ///  passed over, and <c>romDirectory</c> and <c>sdk</c> go before them all. Drives and cards look in the same folders,
    ///  the one the machine's own came from first.
    /// </summary>
    [TestMethod]
    public void LooksInTheUsersFolders()
    {
        string root = Directory.CreateTempSubdirectory("retrocore-roms-").FullName;
        string variable = $"RETROCORE_TEST_ROMS_{Guid.NewGuid():N}";
        string empty = Directory.CreateDirectory(Path.Join(root, "empty")).FullName;
        string first = Folder("first");
        string second = Folder("second");
        string cached = Folder("test-roms");
        string gone = Path.Join(root, "gone");
        JsonObject args = [];
        try
        {
            LaunchRoms.WithFolders(args, [gone, empty]);
            Choose().Should().Be(("dumps", cached), "neither has the set");
            LaunchRoms.WithFolders(args, [gone, empty, second, first]);
            Choose().Should().Be(("dumps", second));
            Folders(from: null).Should().Equal(empty, second, first, cached);
            Folders(second).Should().Equal(second, empty, first, cached);
            LaunchRoms.WithFolders(args, [empty, second, first]);

            Environment.SetEnvironmentVariable(variable, first);
            Choose().Should().Be(("dumps", second), "the user's go before the variable's");
            Folders(second).Should().Equal([second, empty, first], "each is there once");
            LaunchRoms.WithFolders(args, [empty]);
            Choose().Should().Be(("dumps", first));
            Folders(from: null).Should().Equal(empty, first);
            LaunchRoms.IsNamed(args, variable, first).Should().BeTrue();
            LaunchRoms.IsNamed(args, variable, empty).Should().BeFalse();
            LaunchRoms.WithFolders(args, [first]);
            LaunchRoms.IsNamed(args, variable, first).Should().BeTrue("the variable names it whether or not the user keeps it");

            LaunchRoms.WithFolders(args, [second]);
            args["romDirectory"] = first;
            Choose().Should().Be(("dumps", first), "the launch names its own");
            Folders(from: null).Should().Equal(first);
            args.Remove("romDirectory");
            args["roms"] = "sdk";
            Choose().Should().Be(("sdk", null));
        }
        finally
        {
            Environment.SetEnvironmentVariable(variable, value: null);
            Directory.Delete(root, recursive: true);
        }

        string Folder(string name)
        {
            string folder = Directory.CreateDirectory(Path.Join(root, name)).FullName;
            File.WriteAllText(Path.Join(folder, "chip"), "");
            return folder;
        }

        List<string> Folders(string? from) => LaunchRoms.Folders(args, variable, "test-roms", from, root);

        (string Roms, string? Directory) Choose() => LaunchRoms.Choose(
            args,
            variable,
            "test-roms",
            folder => File.Exists(Path.Join(folder, "chip")) ? "dumps" : throw new ArgumentException("chip is missing"),
            () => "sdk",
            root);
    }

    /// <summary>
    ///  A user's folder has a machine's ROMs only when a launch would use them: the Model III's set alone is not the Model
    ///  4's, and the Adam's needs its drives' and printer's, which the SDK's build has.
    /// </summary>
    [TestMethod]
    public void AFolderHoldsWhatALaunchWouldUse()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-roms-").FullName;
        string adam = AdamDebugTargetTests.RomFolder();
        try
        {
            File.WriteAllBytes(Path.Join(folder, "trs80m3.rom"), new byte[Trs80Model3Roms.SystemSize]);
            MachineRoms.In(folder).Select(machine => machine.Id).Should().Contain("trs80-model3").And.NotContain("trs80-model4");

            MachineRoms.In(adam).Select(machine => machine.Id).Should().NotContain("adam", "the printer's ROM is missing");
            string printer = Directory.CreateDirectory(Path.Join(adam, "adam_prn")).FullName;
            File.WriteAllBytes(Path.Join(printer, "printer.u2"), new byte[AdamRoms.MicrocontrollerSize]);
            MachineRoms.In(adam).Select(machine => machine.Id).Should().Contain("adam");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
            Directory.Delete(adam, recursive: true);
        }
    }

    /// <summary>
    ///  Drives' and cards' chips that can't be read are passed over in the user's folders, for the next folder's or the
    ///  SDK's build, and refuse the launch from a folder that it names.
    /// </summary>
    [TestMethod]
    public void DamagedDriveRomsArePassedOver()
    {
        string root = Directory.CreateTempSubdirectory("retrocore-roms-").FullName;
        string bad = Drives("bad", 100);
        string good = Drives("good", 8192);
        try
        {
            // A VIC-20 that asks for dumps the old way, as its ROMs otherwise come from the ROM library.
            JsonObject vic20 = Args("vic20");
            vic20["roms"] = "auto";
            using (Vic20DebugTarget target = Vic20DebugTarget.Launch(vic20))
            {
                target.DiskRoms.Should().ContainKey("1541");
            }

            // And a 64, likewise.
            JsonObject c64 = Args("c64");
            c64["roms"] = "auto";
            using (C64DebugTarget target = C64DebugTarget.Launch(c64))
            {
                target.DiskRoms.Should().NotBeNull();
            }

            JsonObject c128 = Args("c128");
            c128["diskUnits"] = new JsonArray(8, 9);
            c128["diskModel"] = "1541";
            C128DebugTarget.Launch(c128).Dispose();
            c128["diskModel"] = "1571";
            C128DebugTarget.Launch(c128).Dispose();
            PetDebugTarget.Launch(Args("pet4032")).Dispose();

            JsonObject ti = Args("ti99-4a");
            ti["diskController"] = true;
            ti["rs232Card"] = true;
            Ti99DebugTarget.Launch(ti).Dispose();
            LaunchRoms.WithFolders(ti, [bad]);
            Ti99DebugTarget.Launch(ti).Dispose();

            JsonObject named = new() { ["machine"] = "vic20", ["driveRomDirectory"] = bad };
            Action refused = () => Vic20DebugTarget.Launch(named).Dispose();
            refused.Should().Throw<ArgumentException>();
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }

        JsonObject Args(string machine)
        {
            JsonObject args = new() { ["machine"] = machine, ["controllers"] = false };
            LaunchRoms.WithFolders(args, [bad, good]);
            return args;
        }

        string Drives(string name, int size)
        {
            string folder = Directory.CreateDirectory(Path.Join(root, name)).FullName;
            string[] chips =
            [
                "325302-01.uab4", "901229-06 aa.uab5", "310654-05.u2", "901468-14.uj1", "901468-15.ul1", "901468-16.uh1",
                "901466-04.uk3", "901467.uk6"
            ];

            foreach (string chip in chips)
            {
                // The larger set has the 1541's chips alone.
                if (size == 100 || chip.StartsWith("325302", StringComparison.Ordinal) || chip.StartsWith("901229", StringComparison.Ordinal))
                {
                    File.WriteAllBytes(Path.Join(folder, chip), new byte[size]);
                }
            }

            if (size == 100)
            {
                foreach (string chip in (string[])["fdc_dsr.u26", "fdc_dsr.u27", "rs232pio_dsr.u1"])
                {
                    File.WriteAllBytes(Path.Join(folder, chip), new byte[size]);
                }
            }

            return folder;
        }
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
            folder.Should().Throw<MissingRomsException>().WithMessage($"romDirectory's chips cannot be read: *{gone}*");

            File.WriteAllBytes(chip, new byte[2]);
            Choose("auto").Should().Be(("dumps", cached));
            LaunchRoms.Folders([], variable, "test-roms/mame/set", cache: root).Should().Equal(cached);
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
            JsonObject sdk = new()
            {
                ["romDirectory"] = empty,
                ["roms"] = "sdk",
                ["sound"] = "off",
                ["controllers"] = false
            };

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
            JsonObject quiet = new() { ["sound"] = "off", ["controllers"] = false };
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
    ///  Each Apple II model looks for its own dumps in its own folder in the cache, <c>apple2-roms/APPLE II</c>,
    ///  <c>APPLE II+</c> or <c>APPLE IIe</c>, and a model whose folder is missing or holds only some of its chips runs
    ///  the SDK's build under <c>auto</c>; the II's firmware card takes the II Plus's chips beside its own only when
    ///  they are all there.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void ChoosesEachAppleIIModelsDumps()
    {
        string cache = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        string ii = Path.Join(cache, "apple2-roms", "APPLE II");
        string plus = Path.Join(cache, "apple2-roms", "APPLE II+");
        string[] variables = ["RETROCORE_CACHE", "RETROCORE_II_ROMS", "RETROCORE_IIPLUS_ROMS", "RETROCORE_IIE_ROMS"];
        string?[] before = [.. variables.Select(Environment.GetEnvironmentVariable)];
        foreach (string variable in variables) { Environment.SetEnvironmentVariable(variable, value: null); }
        Environment.SetEnvironmentVariable("RETROCORE_CACHE", cache);
        Directory.CreateDirectory(ii);
        Directory.CreateDirectory(plus);
        try
        {
            // The II Plus's whole set, and the II's chips without its Monitor: the II Plus runs its dumps, the II and
            // the IIe the SDK's build, and dumps refuses the II.
            string[] plusChips =
            [
                "APPLE II+ - 341-0011 - APPLESOFT BASIC D000 - 2716.bin",
                "APPLE II+ - 341-0012 - APPLESOFT BASIC D800 - 2716.bin",
                "APPLE II+ - 341-0013 - APPLESOFT BASIC E000 - 2716.bin",
                "APPLE II+ - 341-0014 - APPLESOFT BASIC E800 - 2716.bin",
                "APPLE II+ - 341-0015 - APPLESOFT BASIC F000 - 2716.bin",
                "APPLE II+ - 341-0020 - APPLESOFT BASIC AUTOSTART MONITOR F800 - 2716.bin",
                "APPLE II+ - 7341-0036 - CHARACTER GENERATOR REV7+ - 2716.bin"
            ];

            foreach (string chip in plusChips) { File.WriteAllBytes(Path.Join(plus, chip), new byte[2048]); }
            foreach (string chip in (string[])
            [
                "APPLE II - 341-0001 - INTEGER BASIC E000 - 2716.bin",
                "APPLE II - 341-0002 - INTEGER BASIC E800 - 2716.bin",
                "APPLE II - 341-0003 - INTEGER BASIC F000 - 2716.bin"
            ])
            {
                File.WriteAllBytes(Path.Join(ii, chip), new byte[2048]);
            }

            Dumps(Launch("iiplus")).Should().Be(Path.GetFullPath(plus));
            Dumps(Launch("ii")).Should().BeNull("the II's Monitor is missing");
            Dumps(Launch("iie-enhanced", "auto")).Should().BeNull("there is no APPLE IIe folder");

            // The enhanced IIe's set: whole, it runs; without its video ROM or with a CD ROM of the wrong size, the
            // SDK's build runs, and dumps refuses.
            string iie = Path.Join(cache, "apple2-roms", "APPLE IIe");
            Directory.CreateDirectory(iie);
            string cd = Path.Join(iie, "APPLE IIe - CD ENHANCED - 342-0304 - A - 2764.bin");
            string video = Path.Join(iie, "APPLE IIe - VIDEO ENHANCED - 342-0265 - A - 2732.bin");
            File.WriteAllBytes(cd, new byte[8192]);
            File.WriteAllBytes(Path.Join(iie, "APPLE IIe - EF ENHANCED - 342-0303 - A - 2764.bin"), new byte[8192]);
            File.WriteAllBytes(video, new byte[4096]);
            Dumps(Launch("iie-enhanced", "auto")).Should().Be(Path.GetFullPath(iie));
            Dumps(Launch("iie", "auto")).Should().BeNull("the folder holds the enhanced IIe's chips, not the original's");
            File.Delete(video);
            Dumps(Launch("iie-enhanced", "auto")).Should().BeNull("the video ROM is missing");
            Action iieDumps = () => Launch("iie-enhanced", "dumps");
            iieDumps.Should().Throw<ArgumentException>().WithMessage("APPLE IIe - VIDEO ENHANCED*is missing; *");
            File.WriteAllBytes(video, new byte[4096]);
            File.WriteAllBytes(cd, new byte[100]);
            Dumps(Launch("iie-enhanced", "auto")).Should().BeNull("the CD ROM is the wrong size");

            Action refused = () => Launch("ii", "dumps");
            refused.Should().Throw<ArgumentException>()
                .WithMessage("APPLE II - 341-0004 - INTEGER BASIC MONITOR F800 - 2716.bin is missing; *");

            // With its Monitor the II runs its dumps, and its firmware card the II Plus's beside them; without the
            // II Plus's whole set beside it, the card is the SDK's build. On the SDK's build it is the SDK's too.
            string monitor = Path.Join(ii, "APPLE II - 341-0004 - INTEGER BASIC MONITOR F800 - 2716.bin");
            File.WriteAllBytes(monitor, new byte[2048]);
            using (Apple2DebugTarget target = Launch("ii"))
            {
                target.RomDumps.Should().Be(Path.GetFullPath(ii));
                target.FirmwareRoms.Should().Be(Path.Join(Path.GetFullPath(cache), "apple2-roms", "APPLE II+"));
            }

            // The user's folders are looked in for the card too, before the one beside the board's.
            string kept = Directory.CreateDirectory(Path.Join(cache, "kept")).FullName;
            foreach (string chip in plusChips) { File.Copy(Path.Join(plus, chip), Path.Join(kept, chip)); }
            JsonObject withFolder = new() { ["model"] = "ii", ["controllers"] = false, ["sound"] = "off" };
            LaunchRoms.WithFolders(withFolder, [kept]);
            using (Apple2DebugTarget target = Apple2DebugTarget.Launch(withFolder))
            {
                target.FirmwareRoms.Should().Be(Path.GetFullPath(kept));
            }

            using (Apple2DebugTarget target = Launch("ii", "sdk"))
            {
                target.RomDumps.Should().BeNull();
                target.FirmwareRoms.Should().BeNull("the card follows the board's choice");
            }

            // Programmer's Aid's chip of the wrong size is passed over for its build in the cache's folder, and
            // refuses the launch from a folder the launch names.
            File.WriteAllBytes(Path.Join(ii, Apple2Roms.ProgrammersAidChip), new byte[100]);
            using (Launch("ii", programmersAid: true)) { }
            Action badAid = () => Launch("ii", romDirectory: ii, programmersAid: true);
            badAid.Should().Throw<ArgumentException>().WithMessage("*341-0016*is 100 bytes, not 2048.");
            File.Delete(Path.Join(ii, Apple2Roms.ProgrammersAidChip));

            File.Delete(Path.Join(plus, plusChips[0]));
            Dumps(Launch("iiplus")).Should().BeNull("a II Plus chip is missing");
            using (Apple2DebugTarget target = Launch("ii"))
            {
                target.RomDumps.Should().Be(Path.GetFullPath(ii), "the II's set is whole: its shared chips are there");
                target.FirmwareRoms.Should().BeNull("the II Plus's set beside it is not whole");
            }

            // A chip of the wrong size falls back too.
            File.WriteAllBytes(monitor, new byte[100]);
            Dumps(Launch("ii")).Should().BeNull("the II's Monitor is the wrong size");

            // A romDirectory must hold the dumps, unless roms is sdk.
            string empty = Path.Join(cache, "empty");
            Directory.CreateDirectory(empty);
            Action named = () => Launch("iie", romDirectory: empty);
            named.Should().Throw<ArgumentException>().WithMessage("*is missing; romDirectory needs the IIe's chip dumps.");
            Dumps(Launch("iie", "sdk", empty)).Should().BeNull();
        }
        finally
        {
            for (int i = 0; i < variables.Length; i++) { Environment.SetEnvironmentVariable(variables[i], before[i]); }
            Directory.Delete(cache, recursive: true);
        }

        static Apple2DebugTarget Launch(
            string model,
            string? roms = null,
            string? romDirectory = null,
            bool programmersAid = false)
        {
            JsonObject args = new()
            {
                ["model"] = model,
                ["sdkRoms"] = Path.Join(AppContext.BaseDirectory, "Inputs"),
                ["controllers"] = false,
                ["sound"] = "off"
            };

            if (roms is not null) { args["roms"] = roms; }
            if (romDirectory is not null) { args["romDirectory"] = romDirectory; }
            if (programmersAid) { args["programmersAid"] = true; }
            return Apple2DebugTarget.Launch(args);
        }

        static string? Dumps(Apple2DebugTarget target)
        {
            using (target) { return target.RomDumps; }
        }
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

    /// <summary>
    ///  <c>roms</c> <c>sdk</c> builds the BBC Micro's and the Atari's ROMs from the SDK's sources, even with a
    ///  <c>romDirectory</c> that, holding no chips, refuses the launch without it, and the Machine view's ROM row says
    ///  so.
    /// </summary>
    [TestMethod]
    public void SdkForcesTheBuildOnTheBbcAndTheAtari()
    {
        string empty = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        Directory.CreateDirectory(empty);
        try
        {
            Action bbc = () => BbcDebugTarget.Launch(Args(empty)).Dispose();
            bbc.Should().Throw<ArgumentException>()
                .WithMessage("os12.rom is missing; romDirectory needs MAME's bbcb, saa5050 and bbc_acorn8271 sets.");

            Action noDisk = () => BbcDebugTarget.Launch(Args(empty, ("diskInterface", false))).Dispose();
            noDisk.Should().Throw<ArgumentException>().WithMessage("*romDirectory needs MAME's bbcb and saa5050 sets.");
            using (BbcDebugTarget target = BbcDebugTarget.Launch(Args(empty, ("roms", "sdk"))))
            {
                target.SdkRoms.Should().BeTrue();
                Value(target.Hardware(), "rom").Should().Be("MOS 1.20, BASIC II, DNFS 1.20, from the SDK's sources");
            }

            Action atari = () => AtariDebugTarget.Launch(Args(empty)).Dispose();
            atari.Should().Throw<ArgumentException>().WithMessage("co12399b.rom is missing; romDirectory needs MAME's a800 set.");
            using (AtariDebugTarget target = AtariDebugTarget.Launch(Args(empty, ("roms", "sdk"))))
            {
                target.SdkRoms.Should().BeTrue();
                Value(target.Hardware(), "rom").Should().Be(
                    "OS rev. B, floating point, Atari BASIC rev. C, from the SDK's sources");
            }
        }
        finally
        {
            Directory.Delete(empty);
        }
    }

    /// <summary>
    ///  The BBC Micro's and the Atari's dumps are a whole set, which a named folder must hold: a chip it lacks, or one
    ///  of the wrong size, refuses the launch rather than mixing in the SDK's build. The drive's firmware, the 810's
    ///  or the 1050's, is found beside the dumps whatever <c>roms</c> says.
    /// </summary>
    [TestMethod]
    public void TakesWholeSetsOnTheBbcAndTheAtari()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        string bbc = Path.Join(root, "bbc");
        string atari = Path.Join(root, "atari");
        string a800 = Path.Join(atari, "a800");
        Directory.CreateDirectory(Path.Join(bbc, "bbcb"));
        Directory.CreateDirectory(Path.Join(bbc, "saa5050"));
        Directory.CreateDirectory(a800);
        Directory.CreateDirectory(Path.Join(atari, "atari810"));
        try
        {
            // MAME's layout: the bbcb set's MOS and BASIC, and the SAA5050's own set; no DFS.
            File.WriteAllBytes(Path.Join(bbc, "bbcb", "os12.rom"), new byte[16384]);
            File.WriteAllBytes(Path.Join(bbc, "bbcb", "basic2.rom"), new byte[16384]);
            File.WriteAllBytes(Path.Join(bbc, "saa5050", "saa5050"), new byte[960]);
            Action dfs = () => BbcDebugTarget.Launch(Args(bbc)).Dispose();
            dfs.Should().Throw<ArgumentException>().WithMessage("dnfs120.rom is missing; romDirectory needs MAME's bbcb, saa5050 and bbc_acorn8271 sets.");
            using (BbcDebugTarget target = BbcDebugTarget.Launch(Args(bbc, ("diskInterface", false))))
            {
                target.SdkRoms.Should().BeFalse("the folder holds the set without the DFS");
            }

            File.WriteAllBytes(Path.Join(bbc, "bbcb", "os12.rom"), new byte[100]);
            Action wrong = () => BbcDebugTarget.Launch(Args(bbc, ("diskInterface", false))).Dispose();
            wrong.Should().Throw<ArgumentException>()
                .WithMessage("romDirectory's chips cannot be read: A ROM in * is the wrong size: *");

            File.WriteAllBytes(Path.Join(a800, "co12399b.rom"), new byte[2048]);
            File.WriteAllBytes(Path.Join(a800, "co12499b.rom"), new byte[4096]);
            File.WriteAllBytes(Path.Join(a800, "co14599b.rom"), new byte[4096]);
            File.WriteAllBytes(Path.Join(atari, "atari810", "810rom_b.bin"), new byte[2048]);
            using (AtariDebugTarget target = AtariDebugTarget.Launch(
                Args(atari, ("basicCartridge", "none"), ("diskDrives", 1))))
            {
                target.SdkRoms.Should().BeFalse();
                Value(target.Hardware(), "disk").Should().Be("1 × 810, firmware rev. ?", "the 810's firmware is beside a800");
            }

            // roms sdk builds the machine's chips; the drive still finds its own.
            using (AtariDebugTarget target = AtariDebugTarget.Launch(Args(atari, ("roms", "sdk"), ("diskDrives", 1))))
            {
                target.SdkRoms.Should().BeTrue();
                Value(target.Hardware(), "disk").Should().Be("1 × 810, firmware rev. ?");
            }

            // The 1050's firmware is found the same way, and built without its set.
            JsonObject With1050() => Args(atari, ("roms", "sdk"), ("diskDrives", 1), ("diskDrive", "atari1050"));
            using (AtariDebugTarget target = AtariDebugTarget.Launch(With1050()))
            {
                Value(target.Hardware(), "disk").Should().Be("1 × 1050, firmware rev. L", "there is no atari1050 folder");
            }

            Directory.CreateDirectory(Path.Join(atari, "atari1050"));
            File.WriteAllBytes(Path.Join(atari, "atari1050", "1050-revk.rom"), new byte[4096]);
            using (AtariDebugTarget target = AtariDebugTarget.Launch(With1050()))
            {
                Value(target.Hardware(), "disk").Should().Be("1 × 1050, firmware rev. ?");
            }

            File.WriteAllBytes(Path.Join(atari, "atari1050", "1050-revk.rom"), new byte[2048]);
            Action short1050 = () => AtariDebugTarget.Launch(With1050()).Dispose();
            short1050.Should().Throw<ArgumentException>()
                .WithMessage("romDirectory's chips cannot be read: 1050-revk.rom is 2048 bytes, not 4096.");

            Action pal = () => AtariDebugTarget.Launch(Args(atari, ("video", "pal"))).Dispose();
            pal.Should().Throw<ArgumentException>().WithMessage("co15199.rom is missing; romDirectory needs MAME's a800pal set.");

            // A folder naming one set's own folder, as the tests' variable does, finds the other set beside it.
            string a800pal = Path.Join(atari, "a800pal");
            Directory.CreateDirectory(a800pal);
            File.WriteAllBytes(Path.Join(a800pal, "co12399b.rom"), new byte[2048]);
            File.WriteAllBytes(Path.Join(a800pal, "co15199.rom"), new byte[4096]);
            File.WriteAllBytes(Path.Join(a800pal, "co15299.rom"), new byte[4096]);
            using (AtariDebugTarget target = AtariDebugTarget.Launch(Args(a800, ("video", "pal"))))
            {
                target.SdkRoms.Should().BeFalse("a800pal is beside a800");
            }

            using (AtariDebugTarget target = AtariDebugTarget.Launch(Args(a800pal)))
            {
                target.SdkRoms.Should().BeFalse("a800 is beside a800pal, and an NTSC launch passes over the PAL chips");
            }

            // A folder that is not there is named.
            string none = Path.Join(root, "none");
            Action bbcNone = () => BbcDebugTarget.Launch(Args(none)).Dispose();
            Action atariNone = () => AtariDebugTarget.Launch(Args(none)).Dispose();
            string notThere = $"romDirectory's chips cannot be read: Could not find a part of the path '{none}'.";
            bbcNone.Should().Throw<ArgumentException>().WithMessage(notThere);
            atariNone.Should().Throw<ArgumentException>().WithMessage(notThere);

            File.WriteAllBytes(Path.Join(a800, "co14599b.rom"), new byte[100]);
            Action truncated = () => AtariDebugTarget.Launch(Args(atari)).Dispose();
            truncated.Should().Throw<ArgumentException>()
                .WithMessage("romDirectory's chips cannot be read: co14599b.rom is 100 bytes, not 4096.");
        }
        finally
        {
            Directory.Delete(root, recursive: true);
        }
    }

    /// <summary>
    ///  The cache's folder serves the sets it holds whole: the BBC Micro's without its DFS builds them all; the Atari's
    ///  OS without Atari BASIC runs with BASIC built, which the ROM row says of BASIC alone; and an 810 firmware there
    ///  of the wrong size is passed over for the build, though a folder the launch names refuses it.
    /// </summary>
    [TestMethod]
    [DoNotParallelize]
    public void TheCachesFolderServesTheSetsItHolds()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-roms-{Guid.NewGuid():N}");
        string extract = Path.Join(root, "atari8-roms", "extract");
        Directory.CreateDirectory(Path.Join(extract, "a800"));
        Directory.CreateDirectory(Path.Join(extract, "atari810"));
        Directory.CreateDirectory(Path.Join(root, "bbc-roms", "extract", "bbcb"));
        string?[] saved = [.. s_variables.Select(Environment.GetEnvironmentVariable)];
        try
        {
            Environment.SetEnvironmentVariable("RETROCORE_CACHE", root);
            Environment.SetEnvironmentVariable("RETROCORE_ATARI_ROMS", value: null);
            Environment.SetEnvironmentVariable("RETROCORE_BBC_ROMS", value: null);

            File.WriteAllBytes(Path.Join(root, "bbc-roms", "extract", "bbcb", "os12.rom"), new byte[16384]);
            using (BbcDebugTarget target = BbcDebugTarget.Launch(Quiet()))
            {
                target.SdkRoms.Should().BeTrue("the cache's folder holds only the MOS");
            }

            File.WriteAllBytes(Path.Join(extract, "a800", "co12399b.rom"), new byte[2048]);
            File.WriteAllBytes(Path.Join(extract, "a800", "co12499b.rom"), new byte[4096]);
            File.WriteAllBytes(Path.Join(extract, "a800", "co14599b.rom"), new byte[4096]);
            File.WriteAllBytes(Path.Join(extract, "atari810", "810rom_b.bin"), new byte[100]);
            File.WriteAllBytes(Path.Join(extract, "basic-revc.rom"), new byte[100]);
            JsonObject drive = new()
            {
                ["diskDrives"] = 1,
                ["sound"] = "off"
            };

            using (AtariDebugTarget target = AtariDebugTarget.Launch(drive))
            {
                target.SdkRoms.Should().BeFalse("the cache's folder holds the OS");
                Value(target.Hardware(), "rom").Should().Be("OS, floating point, Atari BASIC rev. C from the SDK's source");
                Value(target.Hardware(), "disk").Should().Be("1 × 810, firmware rev. C", "the cache's 810 chip is short");
                target.SdkBasic.Should().BeTrue("the cache's BASIC is short");
            }

            JsonObject sdk = new()
            {
                ["roms"] = "sdk",
                ["sound"] = "off"
            };

            using (AtariDebugTarget target = AtariDebugTarget.Launch(sdk))
            {
                Value(target.Hardware(), "rom").Should().Be(
                    "OS rev. B, floating point, Atari BASIC rev. C, from the SDK's sources");
            }

            Action named = () => AtariDebugTarget.Launch(Args(extract, ("diskDrives", 1))).Dispose();
            named.Should().Throw<ArgumentException>()
                .WithMessage("romDirectory's chips cannot be read: 810rom_b.bin is 100 bytes, not 2048.");

            Action namedBasic = () => AtariDebugTarget.Launch(Args(extract)).Dispose();
            namedBasic.Should().Throw<ArgumentException>().WithMessage("*: basic-revc.rom is 100 bytes, not 8192.");
        }
        finally
        {
            for (int index = 0; index < s_variables.Length; index++)
            {
                Environment.SetEnvironmentVariable(s_variables[index], saved[index]);
            }

            Directory.Delete(root, recursive: true);
        }
    }

    // A launch's arguments with the sound off.
    private static JsonObject Quiet() => new()
    {
        ["sound"] = "off"
    };

    // A launch's arguments with the sound off, on the dumps in a folder.
    private static JsonObject Args(string romDirectory, params (string Name, JsonNode Value)[] more)
    {
        JsonObject args = new()
        {
            ["romDirectory"] = romDirectory,
            ["sound"] = "off"
        };

        foreach ((string name, JsonNode value) in more) { args[name] = value; }
        return args;
    }

    private static string Value(IReadOnlyList<HardwareRow> rows, string id) => rows.Single(row => row.Id == id).Value;
}
