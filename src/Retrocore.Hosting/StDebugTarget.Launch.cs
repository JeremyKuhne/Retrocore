// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.AtariST;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Chips.Scsi;
using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class StDebugTarget
{
    // The machine's variable and its folder in the cache, as its tests use them.
    private const string RomVariable = "RETROCORE_ATARIST_ROMS";
    private const string RomFolder = "atarist-roms/extract";
    private const string KeyboardRom = "keyboard.u1";
    // The 68000's interrupt mask while TOS runs, which leaves out the horizontal blank's interrupts.
    private const int UsualMask = 3;

    // The value of tos for the first 520STs' boot ROM, which loads TOS from a disk, and MAME's name of it.
    private const string BootRom = "boot";
    private const string BootRomChip = "tos099.bin";

    private const string FirstTos = "1.00";

    /// <summary>
    ///  Gets the TOS that the ST, the Mega ST and the STacy start with.
    /// </summary>
    internal const string DefaultTos = "1.04";

    /// <summary>
    ///  Gets the TOS that the STE starts with.
    /// </summary>
    internal const string DefaultSteTos = "1.62";

    private const string TosInChips = "2.05";

    /// <summary>
    ///  Gets the TOS that the Mega STE starts with.
    /// </summary>
    internal const string DefaultMegaSteTos = "2.06";

    // When a key ends TOS 2's wait for a hard disk: later than it clears 4 MB of memory, which is before
    // it looks at the keyboard.
    private const int KeySeconds = 4;

    // TOS counts the clock's years from GEMDOS's first.
    private const int ClockBaseYear = 1980;

    // The boot ROM, and the versions of TOS whose ROMs are 192 KB, with MAME's names of the United States ones, then
    // the STE's, of which MAME's 1.62 is the British edition, and the Mega STE's.
    private static readonly OrderedDictionary<string, string> s_versions = new()
    {
        [BootRom] = BootRomChip,
        [FirstTos] = "tos100.bin",
        ["1.02"] = "tos102.bin",
        [DefaultTos] = "tos104.bin"
    };

    // The Mega ST came with TOS 1.02, the first that knows the blitter.
    private static readonly OrderedDictionary<string, string> s_megaStVersions = new()
    {
        ["1.02"] = "tos102.bin",
        [DefaultTos] = "tos104.bin"
    };

    // The STacy came with TOS 1.04 (CA200528, the parts list of its LST-4 board).
    private static readonly OrderedDictionary<string, string> s_stacyVersions = new() { [DefaultTos] = "tos104.bin" };

    private static readonly OrderedDictionary<string, string> s_steVersions = new()
    {
        ["1.06"] = "tos106.bin",
        [DefaultSteTos] = "tos162.bin"
    };

    private static readonly OrderedDictionary<string, string> s_megaSteVersions = new()
    {
        [TosInChips] = "tos205.bin",
        [DefaultMegaSteTos] = "tos206.bin"
    };

    // The two chips MAME has TOS 2.05 in, the even bytes' and the odd bytes'.
    private static readonly string[] s_tosChips =
        ["atari mega ste 205 018 tms27c010.bin", "atari mega ste 205 019 tms27c010.bin"];

    /// <summary>
    ///  Gets how long to run TOS before a program loads. With a disk in drive A, it has cleared memory and drawn the
    ///  desktop by 3.6 seconds with 1 MB and 4.9 with 4 MB. With none, it tries the drive first and draws the desktop
    ///  at 58 seconds (59 in MAME 0.289's <c>st</c>). The STE's first waits until ten seconds after power-up for a hard
    ///  disk to answer, and draws the desktop at 13.5 seconds with 1 MB, 15.3 with 4 MB, and 40.5 without a disk. The
    ///  Mega STE's, once a key has ended its wait for one (<see cref="EndHardDiskWait"/>), draws it by 10 seconds,
    ///  and without a disk by 26.5 seconds on TOS 2.06 and 127 on 2.05, which tries each drive for as long as the ST's.
    ///  The times here leave a little more.
    /// </summary>
    internal double StartupSeconds
    {
        get
        {
            bool hasDisk = _machine.Drives[0].Disk is not null;
            double megabytes = _machine.Bus.MemoryController.Ram.Length / (double)0x10_0000;
            if (_machine.Model.IsAccelerated)
            {
                return hasDisk ? 12 : _tos == TosInChips ? 130 : 29;
            }

            return _machine.Model.IsEnhanced
                ? (hasDisk ? 14 : 42) + (megabytes * 0.6)
                : hasDisk ? 5 + (megabytes * 0.25) : 60;
        }
    }

    /// <summary>
    ///  Presses the key that ends the wait of the Mega STE's TOS, which after power-on leaves a hard disk 80 seconds to
    ///  start turning, whether there is one or not. The other machines' have none.
    /// </summary>
    private void EndHardDiskWait()
    {
        if (_machine.Model.IsAccelerated) { _machine.Bus.Keyboard.Type(' '); }
    }

    /// <summary>
    ///  Builds an Atari ST, Mega ST, STacy, STE or Mega STE from a launch's arguments: the <c>model</c>, <c>st</c> (the
    ///  default), <c>megast</c>, <c>stacy</c>, <c>ste</c> or <c>megaste</c>, the version of TOS in <c>tos</c>,
    ///  <c>boot</c> (only on the ST, the first ones' boot ROM, without TOS), <c>1.00</c> (only on the ST), <c>1.02</c>
    ///  (not on the STacy) or <c>1.04</c> (the default), and on the STE <c>1.06</c> or <c>1.62</c> (its default), on
    ///  the Mega STE <c>2.05</c> or <c>2.06</c> (its default), the memory in <c>ramKilobytes</c>, <c>512</c>,
    ///  <c>1024</c> (the ST's, STacy's and STE's default and the STacy's and Mega STE's least), <c>2048</c> (the Mega
    ///  ST's default and least, and the Mega STE's default) or <c>4096</c>, the <c>monitor</c>, <c>color</c> (the
    ///  default) or <c>monochrome</c> (the STacy's default, its panel), the floppy disks in <c>disks</c>, for drives A
    ///  and B, the hard disks in <c>hardDisks</c>, by their controllers' numbers, the Mega ST's, STacy's and Mega STE's
    ///  clock's <c>time</c>, the host's by default, and the <c>sound</c>, <c>speaker</c> (the default) or <c>off</c>.
    ///  An <c>executable</c>, a GEMDOS program, starts from a disk built for it (<see cref="StartProgram"/>), with the
    ///  <c>programFiles</c> beside it and the <c>commandLine</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROMs are TOS's and the keyboard's, from MAME's <c>st</c> set, <c>ste</c> for the STE or <c>megaste</c> for
    ///   the Mega STE, in <c>romDirectory</c>, <c>RETROCORE_ATARIST_ROMS</c> or the cache's <c>atarist-roms/extract</c>
    ///   folder, in the folder or its set's. The SDK builds every version of TOS, the boot ROM and the keyboard's ROM
    ///   when there is no dump of them, unless <c>roms</c> is <c>dumps</c>, so every model starts without any.
    ///  </para>
    ///  <para>
    ///   Game controllers are the joysticks unless <c>controllers</c> is false: the first in port 1, the second in port
    ///   0, and on the STE four more on its controller ports.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, stopped where the 68000's reset exception enters the ROM.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static StDebugTarget Launch(JsonObject args)
    {
        StModel model = ModelOf(args);
        int memory = args.Int("ramKilobytes") ?? model.RamSize / 1024;
        if (!model.RamSizes.Contains(memory * 1024))
        {
            string sizes = string.Join(", ", model.RamSizes.Select(size => size / 1024));
            throw new ArgumentException($"The {model.Name}'s ramKilobytes is {sizes}, not {memory}.");
        }

        StMonitor monitor = args.String("monitor") switch
        {
            null or "" => model.Monitor,
            "color" => StMonitor.Color,
            "monochrome" => StMonitor.Monochrome,
            _ => throw new ArgumentException("monitor must be color or monochrome.")
        };

        string?[] disks = args.ImagePaths("disks", "Disk.st");
        if (disks.Length > 2) { throw new ArgumentException($"The {model.Name} has two floppy drives."); }

        string?[] hardDisks = args.ImagePaths("hardDisks", "Hard Disk.img");
        if (hardDisks.Length > StBus.MostHardDisks)
        {
            throw new ArgumentException($"The hard disk port takes {StBus.MostHardDisks} hard disks.");
        }

        string tos = VersionOf(args, model);
        StLaunchProgram? program = ReadProgram(args, tos, disks, hardDisks);
        (byte[] rom, byte[] keyboard) = ChooseRoms(args, model, tos);
        StMachine machine = new(model, rom, keyboard, monitor, memory * 1024);
        for (int i = 0; i < disks.Length; i++)
        {
            if (disks[i] is { } disk) { FloppyMedia.Insert(machine.Drives[i], disk, FloppyFamily.AtariSt); }
        }

        if (hardDisks.Length != 0) { machine.Bus.SetHardDiskCount(hardDisks.Length); }
        for (int i = 0; i < hardDisks.Length; i++)
        {
            if (hardDisks[i] is { } disk) { HardDiskMedia.Insert(machine.Bus.HardDisks[i], disk); }
        }

        if (args.String("cartridge") is { Length: > 0 } cartridge) { InsertCartridge(machine, cartridge); }
        LaunchPrinter.Connect(args, machine.Bus.Ports.PrinterPort);
        if (machine.Bus.Clock is { } clock)
        {
            clock.SetTime(args.String("time") is { } text ? ParseTime(text) : DateTime.Now, ClockBaseYear);
        }

        StDebugTarget target = new(machine, tos, monitor) { _launchProgram = program };
        target.SetSound(args.String("sound") ?? "speaker");

        if (program is not null) { target.InsertProgramDisk(program); }

        // The 68000 powers up at a boundary, with its reset exception to take, and a cartridge in its port already.
        machine.Bus.CartridgePort.AcknowledgeReset();
        machine.Step();
        target.ToBoundary();

        // After every step that can refuse the launch, as nothing disposes a target whose launch throws.
        if (args.Bool("controllers") ?? true) { target.ReadControllers(); }
        return target;
    }

    /// <summary>
    ///  Says why a launch would find no ROMs. Another fault, such as a ROM of the wrong size, is still an exception.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The reason, without its full stop, or null when the ROMs are there.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump cannot be read.</exception>
    /// <exception cref="InvalidDataException">
    ///  The SDK's source of TOS, the boot ROM or the keyboard's ROM has errors.
    /// </exception>
    internal static string? MissingRoms(JsonObject args)
    {
        try
        {
            StModel model = ModelOf(args);
            ChooseRoms(args, model, VersionOf(args, model));
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    private static DateTime ParseTime(string time) =>
        DateTime.TryParse(time, CultureInfo.InvariantCulture, DateTimeStyles.AllowWhiteSpaces, out DateTime parsed)
            ? parsed
            : throw new ArgumentException("time must be a date and time, such as 1987-09-01T09:30:00.");

    private static StModel ModelOf(JsonObject args) => args.String("model") switch
    {
        null or "" or "st" => StModel.St,
        "megast" => StModel.MegaSt,
        "stacy" => StModel.Stacy,
        "ste" => StModel.Ste,
        "megaste" => StModel.MegaSte,
        string other => throw new ArgumentException($"model must be st, megast, stacy, ste or megaste, not {other}.")
    };

    private static string VersionOf(JsonObject args, StModel model)
    {
        OrderedDictionary<string, string> versions = VersionsOf(model);
        string tos = args.String("tos") is { Length: > 0 } given
            ? given
            : model.IsAccelerated ? DefaultMegaSteTos : model.IsEnhanced ? DefaultSteTos : DefaultTos;

        if (model.HasBlitter && tos == FirstTos)
        {
            string others = string.Join(" or ", versions.Keys);
            throw new ArgumentException($"TOS {tos} is older than the {model.Name}: tos must be {others}.");
        }

        return versions.ContainsKey(tos)
            ? tos
            : throw new ArgumentException(
                $"The {model.Name}'s tos must be one of {string.Join(", ", versions.Keys)}, not {tos}.");
    }

    private static OrderedDictionary<string, string> VersionsOf(StModel model) => model switch
    {
        { IsAccelerated: true } => s_megaSteVersions,
        { IsEnhanced: true } => s_steVersions,
        { HasLcd: true } => s_stacyVersions,
        { HasBlitter: true } => s_megaStVersions,
        _ => s_versions
    };

    // MAME's set for the model.
    private static string SetOf(StModel model) =>
        model.IsAccelerated ? "megaste" : model.IsEnhanced ? "ste" : "st";

    private static string Needed(StModel model) => $"MAME's {SetOf(model)} set unzipped, in its folder or alone";

    // The SDK's build stands in for a dump that isn't there, but roms can ask for dumps alone.
    private static (byte[] Rom, byte[] Keyboard) ChooseRoms(JsonObject args, StModel model, string tos)
    {
        (byte[]? rom, byte[]? keyboard) = LaunchRoms.Choose<(byte[]?, byte[]?)>(
            args,
            RomVariable,
            RomFolder,
            directory => LaunchRoms.Load(
                () => (TosChip(args, directory, model, tos), KeyboardChip(args, directory, SetOf(model))),
                Needed(model)),
            () => (null, null),
            holds: roms => roms.Item1 is not null).Roms;

        // Built out here, so that an error in a source isn't taken for one in the dumps.
        string? sources = args.FullPath("sdkRoms");
        if (rom is null && keyboard is null)
        {
            byte[][] built = LaunchRoms.Built(
                args,
                RomVariable,
                RomFolder,
                () => ParallelRomBuild.InOrder(BuildSystem, () => StSdkModules.BuildKeyboard(sources)),
                Load<byte[][]>);

            return (built[0], built[1]);
        }

        rom ??= LaunchRoms.Built(args, RomVariable, RomFolder, BuildSystem, Load<byte[]>);
        keyboard ??= LaunchRoms.Built(args, RomVariable, RomFolder, () => StSdkModules.BuildKeyboard(sources), Load<byte[]>);
        return (rom, keyboard);

        // Only says what is needed, as the dumps were looked for above.
        T Load<T>(string directory) => throw new ArgumentException($"romDirectory needs {Needed(model)}.");

        byte[] BuildSystem() => tos == BootRom ? StSdkModules.BuildBootRom(sources) : StSdkModules.BuildTos(sources, tos);
    }

    // TOS's dump or the boot ROM's, or null for the SDK's build.
    private static byte[]? TosChip(JsonObject args, string directory, StModel model, string tos) =>
        args.String("roms") != "dumps" && !HasTosDump(directory, model, tos)
            ? null
            : tos == BootRom
                ? Chip(directory, SetOf(model), BootRomChip, StSdkModules.BootRomSize)
                : Tos(directory, model, tos);

    // Whether the folder has the version's dump, in one file or as TOS 2.05's two chips.
    private static bool HasTosDump(string directory, StModel model, string tos)
    {
        return Has(VersionsOf(model)[tos]) || (tos == TosInChips && s_tosChips.All(Has));

        bool Has(string name) => Trs80Model3DebugTarget.Find(directory, [SetOf(model)], name) is not null;
    }

    // The keyboard's dump, or null for the SDK's build.
    private static byte[]? KeyboardChip(JsonObject args, string directory, string set) =>
        args.String("roms") != "dumps" && Trs80Model3DebugTarget.Find(directory, [set], KeyboardRom) is null
            ? null
            : Chip(directory, set, KeyboardRom, StKeyboard.RomSize);

    // TOS 2.05 is in two chips, unless they have been joined under the name the others have.
    private static byte[] Tos(string directory, StModel model, string tos)
    {
        string set = SetOf(model);
        string name = VersionsOf(model)[tos];
        if (tos != TosInChips || Trs80Model3DebugTarget.Find(directory, [set], name) is not null)
        {
            return Chip(directory, set, name, model.TosSize);
        }

        byte[] rom = new byte[model.TosSize];
        for (int i = 0; i < s_tosChips.Length; i++)
        {
            byte[] chip = Chip(directory, set, s_tosChips[i], rom.Length / 2);
            for (int j = 0; j < chip.Length; j++) { rom[(j * 2) + i] = chip[j]; }
        }

        return rom;
    }

    private static byte[] Chip(string directory, string set, string name, int size)
    {
        string path = Trs80Model3DebugTarget.Find(directory, [set], name)
            ?? throw new FileNotFoundException($"{name} is missing.", Path.Join(directory, name));

        byte[] chip = File.ReadAllBytes(path);
        return chip.Length == size
            ? chip
            : throw new InvalidDataException($"{name} has {chip.Length} bytes, not {size}.");
    }

    /// <summary>
    ///  Runs the machine for a while, ending at an instruction boundary while the 68000 runs.
    /// </summary>
    /// <param name="seconds">The machine time to run.</param>
    /// <param name="forProgram">
    ///  Whether a program loads next: the machine then runs on, for up to a second, out of any interrupt it is
    ///  in, which would hold the timers' and the keyboard's from the program. A key ends TOS 2's wait for a hard disk
    ///  on the way.
    /// </param>
    internal void Boot(double seconds, bool forProgram)
    {
        ulong start = _machine.Clock;
        ulong clocks = (ulong)(seconds * _machine.Model.BoardClocksPerSecond);
        if (forProgram && seconds > KeySeconds)
        {
            _machine.Run(KeySeconds * _machine.Model.BoardClocksPerSecond);
            EndHardDiskWait();
        }

        ulong elapsed = _machine.Clock - start;
        if (elapsed < clocks) { _machine.Run(clocks - elapsed); }
        ToBoundary();
        ulong end = _machine.Clock + _machine.Model.BoardClocksPerSecond;
        while (forProgram && InterruptMask > UsualMask && _machine.Clock < end)
        {
            _machine.Step();
            ToBoundary();
        }
    }

    private int InterruptMask => (_machine.Processor.Registers.StatusRegister >> 8) & 7;

    // Runs on to the 68000's next boundary; a halted one has none, and is left where it is.
    private void ToBoundary()
    {
        while (!_machine.Processor.IsHalted && !_machine.Processor.IsInstructionBoundary) { _machine.Step(); }
        Stepper.Forget();
    }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => ((Machines.IMachine)_machine).Devices;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (FloppyDrive drive, "insert"):
                string path = args.String("path") ?? throw new ArgumentException("path is required.");
                FloppyMedia.Insert(drive, path, FloppyFamily.AtariSt);
                break;
            case (FloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (FloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(
                    args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));

                break;
            case (ScsiHardDiskSlot disk, _) when HardDiskMedia.Act(disk, action, args):
                break;
            case (CartridgeSlot<StCartridge> slot, "insert"):
                MediaActions.CartridgeGeneration(slot, args);
                InsertCartridge(
                    _machine,
                    args.String("path") ?? throw new ArgumentException("path is required."),
                    args.String("sha256") ?? args.String("sourceHash"));

                break;
            case (CartridgeSlot<StCartridge> slot, "eject"):
                MediaActions.CartridgeGeneration(slot, args);
                slot.Eject();
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    private static void InsertCartridge(StMachine machine, string path, string? hash = null)
    {
        (string full, byte[] bytes, string format, string sourceHash) = MediaActions.CartridgeImage(path, hash);
        machine.Bus.CartridgePort.Insert(new(bytes), full, format, board: null, full, sourceHash);
    }

    // retro/media: inserts, ejects, saves, reverts and undoes the disk in drive 0, A, or 1, B, or the hard disk
    // whose controller's number drive gives.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        IReadOnlyList<IDevice> devices = args.String("device") switch
        {
            "disk" => _machine.Drives,
            "hardDisk" => _machine.Bus.HardDisks,
            _ => throw new ArgumentException(
                "device must be disk or hardDisk; actions include insert, eject, writeProtect, save, revert and undo.")
        };

        int number = args.Int("drive") ?? 0;
        if (number < 0 || number >= devices.Count)
        {
            throw new ArgumentException($"There is no drive {number}.");
        }

        // The host keeps a changed disk for Undo only after the machine has acted.
        IDevice device = devices[number];
        void Act(string what, JsonObject with) => DeviceAction(device, what, with);
        JsonObject? answer = MediaActions.Device(device, action, args, Act);
        if (answer is null) { DeviceAction(device, action, args); }
        else if (answer.String("outcome") != "discarded") { return answer; }

        return MediaActions.WithAnswer(MediaState(), answer);
    }

    private JsonObject MediaState() => new()
    {
        ["disks"] = _machine.Drives.Select(drive => new JsonObject
        {
            ["drive"] = drive.Drive,
            ["path"] = drive.Media?.Label,
            ["mounted"] = drive.Disk is not null,
            ["cylinder"] = drive.Head.Track,
            ["selected"] = drive.Head.Selected
        }).ToJsonArray(),
        ["hardDisks"] = HardDiskMedia.State(_machine.Bus.HardDisks)
    };
}
