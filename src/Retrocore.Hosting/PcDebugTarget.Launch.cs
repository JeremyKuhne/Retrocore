// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Pc;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class PcDebugTarget
{
    // The machine's variable, and its folder in the cache, where the plans repository's ibmpc-roms assets go.
    private const string RomVariable = "RETROCORE_IBMPC_ROMS";
    private const string RomFolder = "ibmpc-roms/extract";

    // The dumps by MAME's names: the BIOS of October 27, 1982, the first that starts adapters with BIOSes of their own,
    // Cassette BASIC C1.10, the color/graphics adapter's characters and the enhanced one's BIOS.
    private const string BoardSet = "ibm5150";
    private const string BiosName = "1501476.u33";
    private const string CgaSet = "cga";
    private const string CgaName = "5788005.u33";
    private const string EgaSet = "ega";
    private const string EgaName = "6277356.u44";

    private const string Model5150 = "5150";
    private const int MaximumDrives = 4;

    // The BIOS's RESET_FLAG, what Ctrl+Alt+Del puts there, and where the BIOS looks for that in BP, CMP BP,1234h, before it
    // tests the rest of the memory.
    private const uint ResetFlagAddress = 0x472;
    private const int WarmReset = 0x1234;
    private const uint MemoryTestCheck = 0xF_E3E5;

    private static readonly string[] s_basicNames = ["5000019.u29", "5000021.u30", "5000022.u31", "5000023.u32"];

    /// <summary>
    ///  Builds an IBM PC from a launch's arguments: the <c>model</c>, <c>5150</c>, its ROMs, the memory in
    ///  <c>ramKilobytes</c>, <c>16</c>, <c>32</c>, <c>48</c>, or <c>64</c> to <c>640</c> (the default) in steps of 32,
    ///  the <c>displayAdapter</c>, <c>cga</c> (the default) or <c>ega</c>, with the EGA's memory in <c>egaKilobytes</c>,
    ///  <c>64</c>, <c>128</c> or <c>256</c> (the default), and its <c>monitor</c>, <c>enhanced</c> (the default),
    ///  <c>color</c> or <c>monochrome</c>, the <c>floppyDrives</c>, <c>none</c> or one to four of <c>360</c> with commas
    ///  between, or <c>auto</c> (the default), two, or as many as the disks, the disks in <c>disks</c>, for drives A to
    ///  D, with <c>fastDisk</c> false to run them at their own speed, and the <c>sound</c>, <c>speaker</c> (the default)
    ///  or <c>off</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs are MAME's <c>ibm5150</c> set's BIOS and Cassette BASIC, which can be missing, and its <c>cga</c>
    ///   set's character generator or its <c>ega</c> set's BIOS, in <c>romDirectory</c>, <c>RETROCORE_IBMPC_ROMS</c> or
    ///   the cache's <c>ibmpc-roms/extract</c> folder, or in the sets' folders of it. The SDK has no source for them.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static PcDebugTarget Launch(JsonObject args)
    {
        CheckModel(args);
        string?[] disks = args.ImagePaths("disks", "PC-DOS.img");
        PcOptions options = new()
        {
            RamKilobytes = RamOf(args),
            DriveCount = DrivesOf(args.String("floppyDrives"), disks.Length),
            Adapter = AdapterOf(args),
            EgaKilobytes = args.Int("egaKilobytes") ?? 256,
            EgaMonitor = MonitorOf(args)
        };

        if (options.EgaKilobytes is not (64 or 128 or 256))
        {
            throw new ArgumentException($"egaKilobytes is 64, 128 or 256, not {options.EgaKilobytes}.");
        }

        if (disks.Length > options.DriveCount)
        {
            throw new ArgumentException($"There are {disks.Length} disks for {options.DriveCount} floppy drives.");
        }

        PcMachine machine = new(Roms(args, options.Adapter), options);
        PcDebugTarget target = new(machine) { FastDisk = args.Bool("fastDisk") ?? true };
        for (int index = 0; index < disks.Length; index++)
        {
            if (disks[index] is { } disk)
            {
                FloppyMedia.Insert(machine.Bus.Diskettes.Slots[index], disk, FloppyFamily.Pc);
            }
        }

        target.SetSound(args.String("sound") ?? "speaker");
        return target;
    }

    /// <summary>
    ///  What a launch's ROMs lack, or <see langword="null"/> when they are there.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The message, without its full stop.</returns>
    internal static string? MissingRoms(JsonObject args)
    {
        try
        {
            Roms(args, AdapterOf(args));
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    private static void CheckModel(JsonObject args)
    {
        if (args.String("model") is { Length: > 0 } model && model != Model5150)
        {
            throw new ArgumentException($"model must be {Model5150}, not {model}.");
        }
    }

    private static int RamOf(JsonObject args)
    {
        int kilobytes = args.Int("ramKilobytes") ?? 640;
        return kilobytes is 16 or 32 or 48 || (kilobytes is >= 64 and <= 640 && kilobytes % 32 == 0)
            ? kilobytes
            : throw new ArgumentException(
                $"ramKilobytes is 16, 32, 48, or 64 to 640 in steps of 32, not {kilobytes}.");
    }

    private static PcAdapter AdapterOf(JsonObject args) => args.String("displayAdapter") switch
    {
        null or "" or "cga" => PcAdapter.Cga,
        "ega" => PcAdapter.Ega,
        string other => throw new ArgumentException($"displayAdapter must be cga or ega, not {other}.")
    };

    private static EgaMonitor MonitorOf(JsonObject args) => args.String("monitor") switch
    {
        null or "" or "enhanced" => EgaMonitor.Enhanced,
        "color" => EgaMonitor.Color,
        "monochrome" => EgaMonitor.Monochrome,
        string other => throw new ArgumentException($"monitor must be enhanced, color or monochrome, not {other}.")
    };

    private static int DrivesOf(string? given, int disks)
    {
        if (given is null or "" or "auto") { return Math.Clamp(disks, 2, MaximumDrives); }
        if (given == "none") { return 0; }
        string[] names = given.Split(',', StringSplitOptions.TrimEntries);
        if (names.FirstOrDefault(static name => name != "360") is { } other)
        {
            throw new ArgumentException($"An IBM PC's floppy drive is 360, not \"{other}\".");
        }

        return names.Length <= MaximumDrives
            ? names.Length
            : throw new ArgumentException($"floppyDrives is up to four drives, not {names.Length}.");
    }

    private static PcRoms Roms(JsonObject args, PcAdapter adapter)
    {
        bool isEga = adapter == PcAdapter.Ega;
        (string cardSet, string cardName) = isEga ? (EgaSet, EgaName) : (CgaSet, CgaName);
        (PcRoms roms, _) = LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            directory => LaunchRoms.Load(
                () => new PcRoms(
                    File.ReadAllBytes(Chip(directory, BoardSet, BiosName)),
                    Basic(directory),
                    isEga ? [] : File.ReadAllBytes(Chip(directory, cardSet, cardName)),
                    isEga ? File.ReadAllBytes(Chip(directory, cardSet, cardName)) : []),
                $"MAME's {BoardSet} and {cardSet} sets unzipped, each in its folder or both alone"),
            () => throw new MissingRomsException(
                $"The IBM PC needs its ROMs, MAME's {BoardSet} and {cardSet} sets, as the SDK has no build of them: set "
                    + $"romDirectory or {RomVariable} to a folder with {BiosName} and {cardName}, or with folders "
                    + $"{BoardSet} and {cardSet} that have them."));

        return roms;

        // The board starts without Cassette BASIC, but only with all four of its ROMs or none.
        static byte[] Basic(string directory)
        {
            string[] files = [.. s_basicNames.Select(name => Chip(directory, BoardSet, name))];
            return files.Any(File.Exists) ? [.. files.SelectMany(File.ReadAllBytes)] : [];
        }

        static string Chip(string directory, string set, string name) =>
            Trs80Model3DebugTarget.Find(directory, [set], name) ?? Path.Join(directory, name);
    }

    /// <summary>
    ///  Gets the seconds that <see cref="Boot"/> takes to get past the BIOS's tests, to where it looks for a disk.
    /// </summary>
    internal double ReadySeconds => _machine.Ega is null ? 5 : 8;

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the BIOS sets up its vectors and the screen.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It leaves the memory test out, which takes most of a minute with 640 KB, as the BIOS does after Ctrl+Alt+Del. The BIOS keeps
    ///   the word that says so in BP, which an Enhanced Graphics Adapter's BIOS changes, so it goes there again.
    ///  </para>
    /// </remarks>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        if (seconds <= 0) { return; }
        ulong end = CycleCount + (ulong)(seconds * PcTiming.ClockHertz);
        PassMemoryTest(end);
        while (CycleCount < end) { _machine.StepCycle(); }
        while (!_machine.Processor.IsInstructionBoundary && !_machine.Processor.IsHalted) { _machine.StepCycle(); }
        Stepper.Forget();
    }

    /// <summary>
    ///  Runs the machine from power-on to where its BIOS chooses whether to test the memory, and has it leave the test
    ///  out, as <see cref="Boot"/> says.
    /// </summary>
    internal void PassMemoryTest() => PassMemoryTest(CycleCount + (ulong)(ReadySeconds * PcTiming.ClockHertz));

    private void PassMemoryTest(ulong end)
    {
        Poke(ResetFlagAddress, WarmReset & 0xFF);
        Poke(ResetFlagAddress + 1, WarmReset >> 8);
        if (Peek(MemoryTestCheck) != 0x81 || Peek(MemoryTestCheck + 1) != 0xFD) { return; }
        while (CycleCount < end)
        {
            if (IsInstructionBoundary && ProgramCounter == MemoryTestCheck)
            {
                _machine.Processor.Registers = _machine.Processor.Registers with { BP = WarmReset };
                return;
            }

            _machine.StepCycle();
        }
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (FloppyDrive drive, "insert"):
                string path = args.String("path") ?? throw new ArgumentException("path is required.");
                FloppyMedia.Insert(drive, path, FloppyFamily.Pc);
                break;
            case (FloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (FloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(
                    args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));

                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // retro/media: inserts, ejects, saves, reverts and undoes the disk in a drive, 0 for A.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        if (args.String("device") != "disk")
        {
            throw new ArgumentException(
                "device must be disk; actions include insert, eject, writeProtect, save, revert and undo.");
        }

        int number = args.Int("drive") ?? 0;
        if (number < 0 || number >= _machine.Bus.Diskettes.Slots.Count)
        {
            throw new ArgumentException($"There is no drive {number}.");
        }

        // The host keeps a changed disk for Undo only after the machine has acted.
        IDevice device = _machine.Bus.Diskettes.Slots[number];
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => DeviceAction(device, what, with));
        if (answer is null) { DeviceAction(device, action, args); }
        else if (answer.String("outcome") != "discarded") { return answer; }

        return MediaActions.WithAnswer(MediaState(), answer);
    }

    private JsonObject MediaState() => new()
    {
        ["disks"] = _machine.Bus.Diskettes.Slots.Select(drive => new JsonObject
        {
            ["drive"] = drive.Drive,
            ["path"] = drive.Media?.Label,
            ["mounted"] = drive.Disk is not null,
            ["cylinder"] = drive.Head.Track,
            ["selected"] = drive.Head.Selected
        }).ToJsonArray()
    };
}
