// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple2gs;
using Retrocore.Machines.Chips;
using Retrocore.Media;
using Retrocore.Media.Chd;
using Retrocore.Media.Floppy;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class Apple2gsDebugTarget
{
    // The launch's ROMs, whose assemblies the debugger takes when the SDK built them.
    private Apple2gsRomSet? _roms;

    // The machine's variable and its folder in the cache, as its tests use them.
    private const string RomVariable = "RETROCORE_IIGS_ROMS";
    private const string RomFolder = "apple2gs-roms/extract";

    // MAME's file of the character generator, which is the same chip in each set.
    private const string CharacterRom = "344s0047.bin";

    // The sum of the fast and slow RAM on each logic board, and Apple's largest memory expansion card.
    private const int SmallBoardKilobytes = 256;
    private const int LargeBoardKilobytes = 1152;
    private const int CardKilobytes = Apple2gsBus.MaximumExpansion / 1024;

    // The start of the clock chip's count.
    private static readonly DateTime s_clockStart = new(1904, 1, 1);

    // The longest that the reset's sequence takes, in processor clocks.
    private const int ResetClocks = 64;

    /// <summary>
    ///  Builds an Apple IIgs from a launch's arguments, and runs it until the 65C816 is at the reset's handler.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>model</c> is <c>rom01</c> (the default), <c>rom03</c> or <c>rom00</c>, which choose the logic board too.
    ///   The ROMs are the SDK's build or the dumps, as <c>roms</c> says. The dumps are MAME's <c>apple2gsr1</c>,
    ///   <c>apple2gs</c> and <c>apple2gsr0</c> sets, each chip in its set's folder or together: in <c>romDirectory</c>,
    ///   <c>RETROCORE_IIGS_ROMS</c> or the cache's <c>apple2gs-roms/extract</c> folder. <c>ramKilobytes</c> counts the
    ///   logic board's RAM and a memory expansion card's, which has 4 MB by default.
    ///  </para>
    ///  <para>
    ///   <c>disk35Images</c> and <c>disks</c> are the disks in the disk port's 3.5-inch and 5.25-inch drives, and
    ///   <c>uniDisks</c> and <c>uniDiskImages</c> its UniDisk 3.5 drives and theirs (<see cref="LaunchUniDisks"/>).
    ///   <c>diskImage</c> goes where it fits: a 5.25-inch disk or a 3.5-inch one in the first drive of its size, and
    ///   a larger ProDOS image in the Retrocore Block Controller, which it puts in slot 7. <c>diskController</c>
    ///   <c>blockController</c> puts that card in for an image of any size, or empty with none. <c>mockingboard</c>
    ///   puts a Mockingboard in slot 4, and <c>proFiles</c>, <c>superSerialCards</c>, <c>grapplerCards</c> and
    ///   <c>scsiCards</c> put ProFile cards, Super Serial Cards, Grappler+ cards and Apple II SCSI Cards in theirs.
    ///   <c>batteryRam</c> is a file that keeps the Control Panel's settings between sessions (<see cref="SaveRecordings"/>), and <c>time</c> what
    ///   the clock starts at, the host's by default.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static Apple2gsDebugTarget Launch(JsonObject args)
    {
        Apple2gsRomVersion version = Model(args.String("model"));
        int board = version == Apple2gsRomVersion.Rom03 ? LargeBoardKilobytes : SmallBoardKilobytes;
        int kilobytes = args.Int("ramKilobytes") ?? board + CardKilobytes;
        int expansion = kilobytes - board;
        if (expansion is < 0 or > CardKilobytes || expansion * 1024 % Apple2gsBus.BankSize != 0)
        {
            throw new ArgumentException(
                $"ramKilobytes is the logic board's {board} and a card's 64 KB banks, up to {board + CardKilobytes}, "
                    + $"not {kilobytes}.");
        }

        Apple2gsRomSet roms = ChooseRoms(args, version, build: () => Apple2gsRomSet.Build(version, args.FullPath("sdkRoms")));
        Apple2gsMachine machine = Machine(expansion * 1024);
        LaunchPrinter.ConnectApple(
            args,
            (long)Math.Round(Apple2gsClock.Rate.Hertz),
            "the printer port, SCC channel A",
            machine.ConnectPrinter,
            takesOthers: true);

        Apple2gsDebugTarget target = new(machine, version)
        {
            _roms = roms,
            _another = () => Machine(expansion: 0)
        };

        target.InsertLaunchDisks(args);
        if (MediaLibraries.MemoryFile(args, "batteryRam") is { } battery) { target.KeepBatteryRam(battery); }
        target.InstallLaunchCards(args);
        DateTime time = args.String("time") is { } text ? ParseTime(text) : DateTime.Now;
        MacRealTimeClock clock = machine.Bus.MegaII.Vgc.RealTimeClock;
        clock.Seconds = unchecked((uint)(long)(time - s_clockStart).TotalSeconds);
        target.SetSound(args.String("sound") ?? "speaker");
        if (args.String("screen") is { } screen) { target.Screen = screen; }
        if (args.String("hiresColors") is { } colors) { target.HiresColors = colors; }
        for (int i = 0; i < ResetClocks && !machine.Processor.IsInstructionBoundary; i++) { machine.StepCycle(); }
        target.Stepper.Forget();
        if (KoalaPad.IsLaunched(args)) { target.ConnectPad(); }
        target.StartControllers(args);
        return target;

        Apple2gsMachine Machine(int expansion) => new(version, roms.Rom, expansion, roms.Characters, roms.AdbFirmware);
    }

    /// <summary>
    ///  Says why a launch would find no ROMs for its model. Another fault, such as a chip of the wrong size, is still an
    ///  exception.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The reason, without its full stop, or null when the ROMs are there.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump cannot be read.</exception>
    internal static string? MissingRoms(JsonObject args)
    {
        try
        {
            Apple2gsRomVersion version = Model(args.String("model"));
            ChooseRoms(args, version, build: () =>
            {
                Apple2gsRomSet.RequireSources(version, args.FullPath("sdkRoms"));
                return new([], [], []);
            });

            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    // Loads the dumps that the launch's arguments, the environment or the cache name, or has the SDK build the ROMs.
    private static Apple2gsRomSet ChooseRoms(JsonObject args, Apple2gsRomVersion version, Func<Apple2gsRomSet> build)
    {
        string needed = $"MAME's {SetName(version)} set unzipped";
        return LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            directory => LaunchRoms.Load(() => LoadDumps(version, directory), needed),
            build).Roms;
    }

    private static Apple2gsRomVersion Model(string? model) => model switch
    {
        null or "rom01" => Apple2gsRomVersion.Rom01,
        "rom03" => Apple2gsRomVersion.Rom03,
        "rom00" => Apple2gsRomVersion.Rom00,
        _ => throw new ArgumentException("model must be rom01, rom03 or rom00.")
    };

    private static string SetName(Apple2gsRomVersion version) => version switch
    {
        Apple2gsRomVersion.Rom03 => "apple2gs",
        Apple2gsRomVersion.Rom01 => "apple2gsr1",
        _ => "apple2gsr0"
    };

    private static Apple2gsRomSet LoadDumps(Apple2gsRomVersion version, string directory)
    {
        const int ChipSize = 2 * Apple2gsBus.BankSize;
        string[] folders = [SetName(version)];
        byte[] rom;
        if (version == Apple2gsRomVersion.Rom03)
        {
            // The second chip's dump has its two banks the other way about: the vectors are at the end of its first half.
            byte[] low = Chip("341-0728", ChipSize);
            byte[] high = Chip("341-0748", ChipSize);
            rom = [.. low, .. high.AsSpan(Apple2gsBus.BankSize), .. high.AsSpan(0, Apple2gsBus.BankSize)];
        }
        else
        {
            rom = Chip(version == Apple2gsRomVersion.Rom01 ? "342-0077-b" : "342-0077-a", ChipSize);
        }

        byte[] firmware = version == Apple2gsRomVersion.Rom03
            ? Chip("341s0632-2.bin", 0x1000)
            : Chip("341s0345.bin", 0xC00);

        return new(rom, Chip(CharacterRom, Apple2gsVideo.CharacterRomSize), firmware);

        byte[] Chip(string name, int size)
        {
            byte[] chip = File.ReadAllBytes(
                Trs80Model3DebugTarget.Find(directory, folders, name)
                    ?? throw new FileNotFoundException($"{name} is missing.", Path.Join(directory, name)));

            return chip.Length == size
                ? chip
                : throw new InvalidDataException($"{name} is {size} bytes, not {chip.Length}.");
        }
    }

    private void InsertLaunchDisks(JsonObject args)
    {
        DiskPort port = _machine.Bus.MegaII.Disks;
        DiskPort35Drive[] drives35 = [.. port.Devices.OfType<DiskPort35Drive>()];
        DiskPort525Drive[] drives525 = [.. port.Devices.OfType<DiskPort525Drive>()];
        string?[] disks35 = Images("disk35Images", drives35.Length);
        string?[] disks525 = Images("disks", drives525.Length);
        for (int i = 0; i < disks35.Length; i++)
        {
            if (disks35[i] is { } path) { Apple2Loader.Insert(drives35[i], Path.GetFullPath(path)); }
        }

        for (int i = 0; i < disks525.Length; i++)
        {
            if (disks525[i] is { } path) { Apple2Loader.Insert(drives525[i], Path.GetFullPath(path)); }
        }

        LaunchUniDisks.Connect(port, args, DiskPort.MaximumUniDisks);
        string? image = args.FullPath("diskImage");
        if (args["diskController"] is not null)
        {
            if (args.String("diskController") != "blockController")
            {
                throw new ArgumentException("An Apple IIgs's diskController is blockController, or left out.");
            }

            RetrocoreBlockController controller = _machine.Bus.MegaII.Slots.InstallBlockController();
            if (image is not null) { Apple2Loader.Insert(controller, image); }
        }
        else if (image is not null)
        {
            InsertBootDisk(image, drives35[0], drives525[0]);
        }

        string?[] Images(string option, int most)
        {
            string?[] images = args.ImagePaths(option, "System.2mg");
            return images.Length <= most
                ? images
                : throw new ArgumentException($"{option} names at most {most} disks: the disk port has {most} drives of each size.");
        }
    }

    // Puts diskImage in the drive that takes it: the first of the disk port's of its size, or the block controller.
    private void InsertBootDisk(string path, DiskPort35Drive drive35, DiskPort525Drive drive525)
    {
        if (Is525(path))
        {
            RequireEmpty(drive525);
            Apple2Loader.Insert(drive525, path);
            return;
        }

        if (Is35(path))
        {
            RequireEmpty(drive35);
            Apple2Loader.Insert(drive35, path);
            return;
        }

        Apple2Loader.Insert(_machine.Bus.MegaII.Slots.InstallBlockController(), path);

        static void RequireEmpty(Machines.Devices.IDevice drive)
        {
            if (drive.Media is null) { return; }
            throw new ArgumentException($"{drive.Info.Name} already has a disk; diskImage goes there.");
        }
    }

    /// <summary>
    ///  Finds whether a <c>diskImage</c> is one of the disk port's drives' rather than the block controller's.
    /// </summary>
    /// <param name="path">The image.</param>
    /// <returns>Whether it is there and is a 5.25-inch disk, or a 3.5-inch one of 400 or 800 KB.</returns>
    internal static bool IsFloppy(string path) => File.Exists(path) && (Is525(path) || Is35(path));

    /// <summary>
    ///  Finds whether a <c>diskImage</c>'s name allows a hard disk, as those of formats only floppy disks have do not.
    /// </summary>
    /// <param name="path">The image, which may be gone.</param>
    /// <returns>Whether it may have been in the block controller.</returns>
    internal static bool MayBeHardDisk(string path) => Path.GetExtension(path).ToLowerInvariant() is not (".woz" or ".moof" or ".do" or ".nib")
        && !IsFlux(path);

    // A file named as one of flux. A KryoFlux track's name says that it is one, as .raw does not.
    private static bool IsFlux(string path) => Path.GetExtension(path).ToLowerInvariant() is ".a2r" or ".scp" || KryoFluxImage.IsTrack(path);

    /// <summary>
    ///  Finds whether an image is of a 5.25-inch disk.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   A sector image of one is 35 to 40 tracks of 4 KB. A WOZ is of either size, and says which. So is a flux image,
    ///   whose first tracks do.
    ///  </para>
    /// </remarks>
    /// <param name="path">The image.</param>
    /// <returns>Whether it is.</returns>
    internal static bool Is525(string path)
    {
        if (IsRecorded35(path)) { return false; }
        if (!MayBeHardDisk(path)) { return true; }
        FileInfo file = new(path);
        return file.Exists && !IsChd(path) && file.Length % 4096 == 0 && file.Length / 4096 is >= 35 and <= 40;
    }

    // A CHD's length can be a floppy's.
    private static bool IsChd(string path)
    {
        using FileStream file = File.OpenRead(path);
        Span<byte> start = stackalloc byte[8];
        return ChdImage.IsChd(start[..file.ReadAtLeast(start, start.Length, throwOnEndOfStream: false)]);
    }

    private static bool IsRecorded35(string path)
    {
        if (IsFlux(path))
        {
            try
            {
                return File.Exists(path) && AppleFlux.IsDisk35(KryoFluxImage.ReadFile(path), Path.GetExtension(path));
            }
            catch (InvalidDataException)
            {
                // The drive that it goes in says what is wrong with it.
                return false;
            }
        }

        bool isNamed = Path.GetExtension(path).ToLowerInvariant() is ".woz" or ".moof";
        if (!isNamed || !File.Exists(path)) { return false; }
        byte[] start = new byte[22];
        using FileStream file = File.OpenRead(path);
        return file.ReadAtLeast(start, start.Length, throwOnEndOfStream: false) == start.Length && RecordedDisk35.IsImage(start);
    }

    private static bool Is35(string path)
    {
        if (IsRecorded35(path)) { return true; }
        try
        {
            return !IsChd(path) && !Disk35Disk.Load(File.ReadAllBytes(path)).IsMfm;
        }
        catch (InvalidDataException)
        {
            return false;
        }
    }

    // Loads the clock chip's RAM from the launch's file when it exists, and keeps the file to save it to.
    private void KeepBatteryRam(string path)
    {
        _batteryRam = new(path);
        Span<byte> ram = _machine.Bus.MegaII.Vgc.RealTimeClock.Ram;
        if (_batteryRam.Load(ram, "battery RAM", "the clock chip's RAM")) { _batteryRam.MarkSaved(ram); }
    }

    private static DateTime ParseTime(string time) =>
        DateTime.TryParse(time, CultureInfo.InvariantCulture, DateTimeStyles.AllowWhiteSpaces, out DateTime parsed)
            ? parsed
            : throw new ArgumentException("time must be a date and time, such as 1988-09-15T09:30:00.");

    /// <summary>
    ///  Runs the machine for a while, ending at an instruction boundary.
    /// </summary>
    /// <param name="seconds">The machine time to run.</param>
    /// <param name="forProgram">
    ///  Whether a program starts next, with the registers as ProDOS 8 starts one: emulation mode, bank and direct
    ///  page 0, and an empty stack.
    /// </param>
    internal void Boot(double seconds, bool forProgram = false)
    {
        ulong end = Clock.Ticks + (ulong)(seconds * Clock.TicksPerSecond.Hertz);
        while (Clock.Ticks < end || !_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
        Stepper.Forget();
        _appleSoft.Forget();
        if (!forProgram) { return; }
        SetEmulationRegisters(_machine.Processor.Registers.ProgramCounter, stackPointer: 0x01FF);
    }

    // The registers a 6502 program starts with: emulation mode, interrupts on, and every bank and the direct page 0.
    private void SetEmulationRegisters(ushort programCounter, ushort stackPointer) => _machine.Processor.Registers = new(
        Accumulator: 0,
        X: 0,
        Y: 0,
        StackPointer: stackPointer,
        DirectPage: 0,
        DataBank: 0,
        ProgramBank: 0,
        programCounter,
        Status: 0x30,
        Emulation: true);
}
