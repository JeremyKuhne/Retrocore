// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Sol;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Tests for <see cref="SolDebugTarget"/>, <see cref="SolSdkModules"/>, <see cref="OffMachine"/>,
///  <see cref="MediaSpeedPolicy"/>, and <see cref="MachineCatalog"/> entries for the Sol-20 and Sol-10.
/// </summary>
[TestClass]
public sealed class SolDebugTargetTests
{
    private readonly string _folder = Directory.CreateTempSubdirectory("retrocore-sol-debug-").FullName;

    /// <summary>
    ///  Deletes temporary files created by the test.
    /// </summary>
    [TestCleanup]
    public void Cleanup() => Directory.Delete(_folder, recursive: true);

    /// <summary>
    ///  Launching with an explicit empty <c>romDirectory</c> throws <see cref="MissingRomsException"/>, while
    ///  <c>roms: "auto"</c> (without dumps) and <c>roms: "sdk"</c> build SOLOS from <c>Solos.asm</c>, and non-SOLOS
    ///  personalities refuse <c>roms: "sdk"</c>.
    /// </summary>
    [TestMethod]
    public void LaunchWithoutDumpsThrowsMissingRoms()
    {
        string empty = Directory.CreateDirectory(Path.Join(_folder, "empty")).FullName;
        Action namedEmpty = () => SolDebugTarget.Launch(new JsonObject { ["romDirectory"] = empty });
        namedEmpty.Should().Throw<MissingRomsException>()
            .Which.Message.Should().Contain("solos.bin").And.Contain("romDirectory");

        using (SolDebugTarget sdk = SolDebugTarget.Launch(new JsonObject { ["roms"] = "sdk" }))
        {
            sdk.PersonalityName.Should().Be("SOLOS");
            sdk.Machine.Roms.Personality.Length.Should().Be(SolRoms.MaximumPersonalitySize);
        }

        string rom = WriteSolosDump("solos.bin");
        Action conflict = () => SolDebugTarget.Launch(new JsonObject { ["rom"] = rom, ["roms"] = "sdk" });
        conflict.Should().Throw<ArgumentException>().WithMessage("*roms is sdk*");

        foreach (string personality in (string[])["consol", "bootload", "dpmon"])
        {
            Action refuseSdk = () => SolDebugTarget.Launch(new JsonObject
            {
                ["personality"] = personality,
                ["roms"] = "sdk"
            });

            refuseSdk.Should().Throw<ArgumentException>().WithMessage("*only SOLOS has an SDK source*");

            Action missing = () => SolDebugTarget.Launch(new JsonObject
            {
                ["personality"] = personality,
                ["romDirectory"] = empty
            });

            missing.Should().Throw<MissingRomsException>().WithMessage($"*{personality}.bin*");
        }

        string? previousRoms = Environment.GetEnvironmentVariable(SolDebugTarget.RomVariable);
        try
        {
            Environment.SetEnvironmentVariable(SolDebugTarget.RomVariable, value: null);
            using SolDebugTarget sdk = SolDebugTarget.Launch(new JsonObject { ["roms"] = "sdk" });
            sdk.SdkRoms.Should().BeTrue();
            sdk.PersonalityName.Should().Be("SOLOS");
            sdk.Hardware().Single(row => row.Id == "personality").Value
                .Should().Contain("from the SDK's source");

            using SolDebugTarget auto = SolDebugTarget.Launch(new JsonObject { ["roms"] = "auto" });
            if (auto.SdkRoms)
            {
                auto.Hardware().Single(row => row.Id == "personality").Value
                    .Should().Contain("from the SDK's source");
            }
        }
        finally
        {
            Environment.SetEnvironmentVariable(SolDebugTarget.RomVariable, previousRoms);
        }

        string validFolder = WriteDumpFolder("solos.bin");
        using SolDebugTarget fromDump = SolDebugTarget.Launch(new JsonObject { ["romDirectory"] = validFolder });
        fromDump.SdkRoms.Should().BeFalse();
        fromDump.Hardware().Single(row => row.Id == "personality").Value
            .Should().NotContain("from the SDK's source");

        LaunchRoms.Holds(new JsonObject { ["machine"] = "sol" }, validFolder, args => _ = SolDebugTarget.Launch(args))
            .Should().BeTrue();

        LaunchRoms.Holds(new JsonObject { ["machine"] = "sol" }, empty, args => _ = SolDebugTarget.Launch(args))
            .Should().BeFalse();
    }

