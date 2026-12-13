// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Media.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Perf;

/// <summary>
///  A machine to measure: how to build it, the keys its boot asks for, the prompt it idles at, and what it needs
///  that might be missing.
/// </summary>
/// <param name="Name">The benchmark's name for it.</param>
/// <param name="Prompt">The start of a screen row that shows it is at its prompt.</param>
/// <param name="Keys">The keys its boot asks for, such as Return for MEMORY SIZE?.</param>
/// <param name="Missing">Why it cannot be built, or null.</param>
/// <param name="Build">Builds it at power-on.</param>
internal sealed record MachineLoopCase(string Name, string Prompt, string Keys, Func<string?> Missing, Func<MachineLoop> Build)
{
    /// <summary>
    ///  Gets the bytes to write once it is at its prompt, so that it stays there.
    /// </summary>
    internal IReadOnlyList<(ushort Address, byte Value)> Pokes { get; init; } = [];

    /// <summary>
    ///  Gets the emulated seconds it runs after its last key, boot or typed, long enough for its prompt to show.
    /// </summary>
    internal int Settle { get; init; } = MachineLoop.SettleSeconds;

    /// <summary>
    ///  Gets the emulated seconds it runs before its first key, boot or typed, for a boot that asks late, as a DOS
    ///  does.
    /// </summary>
    internal int Lead { get; init; }

    /// <summary>
    ///  Gets text typed quickly at its prompt once booted, such as a program that keeps a drive busy, each piece
    ///  <see cref="TypedPause"/> after the last; its <see cref="Prompt"/> is then what that shows.
    /// </summary>
    internal IReadOnlyList<string> Typed { get; init; } = [];

    /// <summary>
    ///  Gets the emulated seconds before each piece of <see cref="Typed"/>, long enough for the last to have acted.
    /// </summary>
    internal int TypedPause { get; init; } = 2;

    /// <summary>
    ///  Gets whether it keeps a drive busy, which setup checks the drive reports.
    /// </summary>
    internal bool Active => Name.EndsWith("-active", StringComparison.Ordinal);

