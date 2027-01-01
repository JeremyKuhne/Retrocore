// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
    ///  the <c>displayAdapter</c>, <c>cga</c> (the default), <c>ega</c>, <c>vga</c> or <c>mda</c>, with the CGA's
    ///  version in <c>cgaVersion</c>, <c>old</c> (the default) or <c>new</c>, the EGA's memory in
    ///  <c>egaKilobytes</c>, <c>64</c>, <c>128</c> or <c>256</c> (the default), and its <c>monitor</c>, <c>enhanced</c>
    ///  (the default), <c>color</c> or <c>monochrome</c>, and the VGA's <c>vgaMonitor</c>, <c>color</c> (the default) or
    ///  <c>monochrome</c>, the <c>floppyDrives</c>, <c>none</c> or one to four of
    ///  <c>360</c> with commas between, or <c>auto</c> (the default), two, or as many as the disks, the disks in
    ///  <c>disks</c>, for drives A to D, with <c>fastDisk</c> false to run them at their own speed, a <c>cassette</c>,
    ///  <c>.wav</c>, with <c>fastCassette</c> false to play it at its own speed, a <c>printer</c>,
    ///  what is on the <c>serialPort</c>, <c>file</c> (the default) or <c>mouse</c>, the <c>soundCard</c>, <c>none</c>
    ///  (the default) or <c>adlib</c>, the <c>midiCard</c>, <c>none</c> (the default), <c>mpu401</c> or
    ///  <c>lapci</c>, with what it plays on in <c>midiOut</c>, <c>none</c> (the default), <c>mt32</c>, <c>cm32l</c>, or
    ///  the host's MIDI device by <c>auto</c> or a part of its name, the <c>sound</c>, <c>speaker</c> (the default) or <c>off</c>, and <c>controllers</c> false to leave game
    ///  controllers out.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs are MAME's <c>ibm5150</c> set's BIOS and Cassette BASIC, which can be missing, and its <c>cga</c>
    ///   set's character generator, for an MDA too, or its <c>ega</c> or <c>ibm_vga</c> set's BIOS, in
    ///   <c>romDirectory</c>, <c>RETROCORE_IBMPC_ROMS</c> or the cache's <c>ibmpc-roms/extract</c> folder, or in the sets'
    ///   folders of it.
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
        CheckModel(args);
        string?[] disks = args.ImagePaths("disks", "PC-DOS.img");
        PcOptions options = new()
        {
            RamKilobytes = RamOf(args),
            DriveCount = DrivesOf(args.String("floppyDrives"), disks.Length),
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

        if (disks.Length > options.DriveCount)
        {
            throw new ArgumentException($"There are {disks.Length} disks for {options.DriveCount} floppy drives.");
        }

        PcMachine machine = new(Roms(args, options.Adapter), options);
        if (machine.Printer is { } printer) { LaunchPrinter.Connect(args, printer.Port); }
        PcDebugTarget target = new(machine)
        {
            FastDisk = args.Bool("fastDisk") ?? true,
            FastCassette = args.Bool("fastCassette") ?? true
        };

        for (int index = 0; index < disks.Length; index++)
        {
            if (disks[index] is { } disk)
            {
                FloppyMedia.Insert(machine.Bus.Diskettes.Slots[index], disk, FloppyFamily.Pc);
            }
        }

        if (args.String("cassette") is { } path)
        {
            (LevelTape tape, string full) = TapeMedia.LoadLevels(path);
            machine.CassetteDrive.Play(tape, full);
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
            Roms(args, PcLaunch.AdapterOf(args));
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
            throw new ArgumentException(
                $"model must be {Model5150}, {AtDebugTarget.Model} or {AtDebugTarget.CloneModel}, not {model}.");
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
                        File.ReadAllBytes(PcLaunch.Chip(directory, BoardSet, BiosName)),
                        Basic(directory),
                        adapter is PcAdapter.Ega or PcAdapter.Vga ? [] : card,
                        adapter == PcAdapter.Ega ? card : [],
                        adapter == PcAdapter.Vga ? card : []);
                },
                $"MAME's {BoardSet} and {cardSet} sets unzipped, each in its folder or both alone"),
            () => PcSdkModules.Build(args.FullPath("sdkRoms"), adapter));

        return roms;

        // The board starts without Cassette BASIC, but only with all four of its ROMs or none.
        static byte[] Basic(string directory)
        {
            string[] files = [.. s_basicNames.Select(name => PcLaunch.Chip(directory, BoardSet, name))];
            return files.Any(File.Exists) ? [.. files.SelectMany(File.ReadAllBytes)] : [];
        }
    }

    /// <summary>
    ///  Gets the seconds that <see cref="Boot"/> takes to get past the BIOS's tests, to where it looks for a disk.
    /// </summary>
    internal double ReadySeconds => _machine.Ega is not null ? 8 : _machine.Vga is not null ? 6 : 5;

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