    /// <summary>
    ///  Launch defaults and options configure Sol-20 and Sol-10 models, switches, serial, display, and cassettes.
    /// </summary>
    [TestMethod]
    public void LaunchTakesDefaultsAndOptions()
    {
        string romDir = WriteDumpFolder("solos.bin");
        using SolDebugTarget defaults = SolDebugTarget.Launch(new JsonObject { ["romDirectory"] = romDir });
        SolConfiguration config = defaults.Machine.Configuration;
        config.Model.Should().Be(SolModel.Sol20);
        config.EffectiveRamKilobytes.Should().Be(48);
        config.SenseSwitches.Should().Be(0xFF);
        config.CharacterSet.Should().Be(SolCharacterSet.Mcm6574);
        config.Cursor.Should().Be(SolCursorMode.Solid);
        config.BlankControlCharacters.Should().BeFalse();
        config.ReverseVideo.Should().BeFalse();
        config.UpperCase.Should().BeFalse();
        config.SerialBaudRate.Should().Be(9600);
        config.SerialDataBits.Should().Be(8);
        config.SerialParity.Should().Be(SolSerialParity.None);
        config.SerialStopBits.Should().Be(2);
        config.SerialHalfDuplex.Should().BeFalse();
        defaults.FastCassette.Should().BeTrue();
        defaults.Screen.Should().Be(DebugScreens.White);
        defaults.ThreadName.Should().Be("Sol-20 8080A");
        defaults.PersonalityName.Should().Be("SOLOS");
        defaults.HasPorts.Should().BeTrue();
        defaults.FramesPerSecond.Should().BeApproximately(
            (double)SolTiming.CrystalRate.Hertz / SolTiming.DotsPerFrame,
            0.0001);

        string wav1 = WriteBlankWav("tape1.wav");
        string wav2 = WriteBlankWav("tape2.wav");
        using SolDebugTarget configured = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["model"] = "sol-10",
            ["characterSet"] = "6575",
            ["cursor"] = "blinking",
            ["blankControlCharacters"] = true,
            ["reverseVideo"] = true,
            ["upperCase"] = true,
            ["switches"] = 0x5A,
            ["baudRate"] = 1200,
            ["serialDataBits"] = 7,
            ["serialParity"] = "even",
            ["serialStopBits"] = 1,
            ["serialHalfDuplex"] = true,
            ["screen"] = DebugScreens.Amber,
            ["fastCassette"] = false,
            ["cassette"] = wav1,
            ["cassette2"] = wav2
        });

        SolConfiguration set = configured.Machine.Configuration;
        set.Model.Should().Be(SolModel.Sol10);
        set.EffectiveRamKilobytes.Should().Be(0);
        set.CharacterSet.Should().Be(SolCharacterSet.Mcm6575);
        set.Cursor.Should().Be(SolCursorMode.Blinking);
        set.BlankControlCharacters.Should().BeTrue();
        set.ReverseVideo.Should().BeTrue();
        set.UpperCase.Should().BeTrue();
        set.SenseSwitches.Should().Be(0x5A);
        set.SerialBaudRate.Should().Be(1200);
        set.SerialDataBits.Should().Be(7);
        set.SerialParity.Should().Be(SolSerialParity.Even);
        set.SerialStopBits.Should().Be(1);
        set.SerialHalfDuplex.Should().BeTrue();
        configured.Screen.Should().Be(DebugScreens.Amber);
        configured.FastCassette.Should().BeFalse();
        configured.ThreadName.Should().Be("Sol-10 8080A");
        configured.Machine.Cassette1.Tape.Should().NotBeNull();
        configured.Machine.Cassette2.Tape.Should().NotBeNull();
    }

    /// <summary>
    ///  Invalid launch options and conflicting aliases are rejected.
    /// </summary>
    [TestMethod]
    public void LaunchRejectsInvalidAndConflictingOptions()
    {
        string romDir = WriteDumpFolder("solos.bin");
        Refuse(new JsonObject { ["romDirectory"] = romDir, ["model"] = "sol10", ["ramKilobytes"] = 16 })
            .Should().Contain("Sol-10");

        Refuse(new JsonObject { ["romDirectory"] = romDir, ["model"] = "sol20", ["ramKilobytes"] = 64 })
            .Should().Contain("48 KB");

        Refuse(new JsonObject { ["romDirectory"] = romDir, ["senseSwitches"] = 1, ["switches"] = 2 })
            .Should().Contain("different");

        Refuse(new JsonObject { ["romDirectory"] = romDir, ["baudRate"] = 300, ["serialBaudRate"] = 1200 })
            .Should().Contain("different");

        Refuse(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["cassette"] = WriteBlankWav("a.wav"),
            ["cassette1"] = WriteBlankWav("b.wav")
        }).Should().Contain("different");

        Refuse(new JsonObject { ["romDirectory"] = romDir, ["personality"] = "unknown" })
            .Should().Contain("personality");

        Refuse(new JsonObject { ["romDirectory"] = romDir, ["characterSet"] = "9999" })
            .Should().Contain("characterSet");

        Refuse(new JsonObject { ["romDirectory"] = romDir, ["cursor"] = "block" })
            .Should().Contain("cursor");

        Refuse(new JsonObject { ["romDirectory"] = romDir, ["serialParity"] = "mark" })
            .Should().Contain("serialParity");
    }

    /// <summary>
    ///  All four personality module selectors resolve from direct folders and <c>sol20</c> subfolders, including
    ///  <c>4.1_s3.bin</c> for SOLOS.
    /// </summary>
    /// <param name="personality">The launch <c>personality</c> option.</param>
    /// <param name="fileName">The expected dump filename.</param>
    /// <param name="expectedLabel">The expected display label.</param>
    /// <param name="size">The dump length in bytes.</param>
    /// <param name="nested">Whether to place the dump under a <c>sol20</c> subfolder.</param>
    [TestMethod]
    [DataRow("solos", "solos.bin", "SOLOS", 0x800, false)]
    [DataRow("solos", "4.1_s3.bin", "SOLOS", 0x800, true)]
    [DataRow("consol", "consol.bin", "CONSOL", 0x400, false)]
    [DataRow("bootload", "bootload.bin", "BOOTLOAD", 0x800, true)]
    [DataRow("dpmon", "dpmon.bin", "DPMON", 0x800, false)]
    public void LaunchResolvesAllPersonalityModules(
        string personality,
        string fileName,
        string expectedLabel,
        int size,
        bool nested)
    {
        string romDir = Path.Join(_folder, $"{personality}-{fileName}");
        string targetDir = nested ? Path.Join(romDir, "sol20") : romDir;
        Directory.CreateDirectory(targetDir);
        byte[] bytes = personality == "solos"
            ? SolSdkModules.AssembleSolos().Sections[0].Bytes.ToArray()
            : [.. Enumerable.Repeat((byte)0x00, size)];

        File.WriteAllBytes(Path.Join(targetDir, fileName), bytes);
        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["personality"] = personality
        });

        target.PersonalityName.Should().Be(expectedLabel);
        target.Machine.Roms.Personality.Length.Should().Be(size);
    }

    /// <summary>
    ///  <see cref="SolDebugTarget.Load"/> and setting a non-zero <see cref="SolDebugTarget.ProgramCounter"/> expire
    ///  the post-reset <c>PHANTOM</c> swap, while normal launch and reset keep <c>PHANTOM</c> armed at <c>$0000</c>.
    /// </summary>
    [TestMethod]
    public void LoadAndNonZeroPcExpirePhantomAndRespectModelRam()
    {
        string romDir = WriteDumpFolder("solos.bin");
        using SolDebugTarget sol20 = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["model"] = "sol20"
        });

        sol20.DefaultLoadAddress.Should().Be(0x0100);
        sol20.ProgramArea.Should().Be(SolMemoryArea.Ram);
        sol20.Machine.Bus.IsPhantomActive.Should().BeTrue();
        sol20.Regions.Select(region => region.Name)
            .Should().Equal("S-100 RAM", "Personality ROM", "System RAM", "Display RAM");

        sol20.Load(0x0100, [0x3E, 0x42, 0x76]);
        sol20.Machine.Bus.IsPhantomActive.Should().BeFalse();
        sol20.Peek(0x0100).Should().Be(0x3E);
        sol20.Peek(0x0101).Should().Be(0x42);
        sol20.Reset();
        sol20.Machine.Bus.IsPhantomActive.Should().BeTrue();
        sol20.ProgramCounter = 0x0100;
        sol20.Machine.Bus.IsPhantomActive.Should().BeFalse();

        Action outOfRam = () => sol20.Load(0xD000, [0x00]);
        outOfRam.Should().Throw<ArgumentException>().WithMessage("*do not fit*");

        using SolDebugTarget sol10 = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["model"] = "sol10"
        });

        sol10.DefaultLoadAddress.Should().Be(0xCAB4);
        sol10.ProgramArea.Should().Be(SolMemoryArea.SystemRam);
        sol10.Regions.Select(region => region.Name)
            .Should().Equal("Personality ROM", "System RAM", "Display RAM");

        sol10.Load(0xCAB4, [0x00, 0x76]);
        sol10.Machine.Bus.IsPhantomActive.Should().BeFalse();
        sol10.Peek(0xCAB5).Should().Be(0x76);
        sol10.MaximumKey.Should().Be((int)SolKey.Clear);
        sol10.Key((int)SolKey.Keypad0).Should().BeFalse();
        Action keypadOnSol10 = () => sol10.Requests["sol/key"](new JsonObject
        {
            ["key"] = (int)SolKey.Keypad0,
            ["pressed"] = true
        });

        keypadOnSol10.Should().Throw<ArgumentException>().WithMessage("*Sol-10*");

        Action s100OnSol10 = () => sol10.Load(0x0100, [0x00]);
        s100OnSol10.Should().Throw<ArgumentException>().WithMessage("*system RAM*");
    }

    /// <summary>
    ///  <see cref="SolSdkModules.Add"/> attaches <c>Solos.asm</c> symbols and <c>$C800</c>/<c>$CC00</c> equates to a
    ///  matching SOLOS ROM, and leaves non-SOLOS ROMs such as CONSOL unmapped.
    /// </summary>
    [TestMethod]
    public void AddSdkModulesMapsOnlyMatchingSolos()
    {
        string romDir = WriteDumpFolder("solos.bin");
        using SolDebugTarget solos = SolDebugTarget.Launch(new JsonObject { ["romDirectory"] = romDir });
        DebugInfo debug = new();
        solos.AddSdkModules(debug, directory: null);
        debug.Modules.Should().ContainSingle();
        debug.Resolve("Start", solos).Should().Be(0xC000u);
        debug.Resolve("CharacterOut", solos).Should().BePositive();
        debug.Resolve("Commands::Prompt", solos).Should().BePositive();
        debug.Resolve("ScreenMemory", solos).Should().Be(0xCC00u);
        debug.Resolve("UserInputDriver", solos).Should().Be(0xC800u);
        debug.Modules[0].AddressConstants.Should()
            .Contain(constant => constant.Name == "ScreenMemory" && constant.Value == 0xCC00);

        debug.Modules[0].AddressConstants.Should()
            .Contain(constant => constant.Name == "UserInputDriver" && constant.Value == 0xC800);

        byte[] consolBytes = new byte[SolRoms.HalfPersonalitySize];
        string consolPath = Path.Join(romDir, "consol.bin");
        File.WriteAllBytes(consolPath, consolBytes);
        using SolDebugTarget consol = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["personality"] = "consol"
        });

        DebugInfo consolDebug = new();
        consol.AddSdkModules(consolDebug, directory: null);
        consolDebug.Modules.Should().BeEmpty();
    }

    /// <summary>
    ///  <see cref="SolSdkModules.SourceDirectory"/> accepts <c>&lt;sdk&gt;</c>, <c>&lt;sdk&gt;/Roms</c>,
    ///  <c>&lt;sdk&gt;/Roms/Sol</c>, and a folder containing <c>Solos.asm</c> directly, and dump-free launches map
    ///  SOLOS symbols cleanly.
    /// </summary>
    [TestMethod]
    public void SdkRomsAcceptsEveryFolderShapeAndMapsSymbols()
    {
        string sdkRoot = SdkModules.SdkDirectory;
        string romsRoot = SdkModules.RomDirectory;
        string solFolder = SolSdkModules.RomDirectory;
        foreach (string shape in (string[])[sdkRoot, romsRoot, solFolder])
        {
            using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
            {
                ["roms"] = "sdk",
                ["sdkRoms"] = shape
            });

            target.SdkRoms.Should().BeTrue();
            DebugInfo debug = new();
            target.AddSdkModules(debug, shape);
            debug.Modules.Should().ContainSingle();
            debug.Resolve("CharacterOut", target).Should().Be(0xC019u);
            debug.Resolve("UserArea", target).Should().Be(0xCAB4u);
        }
    }

    /// <summary>
    ///  Screen state exposes 16×64 character rows and <c>576×208</c> RGBA video tinted to the selected phosphor, and
    ///  hardware/chip inspection lists all onboard subsystems.
    /// </summary>
    [TestMethod]
    public void ScreenStateHardwareAndChipsReportOnboardState()
    {
        string romDir = WriteDumpFolder("solos.bin");
        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["screen"] = DebugScreens.Green
        });

        target.Machine.Display.PokeRam(0, (byte)'H');
        target.Machine.Display.PokeRam(1, (byte)'i');
        JsonObject screen = target.ScreenState();
        screen["columns"]?.GetValue<int>().Should().Be(64);
        JsonArray rows = screen["rows"].Should().BeOfType<JsonArray>().Subject;
        rows.Count.Should().Be(16);
        rows[0]?.GetValue<string>().Should().StartWith("Hi");
        JsonObject video = screen["video"].Should().BeOfType<JsonObject>().Subject;
        video["width"]?.GetValue<int>().Should().Be(576);
        video["height"]?.GetValue<int>().Should().Be(208);

        ReadOnlySpan<byte> pixels = target.RenderVideo();
        pixels.Length.Should().Be(576 * 208 * 4);
        target.Screen.Should().Be(DebugScreens.Green);

        target.Hardware().Select(row => row.Id).Should().Equal(
            "model",
            "personality",
            "memory",
            "display",
            "keyboard",
            "serial",
            "parallel",
            "cassette",
            "disk",
            "switches");

        target.Chips.Select(chip => chip.Name).Should()
            .Equal("Display", "Keyboard", "Serial", "Parallel", "Cassette", "System");

        using SolDebugTarget sol10 = SolDebugTarget.Launch(new JsonObject
        {
            ["romDirectory"] = romDir,
            ["model"] = "sol10"
        });

        sol10.Hardware().Select(row => row.Id).Should().Equal(
            "model", "personality", "memory", "display", "keyboard", "serial", "parallel", "cassette", "switches");
    }

    /// <summary>
    ///  <c>retro/media</c> supports cassette 1 and 2 <c>.wav</c> insert, record, and eject, plus printer and serial
    ///  output device recording.
    /// </summary>
    [TestMethod]
    public void RetroMediaHandlesCassettesAndOutputDevices()
    {
        string romDir = WriteDumpFolder("solos.bin");
        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject { ["romDirectory"] = romDir });
        string playPath = WriteBlankWav("play.wav");
        string recPath = Path.Join(_folder, "rec.wav");
        string printerPath = Path.Join(_folder, "printer.txt");
        string serialPath = Path.Join(_folder, "serial.txt");

        JsonObject inserted = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "cassette1",
            ["action"] = "insert",
            ["path"] = playPath
        });

        inserted["cassette1"]?["mounted"]?.GetValue<bool>().Should().BeTrue();
        target.Machine.Cassette1.Mode.Should().Be(TapeMode.Playing);

        JsonObject recorded = target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "cassette2",
            ["action"] = "record",
            ["path"] = recPath,
            ["new"] = true
        });

        recorded["cassette2"]?["mode"]?.GetValue<string>().Should().Be("recording");
        target.Machine.Cassette2.Mode.Should().Be(TapeMode.Recording);
        File.Exists(recPath).Should().BeTrue();

        target.Requests["retro/media"](new JsonObject
        {
            ["device"] = "cassette1",
            ["action"] = "eject"
        })["cassette1"]?["mounted"]?.GetValue<bool>().Should().BeFalse();

        try
        {
            target.Requests["retro/media"](new JsonObject
            {
                ["device"] = "printer",
                ["action"] = "record",
                ["path"] = printerPath
            });

            target.Requests["retro/media"](new JsonObject
            {
                ["device"] = "serial",
                ["action"] = "record",
                ["path"] = serialPath
            });

            File.Exists(printerPath).Should().BeTrue();
            File.Exists(serialPath).Should().BeTrue();
        }
        finally
        {
            target.Requests["retro/media"](new JsonObject { ["device"] = "printer", ["action"] = "eject" });
            target.Requests["retro/media"](new JsonObject { ["device"] = "serial", ["action"] = "eject" });
        }
    }

    /// <summary>
    ///  <see cref="OffMachine"/>, <see cref="MediaSpeedPolicy"/>, and <see cref="MachineCatalog"/> include Sol-20
    ///  before Sol-10 and wire fast cassette speed control.
    /// </summary>
    [TestMethod]
    public void OffMachineMediaSpeedAndCatalogSupportSol()
    {
        string romDir = WriteDumpFolder("solos.bin");
        JsonObject described = OffMachine.Describe(new JsonObject
        {
            ["configuration"] = new JsonObject
            {
                ["machine"] = "sol",
                ["model"] = "sol20",
                ["romDirectory"] = romDir
            }
        });

        described["devices"].Should().BeOfType<JsonArray>().Which.Select(node => (string?)node?["id"])
            .Should().Equal("cassette1", "cassette2", "printer", "serial");

        using SolDebugTarget target = SolDebugTarget.Launch(new JsonObject { ["romDirectory"] = romDir });
        MediaSpeedPolicy policy = new(target);
        policy.Set(tape: true, MediaSpeed.Normal);
        target.FastCassette.Should().BeFalse();
        policy.Set(tape: true, MediaSpeed.Fast);
        target.FastCassette.Should().BeTrue();

        int sol20Index = -1;
        int sol10Index = -1;
        for (int index = 0; index < MachineCatalog.Machines.Count; index++)
        {
            if (MachineCatalog.Machines[index].Id == "sol20") { sol20Index = index; }
            if (MachineCatalog.Machines[index].Id == "sol10") { sol10Index = index; }
        }

        sol20Index.Should().BeGreaterThanOrEqualTo(0);
        sol10Index.Should().Be(sol20Index + 1);
        MachineCatalog.Find(new JsonObject { ["machine"] = "sol" })?.Id.Should().Be("sol20");
        MachineCatalog.Find(new JsonObject { ["machine"] = "sol", ["model"] = "sol-10" })?.Id.Should().Be("sol10");
    }

    /// <summary>
    ///  Creates a temporary folder holding a synthetic <c>solos.bin</c> assembled from <c>Solos.asm</c>.
    /// </summary>
    /// <returns>The path of the created directory.</returns>
    internal static string RomFolder()
    {
        string folder = Directory.CreateTempSubdirectory("retrocore-sol-roms-").FullName;
        File.WriteAllBytes(Path.Join(folder, "solos.bin"), SolSdkModules.AssembleSolos().Sections[0].Bytes.ToArray());
        return folder;
    }

    private static string Refuse(JsonObject args)
    {
        Action launch = () => SolDebugTarget.Launch(args);
        return launch.Should().Throw<ArgumentException>().Which.Message;
    }

    private string WriteDumpFolder(string fileName)
    {
        string romDir = Directory.CreateDirectory(Path.Join(_folder, "roms")).FullName;
        File.WriteAllBytes(Path.Join(romDir, fileName), SolSdkModules.AssembleSolos().Sections[0].Bytes.ToArray());
        return romDir;
    }

    private string WriteSolosDump(string fileName)
    {
        string path = Path.Join(_folder, fileName);
        File.WriteAllBytes(path, SolSdkModules.AssembleSolos().Sections[0].Bytes.ToArray());
        return path;
    }

    private string WriteBlankWav(string fileName)
    {
        string path = Path.Join(_folder, fileName);
        File.WriteAllBytes(path, new LevelTapeCodec().Encode(new LevelTape().Snapshot()).Bytes);
        return path;
    }
}