    // The folder of external files the tests read: RETROCORE_CACHE, or %USERPROFILE%\Retrocore.
    private static string ExternalRoot => Environment.GetEnvironmentVariable("RETROCORE_CACHE")
        ?? Path.Join(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Retrocore");

    // The Altair's CP/M 2.2b disk, where AltairDiskTests reads it.
    private static string AltairDisk => Path.Join(
        Environment.GetEnvironmentVariable("RETROCORE_ALTAIR_DISK") ?? Path.Join(ExternalRoot, "altair-disk"),
        "cpm22b-56k.dsk");

    // The Model 100's ROM folder, where Trs80Model100RomTests reads it.
    private static string Model100Roms =>
        Environment.GetEnvironmentVariable("RETROCORE_TRS80M100_ROMS") is { Length: > 0 } configured
            ? configured
            : Path.Join(ExternalRoot, "trs80m100-roms");

    // The folder holding MAME's c4040 set, where PetMachineTests reads the PET's dumps.
    private static string PetRomDirectory => Environment.GetEnvironmentVariable("RETROCORE_PET_ROMS")
        ?? Path.Join(ExternalRoot, "pet-roms", "extract");

    // The disks the drive cases boot, where the tests read them.
    private static string AtariMedia => Path.Join(ExternalRoot, "atari8-media");

    private static string Trs80Disks => Path.Join(ExternalRoot, "trs80-disks");

    private static string KayproDisks => Environment.GetEnvironmentVariable("RETROCORE_KAYPRO")
        ?? Path.Join(ExternalRoot, "kaypro");

    private static string Apple3Disks => Environment.GetEnvironmentVariable("RETROCORE_APPLE3_DISKS")
        ?? Path.Join(ExternalRoot, "apple3-disks");

    // MAME's c64 set, where C64MachineTests reads it.
    private static string C64RomDirectory => Path.Join(
        Environment.GetEnvironmentVariable("RETROCORE_C64_ROMS") ?? Path.Join(ExternalRoot, "c64-roms", "extract"),
        "c64");

    /// <summary>
    ///  Gets every machine measured.
    /// </summary>
    internal static IReadOnlyList<MachineLoopCase> All { get; } =
    [
        // Level II asks MEM SIZE?; the Model III asks Cass? and then Memory Size?.
        Launch("trs80-model1", "READY", "\r", """{ "machine": "trs80-model1" }"""),
        Launch("trs80-model3", "READY", "\r\r", """{ "machine": "trs80-model3" }"""),
        Launch("pet", "READY.", "", """{ "machine": "pet" }"""),
        Launch("vic20-1541", "READY.", "", """{ "machine": "vic20", "diskUnits": [8] }"""),

        // A 4040 on the IEEE-488 bus, idle with no disk in it.
        new("pet-4040", "READY.", "",
            () => PetDebugTarget.LoadDiskRoms(PetRomDirectory).ContainsKey("4040")
                ? null
                : $"the 4040's ROMs, MAME's c4040 set, are not in {PetRomDirectory} (RETROCORE_PET_ROMS).",
            () => new DebugTargetLoop(new JsonObject
            {
                ["machine"] = "pet",
                ["diskUnits"] = new JsonArray(8),
                ["driveRomDirectory"] = PetRomDirectory
            })),
        Launch("atari800", "READY", "", """{ "machine": "atari800" }"""),
        Launch("coco2", "OK", "", """{ "machine": "coco" }"""),
        Launch("coco3", "OK", "", """{ "machine": "coco", "model": "coco3" }"""),
        Launch("bbc", ">", "", """{ "machine": "bbc" }"""),

        // The clock is set, as it otherwise starts at the host's time. The ROM turns the power off after ten idle
        // minutes, and the CPU then stops, so the power-off timer ($F931) and the POWER setting it reloads from
        // ($F657) are cleared to 0, never off, as POWER CONT does.
        new("trs80-model100", "Select:", "",
            MissingModel100Rom,
            () => new DebugTargetLoop(new JsonObject
            {
                ["machine"] = "trs80-model100",
                ["romDirectory"] = Model100Roms,
                ["time"] = "2026-01-01T00:00:00"
            }))
        {
            Pokes = [(0xF931, 0), (0xF657, 0)]
        },

        new("altair-cpm", "A>", "",
            () => File.Exists(AltairDisk) ? null : $"its CP/M disk, {AltairDisk}, is missing (RETROCORE_ALTAIR_DISK).",
            () => new DebugTargetLoop(new JsonObject
            {
                ["machine"] = "altair",
                ["disks"] = new JsonArray(AltairDisk)
            })),

        new("c64", "READY.", "",
            MissingC64Roms,
            () => new C64Loop(C64Roms.LoadFromDirectory(C64RomDirectory))),

        // Drives and disk controllers attached and idle, where the motors stop: each machine booted from its disk to
        // the prompt it then waits at (BASIC's on the Atari, with DOS 2.0S under it, and Business BASIC's on the Apple
        // III), and the CoCo, whose Disk BASIC idles with no disk. LDOS asks the date and the time, which a Return
        // skips, about 10 seconds in; TRSDOS 2.0a asks both about 40 seconds in, after its title.
        Booted("atari800-810", "READY", "", 30, "atari800", AtariMedia, "810_Master_Disk_DOS_2.0s_1980_Atari.atr"),
        Booted("trs80-model1-fdc", "NEWDOS/80 READY", "", 10, "trs80-model1", Trs80Disks, "NEWDOS_80sssd_jv1.DSK"),
        Booted("trs80-model3-fdc", "LDOS Ready", "11/30/86\r\r", 10, "trs80-model3", Trs80Disks, "LDOS513.dsk") with
        {
            Lead = 10
        },
        Booted("trs80-model2", "TRSDOS READY", "11/30/1986\r12.00.00\r", 10, "trs80-model2", Trs80Disks,
            "M2TRSDOS20A.imd") with
        {
            Lead = 40
        },
        Booted("kaypro2", "A>", "", 10, "kaypro2", KayproDisks, "cpm22-rom149.img"),
        Launch("coco2-fdc", "OK", "", """{ "machine": "coco", "diskController": true }"""),
        Booted("apple3", ")", "", 60, "apple3", Apple3Disks, "Apple3BusBasic1.23.dsk"),

        // Drives kept busy, as a Fast load's unpaced cycles run: a program that reads the disk again and again (its
        // directory, or on the Commodore drives the BAM, with Initialize), and in place of the prompt what it shows.
        new("coco2-fdc-active", "LOOP", "",
            () => null,
            () => ScratchDisk(BlankCocoDisk(), disk => new JsonObject
            {
                ["machine"] = "coco",
                ["disks"] = new JsonArray(disk)
            }))
        {
            Typed = ["10 DIR:PRINT\"LOOP\"\r20 GOTO 10\rRUN\r"],
            Settle = 10
        },
        Booted("trs80-model1-fdc-active", "DRIVE", "", 10, "trs80-model1", Trs80Disks, "NEWDOS_80sssd_jv1.DSK") with
        {
            Lead = 10,
            TypedPause = 10,
            Typed = ["BASIC\r", "\r", "10 CMD\"DIR 0\"\r20 GOTO 10\rRUN\r"]
        },
        Booted("trs80-model3-fdc-active", "DRIVE", "11/30/86\r\r", 10, "trs80-model3", Trs80Disks, "TRSDOS13.dmk") with
        {
            Lead = 10,
            TypedPause = 10,
            Typed = ["BASIC\r", "\r", "\r", "10 CMD\"D:0\"\r20 GOTO 10\rRUN\r"]
        },
        Booted("trs80-model2-active", "LOOP", "11/30/1986\r12.00.00\r", 10, "trs80-model2", Trs80Disks,
            "M2TRSDOS20A.imd") with
        {
            Lead = 40,
            TypedPause = 10,
            Typed = ["BASIC\r", "\r", "10 SYSTEM \"DIR\":PRINT \"LOOP\"\r20 GOTO 10\rRUN\r"]
        },
        Booted("kaypro2-active", "MOVCPM", "", 10, "kaypro2", KayproDisks, "cpm22-rom149.img", "MBasic.img") with
        {
            Lead = 10,
            TypedPause = 15,
            Typed = ["B:MBASIC\r", "10 FILES:GOTO 10\rRUN\r"]
        },
        Booted("atari800-810-active", "LOOP", "", 10, "atari800", AtariMedia,
            "810_Master_Disk_DOS_2.0s_1980_Atari.atr") with
        {
            Lead = 30,
            Typed = ["10 OPEN #1,6,0,\"D:*.*\":CLOSE #1:PRINT \"LOOP\":GOTO 10\rRUN\r"]
        },
        Booted("apple3-active", "*BASIC", "", 20, "apple3", Apple3Disks, "Apple3BusBasic1.23.dsk") with
        {
            Lead = 60,
            Typed = ["10 CATALOG:GOTO 10\rRUN\r"]
        },
        new("vic20-1541-active", "LOOP", "",
            () => null,
            () => ScratchDisk(BlankCommodoreDisk(), disk => new JsonObject
            {
                ["machine"] = "vic20",
                ["diskUnits"] = new JsonArray(8),
                ["disks"] = new JsonArray(disk)
            }))
        {
            Typed = ["10 OPEN1,8,15,\"I\":CLOSE1:PRINT\"LOOP\":GOTO10\rRUN\r"],
            Settle = 10
        },
        new("pet-4040-active", "LOOP", "",
            () => PetDebugTarget.LoadDiskRoms(PetRomDirectory).ContainsKey("4040")
                ? null
                : $"the 4040's ROMs, MAME's c4040 set, are not in {PetRomDirectory} (RETROCORE_PET_ROMS).",
            () => ScratchDisk(BlankCommodoreDisk(), disk => new JsonObject
            {
                ["machine"] = "pet",
                ["diskUnits"] = new JsonArray(8),
                ["driveRomDirectory"] = PetRomDirectory,
                ["disks"] = new JsonArray(disk)
            }))
        {
            Typed = ["10 OPEN1,8,15,\"I0\":CLOSE1:PRINT\"LOOP\":GOTO10\rRUN\r"],
            Settle = 10
        },
    ];

    // A machine that needs nothing outside the repository: its launch assembles its ROMs from the SDK's sources,
    // unless its ROM variable names dumps.
    private static MachineLoopCase Launch(string name, string prompt, string keys, string configuration) =>
        new(name, prompt, keys, () => null, () => new DebugTargetLoop(
            JsonNode.Parse(configuration) as JsonObject ?? throw new InvalidOperationException("A launch is an object.")));

    // A machine booted from a disk, at the prompt it then waits at.
    private static MachineLoopCase Booted(
        string name,
        string prompt,
        string keys,
        int settle,
        string machine,
        string folder,
        params string[] disks)
    {
        string[] paths = [.. disks.Select(disk => Path.Join(folder, disk))];
        return new(name, prompt, keys,
            () => paths.FirstOrDefault(image => !File.Exists(image)) is { } missing
                ? $"its disk, {missing}, is missing (RETROCORE_CACHE; the Kaypro's RETROCORE_KAYPRO, the Apple III's "
                    + "RETROCORE_APPLE3_DISKS)."
                : null,
            () => new DebugTargetLoop(new JsonObject
            {
                ["machine"] = machine,
                ["disks"] = new JsonArray([.. paths.Select(image => JsonValue.Create(image))])
            }))
        {
            Settle = settle
        };
    }

    // A machine on a disk made for it, which it deletes once disposed. Each build makes its own, so the two boots
    // setup compares never share one.
    private static DebugTargetLoop ScratchDisk(string disk, Func<string, JsonObject> configuration)
    {
        try
        {
            return new(configuration(disk), disk);
        }
        catch
        {
            File.Delete(disk);
            throw;
        }
    }

    // A disk as Disk BASIC's DSKINI leaves it, every byte $FF: an empty directory and every granule free.
    private static string BlankCocoDisk()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-perf-coco-{Guid.NewGuid():N}.dsk");
        byte[] disk = new byte[35 * 18 * 256];
        disk.AsSpan().Fill(0xFF);
        File.WriteAllBytes(path, disk);
        return path;
    }

    // A freshly formatted Commodore disk.
    private static string BlankCommodoreDisk()
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-perf-cbm-{Guid.NewGuid():N}.d64");
        File.WriteAllBytes(path, CbmDosDisk.Format("LOOP", "LP").ToD64());
        return path;
    }

    // Why the Model 100 cannot be built: its launch finds its ROM in none of the places it looks.
    private static string? MissingModel100Rom() =>
        Trs80Model100DebugTarget.FindRom(Model100Roms, ["m100rom.m12", "m100.bin", "m100rom.bin"]) is not null
            ? null
            : $"its ROM, m100rom.m12, is not in {Model100Roms} (RETROCORE_TRS80M100_ROMS).";

    // Why the 64 cannot be built: a chip of MAME's set is missing.
    private static string? MissingC64Roms()
    {
        string[] chips = ["901226-01.u3", C64Roms.KernalFile(3), "901225-01.u5"];
        return chips.All(name => File.Exists(Path.Join(C64RomDirectory, name)))
            ? null
            : $"MAME's c64 set is not in {C64RomDirectory} (RETROCORE_C64_ROMS).";
    }
}
