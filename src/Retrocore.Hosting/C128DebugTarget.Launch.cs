// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class C128DebugTarget
{
    // Many times what the Z80's BIOS takes before it hands the 8502 the bus.
    private const int StartCycles = 50_000;

    /// <summary>
    ///  Launches a 128 from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>video</c> is <c>ntsc</c> (the VIC-IIe 8564, the default) or <c>pal</c> (the 8566), whose lines and clock the
    ///   ROMs measure and set themselves for, so both run the same chips. The ROMs come from the
    ///   ROM library, which <c>roms</c> chooses from; <c>romYear</c> is their year when it chooses no set: <c>1986</c>
    ///   (BASIC 318018-04 and 318019-04, the kernal 318020-05) or <c>1985</c> (-02, -02 and -03). With <c>roms</c> as
    ///   text or a <c>romDirectory</c> they are MAME's dumps or the SDK's build of the same chips
    ///   (from the sources in <c>Commodore/C128</c> and <c>Commodore/C64</c>, beside the host or in <c>sdkRoms</c>), by
    ///   <see cref="LaunchRoms"/>' rule: <c>roms</c>, then <c>romDirectory</c>, <c>RETROCORE_C128_ROMS</c> or the
    ///   cache's <c>c128-roms/extract</c>, each holding MAME's <c>c128</c> set in the folder or its <c>c128</c>
    ///   folder. <c>display</c> is <c>40</c> (the default) or <c>80</c>, which starts with the 40/80 DISPLAY key down,
    ///   so the screen editor starts on the VDC. <c>sound</c> is <c>speaker</c> (the default), which plays the SID, or
    ///   <c>off</c>. <c>printer</c> connects a printer to the serial bus; see <see cref="LaunchPrinter"/>.
    ///   <c>userPort</c> <c>rs232</c> connects an RS-232 interface to the user port; see <see cref="UserPortInterface"/>.
    ///   <c>ramExpansion</c> puts a RAM expansion unit in the expansion port: <c>1700</c>, <c>1764</c> or <c>1750</c>, or
    ///   <c>none</c> (the default). <c>cartridge</c> puts a cartridge there instead: a VICE <c>.crt</c>, whose signature
    ///   says whether it is the 128's or a 64's, or a raw ROM, which is the 128's when it is 32K or has the 128's header
    ///   (<see cref="C128Cartridge.IsCartridge"/>) and otherwise a 64's, with <c>cartridgeUltimax</c> as on the 64. A
    ///   64's starts C64 mode. <c>functionRom</c> is the 32K ROM of the internal function ROM socket.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>
    ///  The target, at the 8502's first instruction: the Z80 has run the BIOS's start-up and handed it the bus.
    /// </returns>
    /// <exception cref="ArgumentException">An argument is missing or invalid.</exception>
    internal static C128DebugTarget Launch(JsonObject args)
    {
        VicIIModel model = (args.String("video") ?? "ntsc") switch
        {
            "ntsc" => VicIIModel.Mos6567R8,
            "pal" => VicIIModel.Mos6569,
            _ => throw new ArgumentException("video must be ntsc or pal.")
        };

        int year = args.Int("romYear") ?? 1986;
        if (year is not (1985 or 1986)) { throw new ArgumentException("romYear must be 1985 or 1986."); }

        bool eighty = (args.String("display") ?? "40") switch
        {
            "40" => false,
            "80" => true,
            _ => throw new ArgumentException("display must be 40 or 80.")
        };

        // The ROM library's, or what the launch names the old way: MAME's dumps, or the SDK's build of the same chips.
        (string sdk, string sixtyFour) = SdkDirectories(args.FullPath("sdkRoms"));
        CommodoreRomLibrary? library = CommodoreRomLibrary.For(args, SourcesBeside(sdk, sixtyFour));
        RomSelection? board = library?.Choose(args, BoardRoms, args.Int("romYear") is { } asked ? $"{BoardRoms}-{asked}" : null);
        (C128Roms roms, string? directory) = board is not null
            ? (RomsIn(board), null)
            : LaunchRoms.Choose(
                args,
                "RETROCORE_C128_ROMS",
                "c128-roms/extract",
                dumps => LoadRoms(DumpFolder(dumps), year),
                () => BuildRoms(sdk, sixtyFour, year));

        (int basicLow, int basic, int kernal) = board is not null && library is not null
            ? (RevisionIn("basic-low", 2, 4), RevisionIn("basic-high", 2, 4), RevisionIn("kernal", 3, 5))
            : year == 1985 ? (2, 2, 3) : (4, 4, 5);

        C128Machine machine = new(roms, model);
        machine.Mmu.Key4080Down = eighty;
        string? cartridgeName = InsertCartridge(machine.Bus, args);
        if (RamExpansionUnit.Launched(args) is { } expansion)
        {
            if (cartridgeName is not null)
            {
                throw new ArgumentException("The expansion port takes a cartridge or a ramExpansion, not both.");
            }

            machine.Bus.InsertRamExpansion(expansion);
        }

        string? functionRomName = InsertFunctionRom(machine.Bus, args);
        C128DebugTarget target = new(machine)
        {
            CartridgeName = cartridgeName,
            FunctionRomName = functionRomName,
            _library = library,
            BasicRevision = basic,
            BasicLowRevision = basicLow,
            KernalRevision = kernal,
            SdkRoms = directory is null,
            StartDisplayId = eighty ? "vdc" : "main"
        };

        if (args.String("screen") is { } screen) { target.ShowOn(screen); }
        target.SetSound(args.String("sound") ?? "speaker");
        CommodoreController controller = Mouse1351.Launched(args);
        if (controller == CommodoreController.KoalaPad) { target.ConnectPad(); }
        else if (controller != CommodoreController.Joystick) { target.ConnectMouse(controller); }
        target.SetBasicSymbols(sdk);
        target.SetBasic64Symbols(sixtyFour);

        // The drives' DOS sources beside the 128's, as the SDK and the repository lay them out, and MAME's drive sets
        // in the folders the 128's dumps are looked for in.
        string dos = Path.GetFullPath(Path.Join(sdk, "..", "Serial"));
        target.SdkDosDirectory = SdkFiles.Exists(Path.Join(dos, "Dos1571.asm")) ? dos : null;
        List<string> folders = LaunchRoms.Folders(args, "RETROCORE_C128_ROMS", "c128-roms/extract", directory);
        target.DriveRomDirectories =
        [
            .. args.String("driveRomDirectory") is { } drives && !string.IsNullOrWhiteSpace(drives)
                ? new[] { (drives, true) }
                : [],
            .. folders.Select(folder => (folder, LaunchRoms.IsNamed(args, "RETROCORE_C128_ROMS", folder))),
        ];

        try
        {
            target.LaunchDisks(args);
            LaunchPrinter.ConnectSerialBus(args, machine.AddPrinter);
            UserPortInterface.Connect(args, machine.AddRs232);
        }
        catch
        {
            target.Dispose();
            throw;
        }

        // The Z80's start-up, about a thousand cycles, to the 8502's reset entry, so a session starts where a 128
        // program runs: on the 8502, which the BIOS has handed the bus. A BIOS that never does, as in an empty socket, leaves
        // the Z80 with it.
        for (int cycle = 0; cycle < StartCycles && !HasStarted(); cycle++) { machine.StepCycle(); }
        return target;

        int RevisionIn(string socket, int first, int last) => RevisionOf(board, library.Catalog, socket, first, last);

        bool HasStarted() => machine.ProcessorStarted && machine.Processor.IsInstructionBoundary;
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the kernal and BASIC set up their RAM, and on to
    ///  an instruction boundary of the processor that then has the bus.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        ulong end = _machine.Cycles + (ulong)(seconds * _machine.CpuHertz);
        while (_machine.Cycles < end) { _machine.StepCycle(); }
        for (int step = 0; step < 64 && !AtBoundary(); step++) { _machine.StepCycle(); }

        bool AtBoundary() => _machine.Mmu.Z80Enabled
            ? _machine.Z80.IsInstructionBoundary
            : _machine.Processor.IsInstructionBoundary;
    }

    /// <summary>
    ///  Loads a <c>.prg</c> file into RAM bank 0, as BASIC's LOAD does with the kernal's: a BASIC program, one saved
    ///  from either of BASIC's starts (<c>$1C01</c>, or <c>$4001</c> with a graphics screen), goes where BASIC's program
    ///  starts now (TXTTAB), its lines linked again there and TEXT_TOP set after it, and <c>RUN</c> is typed unless told
    ///  not to; anything else goes at its own address and starts there, or at the entry given.
    /// </summary>
    /// <param name="prg">The file: its load address, low byte first, then its bytes.</param>
    /// <param name="run">Whether to type <c>RUN</c> after a BASIC program.</param>
    /// <param name="entry">Where machine code starts, rather than its load address.</param>
    /// <exception cref="ArgumentException">The file is too short, or does not fit in RAM.</exception>
    internal void LoadPrg(ReadOnlySpan<byte> prg, bool run, int? entry)
    {
        if (prg.Length < 3) { throw new ArgumentException("A .prg file is its load address and at least a byte."); }
        int address = prg[0] | (prg[1] << 8);
        Span<byte> ram = _machine.Bus.Ram;
        bool basic = address is BasicStart or GraphicsBasicStart;
        int start = basic ? ram[ProgramStart] | (ram[ProgramStart + 1] << 8) : address;
        if (basic && start < BasicStart)
        {
            throw new ArgumentException(
                "A BASIC .prg loads where BASIC's program starts, which BASIC has not set yet; give bootSeconds time "
                    + "to start.");
        }

        int end = start + prg.Length - 2;
        if (start < 2 || end > 0x10000)
        {
            throw new ArgumentException("The program must fit in RAM from $0002 to $FFFF.");
        }

        prg[2..].CopyTo(ram[start..]);
        if (!basic)
        {
            ProgramCounter = checked((ushort)(entry ?? start));
            return;
        }

        // Each line is its link, its number, its text and a zero; a zero link ends the program.
        int line = start;
        while (line + 4 < end && (ram[line] | ram[line + 1]) != 0)
        {
            int next = line + 4;
            while (next < end && ram[next] != 0) { next++; }
            next++;
            ram[line] = (byte)next;
            ram[line + 1] = (byte)(next >> 8);
            line = next;
        }

        ram[ProgramEnd] = (byte)end;
        ram[ProgramEnd + 1] = (byte)(end >> 8);
        if (run)
        {
            foreach (char key in "RUN\r") { Key(key); }
        }
    }

    /// <summary>
    ///  Gets the directories of the 128's and the 64's ROM sources: a directory that holds them as <c>C128</c> and
    ///  <c>C64</c> or as <c>Commodore/C128</c> and <c>Commodore/C64</c>, the 128's own with the 64's beside it, or the
    ///  copies beside the host.
    /// </summary>
    /// <param name="directory">The SDK ROM directory, or null for the copies beside the host.</param>
    /// <returns>The two directories.</returns>
    internal static (string C128, string C64) SdkDirectories(string? directory)
    {
        if (directory is null) { return (C128SdkModules.RomDirectory, C64SdkModules.RomDirectory); }
        if (SdkFiles.Exists(Path.Join(directory, "Basic7.asm"))
            || SdkFiles.Exists(Path.Join(directory, "Symbols", "Basic7.C128Year1986.asm")))
        {
            return (directory, Path.GetFullPath(Path.Join(directory, "..", "C64")));
        }

        string commodore = Path.Join(directory, "Commodore");
        string root = SdkFiles.DirectoryExists(Path.Join(directory, "C128")) || !SdkFiles.DirectoryExists(commodore) ? directory : commodore;
        return (Path.Join(root, "C128"), Path.Join(root, "C64"));
    }

    // Puts the launch's cartridge, the 128's or a 64's by its file, in the expansion port, and gives its file name.
    private static string? InsertCartridge(C128Bus bus, JsonObject args)
    {
        (Action? insert, string? name) = CommodoreCartridge.Launched<Action>(args, "128", Load);
        insert?.Invoke();
        return name;

        Action Load(byte[] data, string name, bool ultimax)
        {
            // cartridgeUltimax is for a 64's raw ROM, so it says nothing of a .crt.
            if (C128Cartridge.IsCrt(data) || (!ultimax && C128Cartridge.IsCartridge(data)))
            {
                C128Cartridge cartridge = C128Cartridge.Load(data, name);
                return () => bus.InsertFunctionCartridge(cartridge);
            }

            C64Cartridge sixtyFour = C64Cartridge.Load(data, name, ultimax);
            return () => bus.InsertCartridge(sixtyFour);
        }
    }

    // Puts the launch's ROM in the internal function ROM socket, and gives its file name.
    private static string? InsertFunctionRom(C128Bus bus, JsonObject args)
    {
        if (args.FullPath("functionRom") is not { } path) { return null; }
        try
        {
            bus.InsertFunctionRom(File.ReadAllBytes(path));
            if (!bus.HasFunctionRom) { throw new InvalidDataException("The file is empty."); }
        }
        catch (Exception exception) when (exception is IOException
            or UnauthorizedAccessException
            or InvalidDataException)
        {
            throw new ArgumentException($"functionRom cannot be loaded: {exception.Message}");
        }

        return Path.GetFileName(path);
    }

    // MAME's dumps, in a folder of the set.
    private static C128Roms LoadRoms(string folder, int year) => LaunchRoms.Load(
        () => C128Roms.LoadFromDirectory(folder, year),
        "MAME's c128 ROM set");

    // The SDK's build of the chips for a year, from the sources in two directories.
    private static C128Roms BuildRoms(string sdk, string sixtyFour, int year)
    {
        try
        {
            return C128SdkModules.BuildRoms(year, sdk, sixtyFour);
        }
        catch (Exception exception)
            when (exception is (IOException or UnauthorizedAccessException or InvalidDataException) and not MissingSourceException)
        {
            throw new ArgumentException(
                $"The SDK's sources in {sdk} and {sixtyFour} cannot build the 128's ROMs: {exception.Message}");
        }
    }

    // The folder of the chips: the directory, or its MAME set's folder.
    private static string DumpFolder(string directory)
    {
        string set = Path.Join(directory, "c128");
        return Directory.Exists(set) ? set : directory;
    }
}
