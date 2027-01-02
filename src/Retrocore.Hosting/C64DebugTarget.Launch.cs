// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class C64DebugTarget
{
    /// <summary>
    ///  Launches a 64 from a launch request's arguments.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>video</c> is <c>ntsc</c> (the 6567R8, the default) or <c>pal</c> (the 6569); <c>vicModel</c>
    ///   <c>6567r56a</c> is the first NTSC VIC-II, with 64 cycles a line. The ROMs come from the ROM library, unless
    ///   <c>roms</c> is text or there is a <c>romDirectory</c>. Then they are MAME's dumps or the SDK's build
    ///   of the same chips (from <c>C64/Basic.asm</c>, <c>C64/Kernal.asm</c> and <c>C64/CharacterGenerator.asm</c>,
    ///   beside the host or in <c>sdkRoms</c>), by <see cref="LaunchRoms"/>' rule: <c>roms</c>, then
    ///   <c>romDirectory</c>, <c>RETROCORE_C64_ROMS</c> or the cache's <c>c64-roms/extract</c>, each holding the dumps
    ///   under MAME's names in the folder or its <c>c64</c> folder. <c>kernal</c> is the kernal's revision, 1, 2 or 3
    ///   (the default). <c>sid</c> is <c>6581</c> (the default) or <c>8580</c>; <c>cia</c> is <c>6526</c> (the
    ///   default) or <c>8521</c>. <c>sound</c> is <c>speaker</c> (the default), which plays the SID, or <c>off</c>.
    ///  </para>
    ///  <para>
    ///   Game controllers drive the joysticks unless <c>controllers</c> is false: the first in control port 2, or
    ///   the port <c>joystickPort</c> names, and the second in the other. <c>controllerType</c> <c>koalaPad</c> puts a
    ///   KoalaPad in port 1, where its owner's manual says it goes, which leaves port 2 to a controller,
    ///   whatever <c>joystickPort</c> says; <c>mouse1351</c> puts a 1351 mouse there instead, and
    ///   <c>mouse1351Joystick</c> one in its joystick mode.
    ///  </para>
    ///  <para>
    ///   <c>diskUnits</c> and <c>disks</c> connect 1541s and 1581s to the serial bus and put disks in them; see
    ///   <see cref="LaunchDisks"/>. <c>printer</c> connects a printer to it; see <see cref="LaunchPrinter"/>.
    ///   <c>userPort</c> <c>rs232</c> connects an RS-232 interface to the user port; see <see cref="UserPortInterface"/>.
    ///   <c>cassette</c> puts a tape (<c>.tap</c>, <c>.wav</c>, <c>.prg</c> or
    ///   <c>.t64</c>) in the Datasette with PLAY down. <c>cartridge</c> puts one in the expansion port: a VICE
    ///   <c>.crt</c>, whose header says its hardware, or a raw ROM, 8K at <c>$8000</c> or 16K at <c>$8000-$BFFF</c>,
    ///   or with <c>cartridgeUltimax</c> a 4K or 8K Ultimax one at <c>$E000</c>, which starts from its own reset
    ///   vector; one at <c>$8000</c> that signs itself starts at power-on. <c>ramExpansion</c> puts a RAM expansion
    ///   unit there instead: <c>1700</c>, <c>1764</c> or <c>1750</c>, or <c>none</c> (the default).
    ///  </para>
    ///  <para>
    ///   BASIC's thread takes its addresses from the SDK's source of the 64's BASIC, <c>C64/Basic.asm</c>, beside the
    ///   host or in <c>sdkRoms</c>, when it builds the machine's BASIC, and otherwise from the ROM's symbol file.
    ///  </para>
    /// </remarks>
    /// <param name="args">The arguments.</param>
    /// <returns>The target, through the reset sequence.</returns>
    /// <exception cref="ArgumentException">An argument is missing or invalid.</exception>
    internal static C64DebugTarget Launch(JsonObject args)
    {
        bool pal = (args.String("video") ?? "ntsc") switch
        {
            "ntsc" => false,
            "pal" => true,
            _ => throw new ArgumentException("video must be ntsc or pal.")
        };

        VicIIModel model = (args.String("vicModel")?.ToLowerInvariant(), pal) switch
        {
            (null, false) or ("6567r8", false) => VicIIModel.Mos6567R8,
            ("6567r56a", false) => VicIIModel.Mos6567R56A,
            (null, true) or ("6569", true) => VicIIModel.Mos6569,
            ("6567r8" or "6567r56a" or "6569", _) => throw new ArgumentException(
                "vicModel is 6567r8 or 6567r56a with video ntsc, and 6569 with video pal."),
            _ => throw new ArgumentException("vicModel must be 6567r8, 6567r56a or 6569.")
        };

        int revision = args.Int("kernal") ?? 3;
        if (revision is < 1 or > 3) { throw new ArgumentException("kernal must be 1, 2 or 3."); }

        SidModel sid = (args.String("sid") ?? "6581") switch
        {
            "6581" => SidModel.Mos6581,
            "8580" => SidModel.Mos8580,
            _ => throw new ArgumentException("sid must be 6581 or 8580.")
        };

        Cia6526Revision cia = (args.String("cia") ?? "6526") switch
        {
            "6526" => Cia6526Revision.Mos6526,
            "8521" => Cia6526Revision.Mos8521,
            _ => throw new ArgumentException("cia must be 6526 or 8521.")
        };

        int port = args.Int("joystickPort") ?? 2;
        if (port is not (1 or 2)) { throw new ArgumentException("joystickPort must be 1 or 2."); }

        string? sources = args.FullPath("sdkRoms");
        string sdk = SdkDirectory(sources);

        // The ROM library's, or what the launch names the old way.
        RomSelector? selector = RomsFor(args, sources, sdk);
        RomSelection? board = selector?.Select(BoardRoms, usual: args.Int("kernal") is { } kernal ? $"{BoardRoms}-{kernal}" : null);
        LaunchRoms.Require(args, board);
        (C64Roms roms, string? directory) = board is not null
            ? (RomsIn(board), null)
            : LaunchRoms.Choose(
                args,
                "RETROCORE_C64_ROMS",
                "c64-roms/extract",
                dumps => LoadRoms(DumpFolder(dumps), revision),
                () => BuildRoms(sdk, revision));

        if (board is not null && selector is not null) { revision = RevisionOf(board, selector.Catalog, revision); }

        (C64Cartridge? cartridge, string? cartridgeName) = LoadCartridge(args);
        CommodoreRamExpansion? expansion = RamExpansionUnit.Launched(args);
        if (cartridge is not null && expansion is not null)
        {
            throw new ArgumentException("The expansion port takes a cartridge or a ramExpansion, not both.");
        }

        C64Machine machine = new(roms, model, sid, cia, cartridge, expansion);
        C64DebugTarget target = new(machine)
        {
            _romSelector = selector,
            _mayMissRoms = LaunchRoms.MayMiss(args),
            _boardRoms = board,
            KernalRevision = revision,
            ControllerPort = port,
            SdkRoms = directory is null,
            CartridgeName = cartridgeName
        };

        if (args.String("screen") is { } screen) { target.Screen = screen; }
        target.SetSound(args.String("sound") ?? "speaker");
        CommodoreController controller = Mouse1351.Launched(args);
        if (controller == CommodoreController.KoalaPad) { target.ConnectPad(); }
        else if (controller != CommodoreController.Joystick) { target.ConnectMouse(controller); }

        // BASIC's addresses, from the source of the 64's BASIC, the SDK's or an SDK folder's, when it builds this
        // machine's ROM, or from the ROM's symbol file; a BASIC with none of these gets no thread.
        target.SetBasicSymbols(sdk);

        target.SdkDosDirectory = DosDirectory(sdk);
        target.LaunchDisks(args, LaunchRoms.Folders(args, "RETROCORE_C64_ROMS", "c64-roms/extract", directory));
        LaunchPrinter.ConnectSerialBus(args, machine.AddPrinter);
        UserPortInterface.Connect(args, machine.AddRs232);
        if (args.String("cassette") is { } tape) { CommodoreTapeMedia.Insert(machine.Cassette, tape); }

        // After every step that can refuse the launch, as nothing disposes a target whose launch throws: a controller
        // monitor started before a refused disk would be left reading the game controllers.
        target.StartControllers(args);

        // Power-up's reset sequence takes seven cycles, after which the kernal's first instruction is next.
        machine.Run(7);
        return target;
    }

    /// <summary>
    ///  Runs the machine in emulated time, before a program loads, so the kernal and BASIC set up their RAM.
    /// </summary>
    /// <param name="seconds">The emulated seconds.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * _machine.CpuHertz));
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
    }

    /// <summary>
    ///  Loads a <c>.prg</c> file as the kernal's LOAD does. A BASIC program, one at <c>$0801</c>, is linked where
    ///  BASIC's program starts and BASIC's pointers are set past it; <c>RUN</c> is typed when asked. Any other is
    ///  machine code, which starts at its entry.
    /// </summary>
    /// <param name="prg">The file's bytes.</param>
    /// <param name="run">Whether to run a BASIC program.</param>
    /// <param name="entry">The machine code's entry, or null for its first byte.</param>
    /// <exception cref="ArgumentException">The file is too short, or does not fit in RAM.</exception>
    internal void LoadPrg(ReadOnlySpan<byte> prg, bool run, int? entry)
    {
        if (prg.Length < 3) { throw new ArgumentException("A .prg file is its load address and at least a byte."); }
        int address = prg[0] | (prg[1] << 8);
        bool basic = address == C64Machine.BasicStart;

        // A BASIC program goes where TXTTAB says, which the kernal sets as it starts: before then it is zero.
        if (basic && (_machine.Bus.Peek(0x2B) | (_machine.Bus.Peek(0x2C) << 8)) < 0x0400)
        {
            throw new ArgumentException(
                "A BASIC .prg loads where BASIC's program starts, which the kernal has not set yet; give bootSeconds "
                    + "time to start.");
        }

        (ushort start, _) = _machine.LoadProgram(prg);
        if (!basic)
        {
            ProgramCounter = checked((ushort)(entry ?? start));
            return;
        }

        if (run)
        {
            foreach (char key in "RUN\r") { Key(key); }
        }
    }

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    /// <remarks>
    ///  <para>
    ///   The drives' disks (insert, eject and writeProtect), as the VIC-20's are worked, and the Datasette's keys and
    ///   tape. The cartridge is the launch's, fixed while the machine runs.
    ///  </para>
    /// </remarks>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        if (device is IDiskDrive drive)
        {
            Vic20DebugTarget.DriveAction(drive, action, args);
            return;
        }

        if (device is not CommodoreDatasette deck)
        {
            throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }

        DatasetteAction(deck, action, args);
    }

    /// <summary>
    ///  Does a Datasette's action: insert, play, record, stop, rewind or eject.
    /// </summary>
    /// <param name="deck">The Datasette.</param>
    /// <param name="action">The action.</param>
    /// <param name="args">The action's arguments: <c>path</c> to insert.</param>
    /// <exception cref="ArgumentException">The action or its arguments are invalid.</exception>
    internal static void DatasetteAction(CommodoreDatasette deck, string action, JsonObject args)
    {
        switch (action)
        {
            case "insert":
                string path = args.String("path") ?? throw new ArgumentException("path is required.");
                CommodoreTapeMedia.Insert(deck, path);
                break;
            case "play":
                deck.Play();
                break;
            case "record":
                // RECORD over the tape in it at the head, or a blank one put in for it.
                if (deck.Tape is null)
                {
                    deck.Insert(new CommodoreTape(), "Blank tape", "TAP", changed: true);
                }

                deck.Record();
                break;
            case "stop":
                deck.Stop();
                break;
            case "rewind":
                deck.Rewind();
                break;
            case "eject":
                deck.Eject();
                break;
            default:
                throw new ArgumentException($"{deck.Info.Name} does not support {action}.");
        }
    }

    // The launch's cartridge, a VICE .crt or a raw ROM, and its file name for the Machine view.
    private static (C64Cartridge? Cartridge, string? Name) LoadCartridge(JsonObject args)
    {
        JsonValueKind kind = args["cartridge"]?.GetValueKind() ?? JsonValueKind.Null;
        if (kind is not (JsonValueKind.String or JsonValueKind.Null))
        {
            throw new ArgumentException("cartridge is one file's path on the 64.");
        }

        if (args.String("cartridge") is not { } path)
        {
            return args.Bool("cartridgeUltimax") == true
                ? throw new ArgumentException("cartridgeUltimax needs a cartridge.")
                : (null, null);
        }

        string full = Path.GetFullPath(path);
        string name = Path.GetFileName(full);
        try
        {
            bool ultimax = args.Bool("cartridgeUltimax") ?? false;
            C64Cartridge cartridge = C64Cartridge.Load(File.ReadAllBytes(full), name, ultimax);

            return (cartridge, name);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            throw new ArgumentException($"The cartridge cannot be loaded: {exception.Message}");
        }
    }

    // MAME's dumps, in a folder of the set.
    private static C64Roms LoadRoms(string folder, int revision) => LaunchRoms.Load(
        () => C64Roms.LoadFromDirectory(folder, revision),
        "MAME's c64 ROM set");

    // The SDK's build of the chips, for the kernal's revision, from the sources in a directory.
    private static C64Roms BuildRoms(string sdk, int revision)
    {
        try
        {
            return C64SdkModules.BuildRoms(revision, sdk);
        }
        catch (Exception exception)
            when (exception is (IOException or UnauthorizedAccessException or InvalidDataException) and not MissingSourceException)
        {
            throw new ArgumentException(
                $"The SDK's sources in {sdk} cannot build the 64's ROMs: {exception.Message}");
        }
    }

    // The folder of the chips: the directory, or its MAME set's folder.
    private static string DumpFolder(string directory)
    {
        string set = Path.Join(directory, "c64");
        return Directory.Exists(set) ? set : directory;
    }
}
