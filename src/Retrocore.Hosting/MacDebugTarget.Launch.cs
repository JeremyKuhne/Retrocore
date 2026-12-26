// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class MacDebugTarget
{
    // The machine's variable and its folder in the cache, as its tests use them.
    private const string RomVariable = "RETROCORE_MAC_ROMS";
    private const string RomFolder = "mac-roms/extract";
    private const string ClassicRom = "341-0813__=c=1983-90_apple__japan__910d_d.27c4096_be.ue1";

    /// <summary>
    ///  Gets how long to run the ROM before a program loads. The 64K ROMs have tested memory, set up the system and
    ///  first looked for a disk by 2.4 seconds; the Plus's does it by 8.8 seconds with 1 MB, 16.0 with 2 MB and 30.6
    ///  with 4 MB. The Macintosh SE's has set up the system by 8.0 seconds with 1 MB, 12.5 with 2 MB and 21.6 with 4
    ///  MB, as the Classic's has, and then waits for a hard disk. The times here leave a few seconds more, for 512 KB
    ///  and 2.5 MB too.
    /// </summary>
    internal double StartupSeconds =>
        HasLargeRom ? 5 + (_machine.Bus.Ram.Length * (_machine.Model.IsSE ? 5.0 : 8.0) / 0x10_0000) : 5;

    // The clock chip counts from the start of 1904.
    private static readonly DateTime s_epoch = new(1904, 1, 1);

    /// <summary>
    ///  Builds a Macintosh 128K, 512K, Plus or SE, which the launch's <c>machine</c> says, from its arguments: the
    ///  512K's <c>model</c>, <c>512k</c> (the default) or <c>512ke</c>, the enhanced one, or the SE's
    ///  <c>fdhd</c> or <c>classic</c>, the ROM, the Plus's or SE's memory in <c>ramKilobytes</c>, the floppy disks in
    ///  <c>disks</c>, for the internal drive, the external one, which <c>externalDrive</c> or a second entry plugs in,
    ///  and the SE's second internal one, which <c>upperDrive</c> or a third entry puts in, the Plus's or SE's SCSI
    ///  hard disks in <c>hardDisks</c>, by their IDs from 0, Apple's Hard Disk 20s on the external drive port of all
    ///  but the 128K in <c>hd20Disks</c>, in their order there, an ImageWriter on the printer port with
    ///  <c>printer</c>, <c>imagewriter</c> or <c>imagewriter2</c>, or LocalTalk there with <c>localTalk</c>, <c>computer</c> or <c>network</c> for what its
    ///  cable reaches, the clock chip's parameter RAM from the <c>parameterMemory</c> file, which keeps it between
    ///  sessions (see <see cref="SaveRecordings"/>), the clock from <c>time</c> or the host's, and the <c>sound</c>,
    ///  <c>speaker</c> (the default) or <c>off</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROM is MAME's <c>mac128k</c>, <c>mac512k</c>, <c>mac512ke</c> or <c>macplus</c> set's two chips, or its
    ///   <c>macse</c>, <c>macsefd</c> or <c>macclasc</c> set's one file, and that of the Apple Desktop Bus
    ///   transceiver's firmware, in <c>romDirectory</c>, <c>RETROCORE_MAC_ROMS</c> or the cache's
    ///   <c>mac-roms/extract</c> folder, each in the folder or its set's. <c>roms</c> can also have it built
    ///   from the SDK's <c>Rom64K.asm</c>, <c>PlusRom.asm</c> or <c>SeRom.asm</c>, the last with
    ///   <c>AdbTransceiver.asm</c>, in <c>sdkRoms</c> or beside the host, as <see cref="LaunchRoms"/> chooses. The SDK's
    ///   build of the Macintosh Classic's has no startup disk in it, which is Apple's system.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="connects">
    ///  Whether LocalTalk's cable is connected; a machine that is off doesn't open the network.
    /// </param>
    /// <returns>The target, stopped where the 68000's reset exception enters the ROM.</returns>
    /// <exception cref="ArgumentException">
    ///  An argument is wrong, a dump is missing or the network can't be opened.
    /// </exception>
    internal static MacDebugTarget Launch(JsonObject args, bool connects = true)
    {
        MacModel model = ModelOf(args.String("machine"), args.String("model"));
        int memory = args.Int("ramKilobytes") ?? model.RamSize / 1024;
        if (!model.RamSizes.Contains(memory * 1024))
        {
            string sizes = string.Join(", ", model.RamSizes.Select(size => size / 1024));
            throw new ArgumentException($"The {model.Name}'s ramKilobytes is {sizes}, not {memory}.");
        }

        bool? localTalk = LocalTalkNetwork(args);
        (byte[] rom, byte[] transceiver, AssemblyResult? built) = ChooseRom(args, model);
        MacintoshMachine machine = new(model, rom, memory * 1024, transceiver);
        MacDrives drives = machine.Bus.Drives;

        string?[] disks = args.ImagePaths("disks", "System.dc42");
        int places = drives.Upper is null ? 2 : 3;
        if (disks.Length > places)
        {
            throw new ArgumentException($"The {model.Name} has {(places == 2 ? "two" : "three")} floppy drives.");
        }

        if (disks is [_, not null, ..] && args.Bool("externalDrive") == false)
        {
            throw new ArgumentException("The second disk goes in the external drive: leave externalDrive out or true.");
        }

        if (disks is [_, _, not null] && args.Bool("upperDrive") == false)
        {
            throw new ArgumentException("The third disk goes in the upper drive: leave upperDrive out or true.");
        }

        if (drives.Upper is null && args.Bool("upperDrive") == true)
        {
            throw new ArgumentException($"The {model.Name} has no place for upperDrive's second internal drive.");
        }

        // A second entry left empty plugs the drive in too: its image may be gone, and the journal has its disk to put
        // back (OffMachine.WithoutGoneImages).
        // The third entry does so for the SE's upper drive.
        drives.HasExternal = args.Bool("externalDrive") ?? disks.Length >= 2;
        drives.HasUpper = args.Bool("upperDrive") ?? disks.Length == 3;
        if (disks is [{ } first, ..]) { InsertFloppy(drives.Internal, first); }
        if (disks is [_, { } second, ..]) { InsertFloppy(drives.External, second); }
        if (disks is [_, _, { } third] && drives.Upper is { } upper) { InsertFloppy(upper, third); }

        string?[] hardDisks = args.ImagePaths("hardDisks", "Hard Disk.img");
        if (hardDisks.Length != 0) { InsertHardDisks(machine.Bus, hardDisks); }

        string?[] hd20Disks = args.ImagePaths("hd20Disks", "HD20.img");
        if (hd20Disks.Length != 0) { InsertHd20Disks(machine, hd20Disks); }

        LaunchPrinter.ConnectApple(
            PrinterArguments(args),
            (long)MacintoshMachine.ClocksPerSecond,
            "the printer port, SCC channel B",
            machine.Bus.ConnectPrinter,
            takesOthers: false);

        MacDebugTarget target = new(machine) { BuiltRom = built, _localTalkNetwork = localTalk };
        if (MediaLibraries.MemoryFile(args, "parameterMemory") is { } parameters)
        {
            target.KeepParameterMemory(parameters);
        }

        DateTime time = args.String("time") is { } text ? ParseTime(text) : DateTime.Now;
        machine.Bus.RealTimeClock.Seconds = unchecked((uint)(long)(time - s_epoch).TotalSeconds);
        target.SetSound(args.String("sound") ?? "speaker");

        // The 68000 powers up at a boundary, with its reset exception to take.
        machine.Step();
        target.ToBoundary();

        // Last, so that nothing after it can fail with the cable open.
        if (connects && localTalk is { } network) { target.ConnectLocalTalk(network); }
        return target;
    }

    /// <summary>
    ///  Says why a launch would find no ROM. Another fault, such as a chip of the wrong size, is still an exception.
    /// </summary>
    /// <param name="machine">
    ///  The launch's machine, <c>mac128k</c>, <c>mac512k</c>, <c>macplus</c> or <c>macse</c>.
    /// </param>
    /// <param name="args">The launch's other arguments, the <c>model</c> among them.</param>
    /// <returns>The reason, without its full stop, or null when the ROM is there.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump cannot be read.</exception>
    internal static string? MissingRoms(string machine, JsonObject args)
    {
        try
        {
            ChooseRom(args, ModelOf(machine, args.String("model")));
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    private static MacModel ModelOf(string? machine, string? model) => machine switch
    {
        DebugMachines.Mac512K => model switch
        {
            null or "" or "512k" => MacModel.Mac512K,
            "512ke" => MacModel.Mac512KEnhanced,
            _ => throw new ArgumentException($"The Macintosh 512K's model is 512k or 512ke, not {model}.")
        },
        DebugMachines.MacPlus => MacModel.MacPlus,
        DebugMachines.MacSE => model switch
        {
            null or "" => MacModel.MacSE,
            "fdhd" => MacModel.MacSEFdhd,
            "classic" => MacModel.MacClassic,
            _ => throw new ArgumentException($"The Macintosh SE's model is fdhd, classic or left out, not {model}.")
        },
        _ => MacModel.Mac128K
    };

    /// <summary>
    ///  Gets MAME's set of a model's ROM, and the names of its chips there: the high bytes' and the low bytes', or on
    ///  the Macintosh SE the whole ROM's and the Apple Desktop Bus transceiver's.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <returns>The set and the two names.</returns>
    internal static (string Set, string First, string Second) RomChips(MacModel model) => model.Id switch
    {
        DebugMachines.Mac512K when model.RomSize == MacModel.MacPlus.RomSize =>
            ("mac512ke", "342-0341-c.u6d", "342-0342-b.u8d"),
        DebugMachines.Mac512K => (model.Id, "342-0220-b.u6d", "342-0221-b.u8d"),
        DebugMachines.MacPlus => (model.Id, "342-0341-c.u6d", "342-0342-b.u8d"),
        DebugMachines.MacSE when model.IsClassic => ("macclasc", ClassicRom, "342s0440-b.bin"),
        DebugMachines.MacSE when model.HasSuperDrives => ("macsefd", "be06e171.rom", "342s0440-b.bin"),
        DebugMachines.MacSE => (model.Id, "macse.rom", "342s0440-b.bin"),
        _ => (model.Id, "342-0220-a.u6d", "342-0221-a.u8d")
    };

    private static (byte[] Rom, byte[] Transceiver, AssemblyResult? Built) ChooseRom(JsonObject args, MacModel model)
    {
        string needed = $"MAME's {RomChips(model).Set} set unzipped, in its folder or alone";
        return LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            directory =>
            {
                (byte[] rom, byte[] transceiver) = LaunchRoms.Load(() => LoadRom(directory, model), needed);
                return (rom, transceiver, default(AssemblyResult));
            },
            () =>
            {
                string? sources = args.FullPath("sdkRoms");
                AssemblyResult built = BuildRom(model, sources);
                byte[] transceiver = model.IsSE ? RomBytes(BuildTransceiver(sources)).ToArray() : [];
                return (RomBytes(built).ToArray(), transceiver, built);
            }).Roms;
    }

    /// <summary>
    ///  Runs the machine for a while, ending at an instruction boundary while the 68000 runs.
    /// </summary>
    /// <param name="seconds">The machine time to run.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * MacintoshMachine.ClocksPerSecond));
        ToBoundary();
    }

    // Runs on to the 68000's next boundary; a halted one has none, and is left where it is.
    private void ToBoundary()
    {
        while (!_machine.Processor.IsHalted && !_machine.Processor.IsInstructionBoundary) { _machine.Step(); }
        Stepper.Forget();
    }

    private static DateTime ParseTime(string time) =>
        DateTime.TryParse(time, CultureInfo.InvariantCulture, DateTimeStyles.AllowWhiteSpaces, out DateTime parsed)
            ? parsed
            : throw new ArgumentException("time must be a date and time, such as 1984-01-24T09:30:00.");

    // Loads the ROM's two chips, the high bytes' and the low bytes', from the folder or the set's, or the Macintosh
    // SE's ROM, whose dump has them in order, and its transceiver's.
    private static (byte[] Rom, byte[] Transceiver) LoadRom(string directory, MacModel model)
    {
        (string set, string first, string second) = RomChips(model);
        if (model.IsSE)
        {
            byte[] whole = Chip(directory, set, first, model.RomSize);
            return (whole, Chip(directory, set, second, AdbTransceiver.FirmwareSize));
        }

        byte[] high = Chip(directory, set, first, model.RomSize / 2);
        byte[] low = Chip(directory, set, second, model.RomSize / 2);
        byte[] rom = new byte[model.RomSize];
        for (int index = 0; index < high.Length; index++)
        {
            rom[2 * index] = high[index];
            rom[(2 * index) + 1] = low[index];
        }

        return (rom, []);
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

    // Loads the parameter RAM, which the battery keeps, from the launch's file when it exists, and keeps the file to
    // save it to.
    private void KeepParameterMemory(string path)
    {
        _parameterMemoryPath = path;
        if (!File.Exists(path)) { return; }
        Span<byte> ram = _machine.Bus.RealTimeClock.Ram;
        byte[] saved = File.ReadAllBytes(path);
        if (saved.Length != ram.Length)
        {
            string size = $"the clock chip's RAM has {ram.Length}";
            throw new ArgumentException($"The parameter memory {path} has {saved.Length} bytes; {size}.");
        }

        saved.CopyTo(ram);
        _savedParameterMemory = saved;
    }

    // Connects the launch's hard disks, a null one's place empty.
    private static void InsertHardDisks(MacBus bus, string?[] paths)
    {
        if (bus.ScsiBus is null)
        {
            throw new ArgumentException("Only the Macintosh Plus and the Macintosh SE have a SCSI port for hardDisks.");
        }

        if (paths.Length > MacBus.MostHardDisks)
        {
            throw new ArgumentException($"The SCSI port takes {MacBus.MostHardDisks} hard disks.");
        }

        bus.SetHardDiskCount(paths.Length);
        for (int i = 0; i < paths.Length; i++)
        {
            if (paths[i] is { } path) { HardDiskMedia.Insert(bus.HardDisks[i], path); }
        }
    }

    // Connects the launch's Hard Disk 20s, a null one's place empty.
    private static void InsertHd20Disks(MacintoshMachine machine, string?[] paths)
    {
        MacDrives drives = machine.Bus.Drives;
        if (paths.Length > drives.MostHardDisks)
        {
            throw new ArgumentException(drives.MostHardDisks == 0
                ? $"The {machine.Model.Name} takes no Hard Disk 20: hd20Disks is for the 512K and later."
                : $"The {machine.Model.Name}'s external drive port takes {drives.MostHardDisks} Hard Disk 20s.");
        }

        drives.SetHardDiskCount(paths.Length);
        for (int i = 0; i < paths.Length; i++)
        {
            if (paths[i] is { } path) { HardDiskMedia.Insert(drives.HardDisks[i], path); }
        }
    }

    // Puts a DiskCopy, raw or MOOF image in a drive, which saves back to its file, or a flux image, which does not. The image is read before the disk in it
    // comes out, so a file that cannot be read leaves that disk in.
    private static void InsertFloppy(MacFloppyDrive drive, string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = KryoFluxImage.ReadFile(full, out byte[] own);
        if (AppleFlux.LoadMacintosh(bytes, Path.GetExtension(full)) is { } flux)
        {
            drive.Mount(flux.Disk, full, flux.Format);
            MediaActions.Register(flux.Disk, full, codec: null, own);
            return;
        }

        if (RecordedDisk35.IsImage(bytes))
        {
            RecordedDisk35 recorded = RecordedDisk35.Load(bytes, writable: true);
            RecordedDisk35Codec tracks = new(recorded.IsMoof);
            drive.Insert(recorded, full, tracks.Format);
            MediaActions.Register(recorded, full, tracks, bytes);
            return;
        }

        (IMedium disk, DiskCopyCodec codec) = DiskCopyCodec.LoadMacintosh(bytes, Path.GetExtension(full));
        drive.Mount(disk, full, codec.Format);
        MediaActions.Register(disk, full, codec, bytes);
    }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => ((Machines.IMachine)_machine).Devices;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (MacFloppyDrive drive, "insert"):
                InsertFloppy(drive, args.String("path") ?? throw new ArgumentException("path is required."));
                break;
            case (MacFloppyDrive drive, "eject"):
                drive.Eject();
                break;
            case (MacFloppyDrive drive, "writeProtect"):
                drive.SetWriteProtected(WriteProtected(args));
                break;
            case (HardDiskSlot disk, _) when HardDiskMedia.Act(disk, action, args):
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    private static bool WriteProtected(JsonObject args) =>
        args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required.");

    // The drives by the number the media request has for each, null for one that isn't there.
    private IReadOnlyList<MacFloppyDrive?> Drives
    {
        get
        {
            MacDrives drives = _machine.Bus.Drives;
            return
            [
                drives.Internal,
                drives.HasExternal ? drives.External : null,
                drives.HasUpper ? drives.Upper : null
            ];
        }
    }

    // retro/media: inserts, ejects, saves, reverts and undoes the disk in drive 0, the internal one, 1, the external
    // one, or 2, the Macintosh SE's upper one, or the hard disk with the SCSI ID that drive gives, or the Hard Disk 20 in
    // that place.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        IReadOnlyList<IDevice?> devices = args.String("device") switch
        {
            "disk" => Drives,
            "hardDisk" => _machine.Bus.HardDisks,
            "hd20Disk" => _machine.Bus.Drives.HardDisks,
            _ => throw new ArgumentException(
                "device must be disk, hardDisk or hd20Disk; actions include insert, eject, writeProtect, save, revert "
                    + "and undo.")
        };

        int number = args.Int("drive") ?? 0;
        if (number < 0 || number >= devices.Count || devices[number] is not { } device)
        {
            throw new ArgumentException($"There is no drive {number}.");
        }

        // The host keeps a changed disk for Undo only after the machine has acted.
        void Act(string what, JsonObject with) => DeviceAction(device, what, with);
        JsonObject? answer = MediaActions.Device(device, action, args, Act);
        if (answer is null) { DeviceAction(device, action, args); }
        else if (answer.String("outcome") != "discarded") { return answer; }

        return MediaActions.WithAnswer(MediaState(), answer);
    }

    private JsonObject MediaState() => new()
    {
        ["disks"] = Drives.Index().Where(place => place.Item is not null).Select(place => new JsonObject
        {
            ["drive"] = place.Index,
            ["path"] = place.Item?.Media?.Label,
            ["mounted"] = place.Item?.Media is not null,
            ["cylinder"] = place.Item?.Head.Track,
            ["selected"] = place.Item?.Head.Selected
        }).ToJsonArray(),
        ["hardDisks"] = HardDiskMedia.State(_machine.Bus.HardDisks),
        ["hd20Disks"] = HardDiskMedia.State(_machine.Bus.Drives.HardDisks)
    };
}
