// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Pc;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class AtDebugTarget
{
    /// <summary>
    ///  The launch's <c>model</c> that is a PC AT, of the machine <c>ibmpc</c>.
    /// </summary>
    internal const string Model = "5170";

    /// <summary>
    ///  The launch's <c>model</c> that is a clone of the PC AT, of the machine <c>ibmpc</c> too.
    /// </summary>
    internal const string CloneModel = "clone286";

    // The clock of a clone's expansion channel.
    private const int CloneChannelHertz = 8_000_000;

    // The BIOS's RESET_FLAG, what Ctrl+Alt+Del puts there.
    private const uint ResetFlagAddress = 0x472;
    private const int WarmReset = 0x1234;

    // The dumps by MAME's names, the even addresses' first: the 6 MHz AT's BIOSes, the newer one first, and the 8 MHz
    // one's.
    private static readonly AtRomPair[] s_slow =
    [
        new("ibm5170", "6480090.u27", "6480091.u47", "06/10/85", 2),
        new("ibm5170", "6181028.u27", "6181029.u47", "01/10/84", 1)
    ];

    private static readonly AtRomPair[] s_fast = [new("ibm5170a", "62x0820.u27", "62x0821.u47", "11/15/85", 3)];

    /// <summary>
    ///  Builds a PC AT from a launch's arguments: the <c>processorMegahertz</c>, <c>6</c> (the default) or <c>8</c>,
    ///  each with its own BIOS, the memory in <c>ramKilobytes</c>, <c>256</c>, <c>512</c> or <c>640</c> (the default),
    ///  and above the first megabyte in <c>extendedKilobytes</c>, <c>0</c> (the default) to <c>14848</c> in steps of
    ///  512, the <c>displayAdapter</c>, <c>cgaVersion</c>, <c>egaKilobytes</c>, <c>monitor</c>,
    ///  <c>vgaMonitor</c>, <c>printer</c>, <c>serialPort</c>, <c>soundCard</c>, <c>midiCard</c>, <c>midiOut</c>,
    ///  <c>sound</c> and <c>controllers</c> as
    ///  <see cref="PcDebugTarget.Launch"/> takes them, the <c>floppyDrives</c>, one or two of <c>1200</c> and <c>360</c> with a comma between, or
    ///  <c>auto</c> (the default), one of each, the diskettes in <c>disks</c>, the fixed disks' images in
    ///  <c>hardDisks</c>, up to two, and <c>fastDisk</c> false to run them all at their own speed. For the <c>model</c>
    ///  <c>clone286</c> it builds a clone of the AT, whose <c>processorMegahertz</c> is <c>12</c>, <c>16</c> (the default),
    ///  <c>20</c> or <c>25</c>, and whose <c>floppyDrives</c> can be <c>1440</c> and <c>720</c> too. With
    ///  Retrocore's own BIOS <c>auto</c> gives it a 1.44 MB drive for a 3½-inch diskette.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs come from the ROM library, unless <c>roms</c> is text or there is a <c>romDirectory</c>. Then they are the
    ///   BIOS of MAME's <c>ibm5170</c> set, or of its <c>ibm5170a</c> set at 8 MHz, and the display
    ///   adapter's, found as <see cref="PcDebugTarget.Launch"/> finds the PC's. Without them, or with <c>roms: sdk</c>, the
    ///   machine runs the SDK's build of the same ROMs.
    ///  </para>
    ///  <para>
    ///   A clone always runs the SDK's build. Its <c>bios</c> is <c>retrocore</c> (the default), Retrocore's own, or
    ///   <c>ibm</c>, IBM's changed to take any speed. Or it is the one in the 64 KB file <c>biosImage</c>. With
    ///   Retrocore's own, a hard disk has its image's cylinders, heads and sectors. IBM's knows no 3½-inch drives, and no
    ///   hard disks but those of its table, which another BIOS's is taken to be like.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static AtDebugTarget Launch(JsonObject args)
    {
        string?[] disks = args.ImagePaths("disks", "PC-DOS.img");
        string?[] hardDisks = args.ImagePaths("hardDisks", "Hard Disk.img");
        AtOptions options = new()
        {
            ClockHertz = MegahertzOf(args) * 1_000_000,
            ChannelClockHertz = IsClone(args) ? CloneChannelHertz : null,
            RamKilobytes = RamOf(args),
            ExtendedKilobytes = ExtendedOf(args),
            Drives = DrivesOf(args, disks),
            HasFixedDisksOfAnySize = IsClone(args) && HasOwnBios(args),
            Adapter = PcLaunch.AdapterOf(args),
            HasPrinterAdapter = PcLaunch.AdapterOf(args) != PcAdapter.Mda,
            HasGameAdapter = true,
            HasSerialAdapter = true,
            HasSerialMouse = PcLaunch.HasMouse(args),
            SoundCard = PcLaunch.SoundCardOf(args),
            HasMidiCard = PcLaunch.HasMidiCard(args),
            CgaVersion = PcLaunch.CgaVersionOf(args),
            EgaKilobytes = PcLaunch.EgaKilobytesOf(args),
            EgaMonitor = PcLaunch.MonitorOf(args),
            VgaMonitor = PcLaunch.VgaMonitorOf(args)
        };

        if (disks.Length > options.Drives.Count)
        {
            throw new ArgumentException($"There are {disks.Length} disks for {options.Drives.Count} floppy drives.");
        }

        // The ROM library's, or what the launch names the old way.
        RomSelector? selector = IsClone(args) ? null : PcRomLibrary.SelectorFor(args);
        RomSelection? board = selector is null ? null : SelectBoard(selector, args);
        RomSelection? adapter = selector is null ? null : PcRomLibrary.Select(selector, options.Adapter);
        (AtRoms roms, string bios, bool isQuick) = board is not null && adapter is not null
            ? Chosen(args, board, adapter, options.Adapter)
            : Roms(args, options.Adapter);

        AtMachine machine = new(roms, options);
        if (machine.Printer is { } printer) { LaunchPrinter.Connect(args, printer.Port); }
        AtDebugTarget target = new(machine, bios, isQuick)
        {
            _romSelector = selector,
            _boardRoms = board,
            _adapterRoms = adapter,
            FastDisk = args.Bool("fastDisk") ?? true,
        };

        for (int index = 0; index < disks.Length; index++)
        {
            if (disks[index] is { } disk)
            {
                FloppyMedia.Insert(machine.Bus.Diskettes.Slots[index], disk, FloppyFamily.Pc);
            }
        }

        IReadOnlyList<AtFixedDisk> places = machine.Bus.FixedDisks.Drives;
        if (hardDisks.Length > places.Count)
        {
            throw new ArgumentException($"The {(machine.IsClone ? "286 clone" : "PC AT")}'s adapter takes {places.Count} hard disks, not {hardDisks.Length}.");
        }

        for (int index = 0; index < hardDisks.Length; index++)
        {
            if (hardDisks[index] is { } disk) { HardDiskMedia.Insert(places[index], disk); }
        }

        target.MidiOut = PcLaunch.ConnectMidi(args, machine.Midi, machine);
        target.SetSound(args.String("sound") ?? "speaker");
        if (args.Bool("controllers") ?? true) { target.ReadControllers(); }
        return target;
    }

    /// <summary>
    ///  Gets whether a launch of the machine <c>ibmpc</c> asks for a PC AT or a clone of it.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsAskedFor(JsonObject args) => args.String("model") is Model or CloneModel;

    /// <summary>
    ///  What a launch's ROMs lack, or <see langword="null"/> when they are there.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The message, without its full stop.</returns>
    internal static string? MissingRoms(JsonObject args)
    {
        try
        {
            PcAdapter adapter = PcLaunch.AdapterOf(args);
            if (!IsClone(args) && PcRomLibrary.SelectorFor(args) is { } selector)
            {
                return SelectBoard(selector, args).Missing()?.TrimEnd('.') ?? PcRomLibrary.Select(selector, adapter).Missing()?.TrimEnd('.');
            }

            Roms(args, adapter);
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    private static bool IsClone(JsonObject args) => args.String("model") == CloneModel;

    // Whether a clone has Retrocore's own BIOS.
    private static bool HasOwnBios(JsonObject args) =>
        args.FullPath("biosImage") is null && args.String("bios") is null or "retrocore";

    private static int MegahertzOf(JsonObject args)
    {
        if (IsClone(args))
        {
            int fast = args.Int("processorMegahertz") ?? 16;
            return fast is 12 or 16 or 20 or 25
                ? fast
                : throw new ArgumentException($"A 286 clone's processorMegahertz is 12, 16, 20 or 25, not {fast}.");
        }

        int megahertz = args.Int("processorMegahertz") ?? 6;
        return megahertz is 6 or 8
            ? megahertz
            : throw new ArgumentException($"processorMegahertz is 6 or 8, not {megahertz}.");
    }

    private static int RamOf(JsonObject args)
    {
        int kilobytes = args.Int("ramKilobytes") ?? 640;
        return kilobytes is 256 or 512 or 640
            ? kilobytes
            : throw new ArgumentException($"The board's ramKilobytes is 256, 512 or 640, not {kilobytes}.");
    }

    private static int ExtendedOf(JsonObject args)
    {
        int kilobytes = args.Int("extendedKilobytes") ?? 0;
        return kilobytes is >= 0 and <= AtOptions.MostExtendedKilobytes && kilobytes % 512 == 0
            ? kilobytes
            : throw new ArgumentException(
                $"extendedKilobytes is 0 to {AtOptions.MostExtendedKilobytes} in steps of 512, not {kilobytes}.");
    }

    private static AtDriveKind[] DrivesOf(JsonObject args, string?[] disks)
    {
        string? given = args.String("floppyDrives");
        bool isClone = IsClone(args);
        if (given is null or "" or "auto")
        {
            bool knowsInch35 = isClone && HasOwnBios(args);
            return [For(0, AtDriveKind.HighCapacity), For(1, AtDriveKind.DoubleSided)];

            AtDriveKind For(int drive, AtDriveKind usual) =>
                knowsInch35 && disks.ElementAtOrDefault(drive) is { } disk && FloppyMedia.IsInch35(disk, FloppyFamily.Pc)
                    ? AtDriveKind.Inch35HighDensity
                    : usual;
        }

        string[] names = given.Split(',', StringSplitOptions.TrimEntries);
        return names.Length > 2
            ? throw new ArgumentException($"There are one or two floppy drives, not {names.Length}.")
            : [.. names.Select(name => name switch
            {
                "1200" => AtDriveKind.HighCapacity,
                "360" => AtDriveKind.DoubleSided,
                "720" or "1440" when isClone && args.String("bios") == "ibm" =>
                    throw new ArgumentException("IBM's BIOS of 1985 knows no 3.5-inch drive. Leave bios out for Retrocore's, which does."),
                "720" when isClone => AtDriveKind.Inch35,
                "1440" when isClone => AtDriveKind.Inch35HighDensity,
                _ => throw new ArgumentException(
                    isClone
                        ? $"A floppy drive is 1440, 1200, 720 or 360, not \"{name}\"."
                        : $"A floppy drive is 1200 or 360, not \"{name}\".")
            })];
    }

    private static (AtRoms Roms, string Bios, bool IsQuick) Roms(JsonObject args, PcAdapter adapter)
    {
        if (IsClone(args)) { return CloneRoms(args, adapter); }
        AtRomPair[] pairs = MegahertzOf(args) == 8 ? s_fast : s_slow;
        (string cardSet, string cardName) = PcLaunch.CardOf(adapter);
        string set = pairs[0].Set;
        ((AtRoms roms, string bios), _) = LaunchRoms.Choose(
            args,
            PcLaunch.RomVariable,
            PcLaunch.RomFolder,
            directory => LaunchRoms.Load(
                () =>
                {
                    AtRomPair pair = Array.Find(pairs, pair => File.Exists(PcLaunch.Chip(directory, set, pair.Even)))
                        ?? pairs[0];

                    byte[] card = File.ReadAllBytes(PcLaunch.Chip(directory, cardSet, cardName));
                    AtRoms dumps = new(
                        File.ReadAllBytes(PcLaunch.Chip(directory, set, pair.Even)),
                        File.ReadAllBytes(PcLaunch.Chip(directory, set, pair.Odd)),
                        adapter is PcAdapter.Ega or PcAdapter.Vga ? [] : card,
                        adapter == PcAdapter.Ega ? card : [],
                        adapter == PcAdapter.Vga ? card : []);

                    return (dumps, pair.Date);
                },
                $"MAME's {set} and {cardSet} sets unzipped, each in its folder or both alone"),
            () => (PcSdkModules.BuildAt(args.FullPath("sdkRoms"), pairs[0].Version, adapter), pairs[0].Date));

        return (roms, bios, false);
    }

    private static (AtRoms Roms, string Bios, bool IsQuick) Chosen(
        JsonObject args,
        RomSelection board,
        RomSelection adapter,
        PcAdapter kind)
    {
        // A launch that only asks is answered by the last of these.
        if (!LaunchRoms.MayMiss(args)) { LaunchRoms.Require(board); }
        LaunchRoms.Require(args, adapter);
        AtRoms roms = RomsIn(board, adapter, kind);
        return (roms, DateOf(roms), false);
    }

    private static (AtRoms Roms, string Bios, bool IsQuick) CloneRoms(JsonObject args, PcAdapter adapter)
    {
        string mode = args.String("roms") ?? "auto";
        if (mode == "dumps")
        {
            throw new ArgumentException("A 286 clone has no dumps: roms is auto or sdk, and biosImage names a BIOS of your own.");
        }

        if (mode is not ("auto" or "sdk")) { throw new ArgumentException("roms must be auto, sdk or dumps."); }

        string? path = args.FullPath("biosImage");
        string? sdkRoms = args.FullPath("sdkRoms");
        string? bios = args.String("bios");
        if (bios is not (null or "retrocore" or "ibm"))
        {
            throw new ArgumentException($"A 286 clone's bios is retrocore or ibm, not \"{bios}\".");
        }

        if (path is not null)
        {
            return bios is null
                ? (PcSdkModules.BuildAtClone(sdkRoms, adapter, ReadBios(path)), Path.GetFileName(path), false)
                : throw new ArgumentException("bios and biosImage both name the BIOS. Leave one out.");
        }

        return bios == "ibm"
            ? (PcSdkModules.BuildAtClone(sdkRoms, adapter), "11/15/85, for any speed", false)
            : (PcSdkModules.BuildRetroClone(sdkRoms, adapter), "Retrocore's own", true);
    }

    private static byte[] ReadBios(string path)
    {
        byte[] bios;
        try
        {
            bios = File.ReadAllBytes(path);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            throw new ArgumentException($"biosImage cannot be read: {exception.Message}", exception);
        }

        return bios.Length == AtRoms.HalfSize * 2
            ? bios
            : throw new ArgumentException($"biosImage is a BIOS of {AtRoms.HalfSize * 2} bytes, not {bios.Length}.");
    }

    /// <summary>
    ///  Gets the seconds that <see cref="Boot"/> takes to get past the BIOS's tests, to where it looks for a disk.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The BIOS clears and counts the memory above the first megabyte then too, about three quarters of a second a
    ///   megabyte at 6 MHz. Retrocore's own tests nothing, and most of its time is the display adapter's BIOS's. The
    ///   times here have some to spare.
    ///  </para>
    /// </remarks>
    internal double ReadySeconds => _isQuick
        ? (_machine.Ega is not null ? 2 : _machine.Vga is not null ? 2.25 : 1)
        : (_machine.Ega is not null ? 15 : _machine.Vga is not null ? 14 : 13) + (0.8 * _machine.Bus.ExtendedRam.Length / 0x10_0000);

    /// <summary>
    ///  Has the BIOS leave its memory test out when it starts, as after Ctrl+Alt+Del.
    /// </summary>
    internal void PassMemoryTest()
    {
        Poke(ResetFlagAddress, WarmReset & 0xFF);
        Poke(ResetFlagAddress + 1, WarmReset >> 8);
        _machine.Bus.Keyboard.Keyboard.EndPowerOn();
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the BIOS sets up its vectors and the screen. It
    ///  leaves the memory test out, as after Ctrl+Alt+Del.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    /// <exception cref="ArgumentException">The processor has halted, and nothing ends its wait.</exception>
    internal void Boot(double seconds)
    {
        if (seconds <= 0) { return; }
        PassMemoryTest();
        RunCycles((int)(seconds * _machine.ClockHertz));

        // The program counter can't be set in an instruction or in a HLT, whose end the timer's interrupt brings.
        int most = _machine.ClockHertz;
        while (!(IsInstructionBoundary && _machine.Processor.IsInstructionBoundary) && most-- > 0)
        {
            _machine.StepCycle();
        }

        Stepper.Forget();
        if (!_machine.Processor.IsInstructionBoundary)
        {
            throw new ArgumentException("The BIOS halted the 80286 before the program was loaded.");
        }
    }
}
