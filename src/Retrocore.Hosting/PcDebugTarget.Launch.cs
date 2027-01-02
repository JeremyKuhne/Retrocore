// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Pc;
using Retrocore.Media;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class PcDebugTarget
{
    // The dumps by MAME's names: the BIOS of October 27, 1982, the first that starts adapters with BIOSes of their own,
    // and Cassette BASIC C1.10.
    private const string BoardSet = "ibm5150";
    private const string BiosName = "1501476.u33";
    private const string Model5150 = "5150";

    // The PC XT's two ROMs, the BIOS of November 8, 1982 at the end of the second, and its fixed disk adapter's, which MAME
    // doesn't have.
    private const string XtBoardSet = "ibm5160";
    private const string XtLowName = "5000027.u19";
    private const string XtHighName = "1501512.u18";
    private const string FixedDiskSet = "ibm_xebec";
    private const string FixedDiskName = "IBM_XEBEC_5000059_1982.BIN";

    // Those of a PC XT of 1986: the BIOS of May 9, and the adapter's for its 20 MB drive, which is there twice in its ROM.
    private const string Xt1986LowName = "68x4370.u19";
    private const string Xt1986HighName = "62x0890.u18";
    private const string FixedDisk1985Name = "IBM_XEBEC_62X0822_1985.BIN";

    /// <summary>
    ///  The PC XT, for the launch's <c>model</c>.
    /// </summary>
    internal const string ModelXt = "5160";

    private const int MaximumDrives = 4;

    // The fewest cylinders that a 40-track drive, which reaches cylinder 41, can't read.
    private const int PastFortyTracks = 43;

    // The BIOS's RESET_FLAG, what Ctrl+Alt+Del puts there, and where the BIOS looks for that in BP, CMP BP,1234h, before it
    // tests the rest of the memory.
    private const uint ResetFlagAddress = 0x472;
    private const int WarmReset = 0x1234;
    private const uint MemoryTestCheck = 0xF_E3E5;

    private static readonly string[] s_basicNames = ["5000019.u29", "5000021.u30", "5000022.u31", "5000023.u32"];

    /// <summary>
    ///  Builds an IBM PC from a launch's arguments: the <c>model</c>, <c>5150</c> or <c>5160</c>, the PC XT, its ROMs, the memory in
    ///  <c>ramKilobytes</c>, <c>16</c>, <c>32</c>, <c>48</c>, or <c>64</c> to <c>640</c> (the default) in steps of 32, or
    ///  for a PC XT <c>128</c>, <c>192</c>, or <c>256</c> to <c>640</c>, a PC XT's <c>biosYear</c>, <c>1982</c> (the
    ///  default) or <c>1986</c>, which has the keyboard of 101 keys,
    ///  the <c>displayAdapter</c>, <c>cga</c> (the default), <c>ega</c>, <c>vga</c> or <c>mda</c>, with the CGA's
    ///  version in <c>cgaVersion</c>, <c>old</c> (the default) or <c>new</c>, the EGA's memory in
    ///  <c>egaKilobytes</c>, <c>64</c>, <c>128</c> or <c>256</c> (the default), and its <c>monitor</c>, <c>enhanced</c>
    ///  (the default), <c>color</c> or <c>monochrome</c>, and the VGA's <c>vgaMonitor</c>, <c>color</c> (the default) or
    ///  <c>monochrome</c>, the <c>floppyDrives</c>, <c>none</c> or one to four of
    ///  <c>360</c> and <c>720</c>, a 3½-inch one, with commas between, or <c>auto</c> (the default), two, or as many as the
    ///  disks, of 360K, or with the BIOS of 1986 of 720K for a disk of 80 tracks, the disks in
    ///  <c>disks</c>, for drives A to D, with <c>fastDisk</c> false to run them at their own speed, a <c>cassette</c>,
    ///  <c>.wav</c>, with <c>fastCassette</c> false to play it at its own speed, for a 5150, or for a PC XT the
    ///  <c>hardDiskCard</c>, false unless said or <c>hardDisks</c> has images for its two drives, a <c>printer</c>,
    ///  what is on the <c>serialPort</c>, <c>file</c> (the default) or <c>mouse</c>, the <c>soundCard</c>, <c>none</c>
    ///  (the default) or <c>adlib</c>, the <c>midiCard</c>, <c>none</c> (the default), <c>mpu401</c> or
    ///  <c>lapci</c>, with what it plays on in <c>midiOut</c>, <c>none</c> (the default), <c>mt32</c>, <c>cm32l</c>, or
    ///  the host's MIDI device by <c>auto</c> or a part of its name, the <c>sound</c>, <c>speaker</c> (the default) or <c>off</c>, and <c>controllers</c> false to leave game
    ///  controllers out.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs come from the ROM library, unless <c>roms</c> is text or there is a <c>romDirectory</c>. Then they are
    ///   MAME's <c>ibm5150</c> set's BIOS and Cassette BASIC, which can be missing, and its <c>cga</c>
    ///   set's character generator, for an MDA too, or its <c>ega</c> or <c>ibm_vga</c> set's BIOS, in
    ///   <c>romDirectory</c>, <c>RETROCORE_IBMPC_ROMS</c> or the cache's <c>ibmpc-roms/extract</c> folder, or in the sets'
    ///   folders of it.
    ///   A PC XT's are the <c>ibm5160</c> set's, and its fixed disk adapter's is in an <c>ibm_xebec</c> folder.
    ///   Without them, or with <c>roms: sdk</c>, the machine runs the SDK's build of the same ROMs, from <c>sdkRoms</c>,
    ///   else beside the host.
    ///  </para>
    ///  <para>
    ///   The printer is on the monochrome adapter's port, or on a Printer Adapter in a machine with another display
    ///   adapter. A Game Control Adapter has the joysticks, and an Asynchronous Communications Adapter
    ///   the serial port.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, at power-on and not yet run.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static PcDebugTarget Launch(JsonObject args)
    {
        PcModel model = ModelOf(args);
        bool is1986 = Is1986(args, model);
        string?[] disks = args.ImagePaths("disks", "PC-DOS.img");
        string?[] hardDisks = args.ImagePaths("hardDisks", "Hard Disk.img");
        PcOptions options = new()
        {
            Model = model,
            RamKilobytes = RamOf(args, model),
            Drives = DrivesOf(args.String("floppyDrives"), disks, model, is1986),
            Keyboard = is1986 ? PcKeyboardModel.Keys101 : PcKeyboardModel.Keys83,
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
        RomSelector? selector = PcRomLibrary.SelectorFor(args);
        IReadOnlyList<RomSelection> chosen = selector is null ? [] : Select(selector, args, model, is1986, options.Adapter);
        LaunchRoms.RequireAll(args, chosen);
        PcMachine machine = new(selector is null ? Roms(args, model, options.Adapter) : RomsIn(chosen, model, options.Adapter), options);
        if (machine.Printer is { } printer) { LaunchPrinter.Connect(args, printer.Port); }
        PcDebugTarget target = new(machine)
        {
            _romSelector = selector,
            RomSelections = chosen,
            FastDisk = args.Bool("fastDisk") ?? true,
            FastCassette = args.Bool("fastCassette") ?? true
        };

        IReadOnlyList<XtFixedDisk> places = machine.Bus.FixedDisks?.Drives ?? [];
        if (hardDisks.Length > places.Count)
        {
            throw new ArgumentException(
                $"The PC XT's fixed disk adapter takes {places.Count} hard disks, not {hardDisks.Length}.");
        }

        for (int index = 0; index < hardDisks.Length; index++)
        {
            if (hardDisks[index] is { } disk) { HardDiskMedia.Insert(places[index], disk); }
        }

        for (int index = 0; index < disks.Length; index++)
        {
            if (disks[index] is { } disk)
            {
                FloppyMedia.Insert(machine.Bus.Diskettes.Slots[index], disk, FloppyFamily.Pc);
            }
        }

        if (args.String("cassette") is { } path)
        {
            PcCassetteDrive deck = machine.CassetteDrive
                ?? throw new ArgumentException("A PC XT has no cassette port, which cassette needs.");

            (LevelTape tape, string full) = TapeMedia.LoadLevels(path);
            deck.Play(tape, full);
        }

        target.MidiOut = PcLaunch.ConnectMidi(args, machine.Midi, machine);
        target.SetSound(args.String("sound") ?? "speaker");
        if (args.Bool("controllers") ?? true) { target.ReadControllers(); }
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
            PcModel model = ModelOf(args);
            PcAdapter adapter = PcLaunch.AdapterOf(args);
            if (PcRomLibrary.SelectorFor(args) is { } selector)
            {
                return Select(selector, args, model, Is1986(args, model), adapter)
                    .Select(static roms => roms.Missing())
                    .FirstOrDefault(static missing => missing is not null)
                    ?.TrimEnd('.');
            }

            Roms(args, model, adapter);
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    private static PcModel ModelOf(JsonObject args) => args.String("model") switch
    {
        null or "" or Model5150 => PcModel.Ibm5150,
        ModelXt => PcModel.Ibm5160,
        string other => throw new ArgumentException(
            $"model must be {Model5150}, {ModelXt}, {AtDebugTarget.Model} or {AtDebugTarget.CloneModel}, not {other}.")
    };

    private static bool Is1986(JsonObject args, PcModel model) => args.Int("biosYear") switch
    {
        null or 1982 => false,
        1986 when model == PcModel.Ibm5160 => true,
        1986 => throw new ArgumentException($"biosYear 1986 needs model {ModelXt}, the PC XT."),
        int other => throw new ArgumentException($"biosYear is 1982 or 1986, not {other}.")
    };

    // Images for the adapter's drives bring it, unless the launch says that it isn't there.
    private static bool HasFixedDisks(JsonObject args, PcModel model)
    {
        bool hasDisks = args.Array("hardDisks") is { Count: > 0 };
        bool hasCard = args.Bool("hardDiskCard") ?? hasDisks;
        if (model != PcModel.Ibm5160 && (hasCard || hasDisks))
        {
            throw new ArgumentException($"An IBM PC takes no hard disks here: hardDisks and hardDiskCard need model {ModelXt}.");
        }

        return hasCard || !hasDisks
            ? hasCard
            : throw new ArgumentException("hardDisks needs the fixed disk adapter, which hardDiskCard false leaves out.");
    }

    private static int RamOf(JsonObject args, PcModel model)
    {
        int kilobytes = args.Int("ramKilobytes") ?? 640;
        if (model == PcModel.Ibm5160)
        {
            return kilobytes is 128 or 192 || (kilobytes is >= 256 and <= 640 && kilobytes % 32 == 0)
                ? kilobytes
                : throw new ArgumentException(
                    $"A PC XT's ramKilobytes is 128, 192, or 256 to 640 in steps of 32, not {kilobytes}.");
        }

        return kilobytes is 16 or 32 or 48 || (kilobytes is >= 64 and <= 640 && kilobytes % 32 == 0)
            ? kilobytes
            : throw new ArgumentException(
                $"ramKilobytes is 16, 32, 48, or 64 to 640 in steps of 32, not {kilobytes}.");
    }

    private static PcDriveKind[] DrivesOf(string? given, string?[] disks, PcModel model, bool is1986)
    {
        if (given is null or "" or "auto")
        {
            return [.. Enumerable.Range(0, Math.Clamp(disks.Length, 2, MaximumDrives)).Select(drive => For(disks.ElementAtOrDefault(drive)))];
        }

        if (given == "none")
        {
            return model == PcModel.Ibm5150
                ? []
                : throw new ArgumentException("A PC XT has 1 to 4 floppy drives: its switches have no place for none.");
        }

        string[] names = given.Split(',', StringSplitOptions.TrimEntries);
        return names.Length <= MaximumDrives
            ? [.. names.Select(static name => name switch
            {
                "360" => PcDriveKind.Inch525,
                "720" => PcDriveKind.Inch35,
                _ => throw new ArgumentException($"A floppy drive is 360 or 720, not \"{name}\".")
            })]
            : throw new ArgumentException($"floppyDrives is up to four drives, not {names.Length}.");

        // The BIOS of 1986 knows a 3½-inch drive, so a disk of 80 tracks gets one. The others need a driver for it.
        PcDriveKind For(string? disk) =>
            is1986 && disk is not null && FloppyMedia.Cylinders(disk, FloppyFamily.Pc) >= PastFortyTracks
                ? PcDriveKind.Inch35
                : PcDriveKind.Inch525;
    }

    private static PcRoms Roms(JsonObject args, PcModel model, PcAdapter adapter)
    {
        bool isXt = model == PcModel.Ibm5160;
        string boardSet = isXt ? XtBoardSet : BoardSet;
        bool is1986 = Is1986(args, model);
        bool hasFixedDisks = HasFixedDisks(args, model);
        string diskName = is1986 ? FixedDisk1985Name : FixedDiskName;
        string diskNeeds = hasFixedDisks
            ? $", and {diskName}, the fixed disk adapter's BIOS, in an {FixedDiskSet} folder"
            : "";

        (string cardSet, string cardName) = PcLaunch.CardOf(adapter);
        (PcRoms roms, _) = LaunchRoms.Choose(
            args,
            PcLaunch.RomVariable,
            PcLaunch.RomFolder,
            directory => LaunchRoms.Load(
                () =>
                {
                    byte[] card = File.ReadAllBytes(PcLaunch.Chip(directory, cardSet, cardName));
                    return new PcRoms(
                        isXt
                            ? [
                                .. Chip(directory, boardSet, is1986 ? Xt1986LowName : XtLowName),
                                .. Chip(directory, boardSet, is1986 ? Xt1986HighName : XtHighName)
                            ]
                            : Chip(directory, boardSet, BiosName),
                        isXt ? [] : Basic(directory),
                        adapter is PcAdapter.Ega or PcAdapter.Vga ? [] : card,
                        adapter == PcAdapter.Ega ? card : [],
                        adapter == PcAdapter.Vga ? card : [],
                        hasFixedDisks ? Chip(directory, FixedDiskSet, diskName)[..XtFixedDiskAdapter.RomSize] : []);
                },
                $"MAME's {boardSet} and {cardSet} sets unzipped, each in its folder or both alone{diskNeeds}"),
            () => isXt
                ? PcSdkModules.BuildXt(args.FullPath("sdkRoms"), adapter, hasFixedDisks, is1986)
                : PcSdkModules.Build(args.FullPath("sdkRoms"), adapter));

        return roms;

        static byte[] Chip(string directory, string set, string name) =>
            File.ReadAllBytes(PcLaunch.Chip(directory, set, name));

        // The board starts without Cassette BASIC, but only with all four of its ROMs or none.
        static byte[] Basic(string directory)
        {
            string[] files = [.. s_basicNames.Select(name => PcLaunch.Chip(directory, BoardSet, name))];
            return files.Any(File.Exists) ? [.. files.SelectMany(File.ReadAllBytes)] : [];
        }
    }

    /// <summary>
    ///  Gets the seconds that <see cref="Boot"/> takes to get past the BIOS's tests, to where it looks for a disk. A PC XT's
    ///  takes 7 with an EGA, 6.5 with a VGA, and 2 more with the fixed disk adapter, whose BIOS tries its drive. The BIOS of
    ///  1986 takes longer, as it also waits for the test of its keyboard and of the drives.
    /// </summary>
    internal double ReadySeconds
    {
        get
        {
            bool hasFixedDisks = _machine.Bus.FixedDisks is not null;
            (double other, double ega, double vga, double fixedDisks) = (Is1986Bios, IsXt) switch
            {
                (true, _) => (10.5, 12.5, 12, 3.5),
                (_, true) => (5, 7, 6.5, 2),
                _ => (5.0, 8.0, 6.0, 0.0)
            };

            return (_machine.Ega is not null ? ega : _machine.Vga is not null ? vga : other) + (hasFixedDisks ? fixedDisks : 0);
        }
    }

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
    /// <exception cref="ArgumentException">A card holds the processor's bus cycle for good.</exception>
    internal void Boot(double seconds)
    {
        if (seconds <= 0) { return; }
        ulong end = CycleCount + (ulong)(seconds * PcTiming.ClockHertz);
        PassMemoryTest(end);
        while (CycleCount < end) { _machine.StepCycle(); }
        int most = PcTiming.ClockHertz;
        while (!_machine.Processor.IsInstructionBoundary && !_machine.Processor.IsHalted && most-- > 0)
        {
            _machine.StepCycle();
        }

        Stepper.Forget();
        if (!_machine.Processor.IsInstructionBoundary && !_machine.Processor.IsHalted)
        {
            throw new ArgumentException("The BIOS stopped the 8088 before the program was loaded.");
        }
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

        // A PC XT's BIOS of 1986 reads the word in memory, which needs no more than that.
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
}
