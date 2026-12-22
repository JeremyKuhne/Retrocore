// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using Retrocore.Machines.Macintosh;
using Retrocore.Media;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class MacDebugTarget
{
    // The machine's variable and its folder in the cache, as its tests use them.
    private const string RomVariable = "RETROCORE_MAC_ROMS";
    private const string RomFolder = "mac-roms/extract";

    /// <summary>
    ///  How long to run the ROM before a program loads: on both models it has tested memory, set up the system and
    ///  first looked for a disk by 2.4 seconds.
    /// </summary>
    internal const double StartupSeconds = 5;

    // The clock chip counts from the start of 1904.
    private static readonly DateTime s_epoch = new(1904, 1, 1);

    /// <summary>
    ///  Builds a Macintosh 128K or 512K, which the launch's <c>machine</c> says, from its arguments: the ROM, the
    ///  floppy disks in <c>disks</c>, for the internal drive and then the external one, which <c>externalDrive</c> or a
    ///  second entry plugs in, the clock chip's parameter RAM from the <c>parameterMemory</c> file, which keeps it
    ///  between sessions (see <see cref="SaveRecordings"/>), the clock from <c>time</c> or the host's, and the
    ///  <c>sound</c>, <c>speaker</c> (the default) or <c>off</c>.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The ROM is MAME's <c>mac128k</c> or <c>mac512k</c> set's two chips, in <c>romDirectory</c>,
    ///   <c>RETROCORE_MAC_ROMS</c> or the cache's <c>mac-roms/extract</c> folder, each in the folder or its set's. The
    ///   SDK has no source for it yet, so <c>roms</c> can't be <c>sdk</c>.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The target, stopped where the 68000's reset exception enters the ROM.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static MacDebugTarget Launch(JsonObject args)
    {
        MacModel model = args.String("machine") == DebugMachines.Mac512K ? MacModel.Mac512K : MacModel.Mac128K;
        MacintoshMachine machine = new(model, ChooseRom(args, model));

        string?[] disks = args.ImagePaths("disks", "System.dc42");
        if (disks.Length > 2) { throw new ArgumentException($"The {model.Name} has two floppy drives."); }
        if (disks is [_, not null] && args.Bool("externalDrive") == false)
        {
            throw new ArgumentException("The second disk goes in the external drive: leave externalDrive out or true.");
        }

        MacDrives drives = machine.Bus.Drives;

        // A second entry left empty plugs the drive in too: its image may be gone, and the journal has its disk to put
        // back (OffMachine.WithoutGoneImages).
        drives.HasExternal = args.Bool("externalDrive") ?? disks.Length == 2;
        if (disks is [{ } first, ..]) { InsertFloppy(drives.Internal, first); }
        if (disks is [_, { } second]) { InsertFloppy(drives.External, second); }

        MacDebugTarget target = new(machine);
        if (args.FullPath("parameterMemory") is { } parameters) { target.KeepParameterMemory(parameters); }
        DateTime time = args.String("time") is { } text ? ParseTime(text) : DateTime.Now;
        machine.Bus.RealTimeClock.Seconds = unchecked((uint)(long)(time - s_epoch).TotalSeconds);
        target.SetSound(args.String("sound") ?? "speaker");

        // The 68000 powers up at a boundary, with its reset exception to take.
        machine.Step();
        target.ToBoundary();
        return target;
    }

    /// <summary>
    ///  Says why a launch would find no ROM. Another fault, such as a chip of the wrong size, is still an exception.
    /// </summary>
    /// <param name="machine">The launch's machine, <c>mac128k</c> or <c>mac512k</c>.</param>
    /// <param name="args">The launch's other arguments.</param>
    /// <returns>The reason, without its full stop, or null when the ROM is there.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump cannot be read.</exception>
    internal static string? MissingRoms(string machine, JsonObject args)
    {
        try
        {
            ChooseRom(args, machine == DebugMachines.Mac512K ? MacModel.Mac512K : MacModel.Mac128K);
            return null;
        }
        catch (MissingRomsException exception)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    private static byte[] ChooseRom(JsonObject args, MacModel model)
    {
        string needed = $"MAME's {model.Id} set unzipped, in its folder or alone";
        return LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            directory => LaunchRoms.Load(() => LoadRom(directory, model), needed),
            () => throw new MissingRomsException(
                $"The {model.Name} needs its ROM, which the SDK can't build yet: set romDirectory or {RomVariable} to "
                    + $"{needed}.")).Roms;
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

    // Loads the ROM's two chips, the high bytes' and the low bytes', from the folder or the set's.
    private static byte[] LoadRom(string directory, MacModel model)
    {
        string revision = model == MacModel.Mac128K ? "a" : "b";
        byte[] high = Chip(directory, model, $"342-0220-{revision}.u6d");
        byte[] low = Chip(directory, model, $"342-0221-{revision}.u8d");
        byte[] rom = new byte[model.RomSize];
        for (int index = 0; index < high.Length; index++)
        {
            rom[2 * index] = high[index];
            rom[(2 * index) + 1] = low[index];
        }

        return rom;
    }

    private static byte[] Chip(string directory, MacModel model, string name)
    {
        string path = Trs80Model3DebugTarget.Find(directory, [model.Id], name)
            ?? throw new FileNotFoundException($"{name} is missing.", Path.Join(directory, name));

        byte[] chip = File.ReadAllBytes(path);
        return chip.Length == model.RomSize / 2
            ? chip
            : throw new InvalidDataException($"{name} has {chip.Length} bytes, not {model.RomSize / 2}.");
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

    // Puts a DiskCopy image in a drive, which saves back to its file. The image is read before the disk in the drive
    // comes out, so a file that cannot be read leaves it in.
    private static void InsertFloppy(MacFloppyDrive drive, string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        (DiskCopyImage disk, DiskCopyCodec codec) = DiskCopyCodec.Load(bytes, Path.GetExtension(full));
        drive.Insert(disk, full, codec.Format);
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
                bool? isProtected = args.Bool("writeProtected");
                drive.SetWriteProtected(isProtected ?? throw new ArgumentException("writeProtected is required."));
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    private IReadOnlyList<MacFloppyDrive> Drives => _machine.Bus.Drives.HasExternal
        ? [_machine.Bus.Drives.Internal, _machine.Bus.Drives.External]
        : [_machine.Bus.Drives.Internal];

    // retro/media: inserts, ejects, saves, reverts and undoes the disk in drive 0, the internal one, or 1.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        if (args.String("device") != "disk")
        {
            throw new ArgumentException(
                "device must be disk; actions include insert, eject, writeProtect, save, revert and undo.");
        }

        int number = args.Int("drive") ?? 0;
        if (number < 0 || number >= Drives.Count) { throw new ArgumentException($"There is no drive {number}."); }

        // The host keeps a changed disk for Undo only after the machine has acted.
        IDevice device = Drives[number];
        void Act(string what, JsonObject with) => DeviceAction(device, what, with);
        JsonObject? answer = MediaActions.Device(device, action, args, Act);
        if (answer is null) { DeviceAction(device, action, args); }
        else if (answer.String("outcome") != "discarded") { return answer; }

        return MediaActions.WithAnswer(MediaState(), answer);
    }

    private JsonObject MediaState() => new()
    {
        ["disks"] = Drives.Select((drive, number) => new JsonObject
        {
            ["drive"] = number,
            ["path"] = drive.Media?.Label,
            ["mounted"] = drive.Disk is not null,
            ["cylinder"] = drive.Head.Track,
            ["selected"] = drive.Head.Selected
        }).ToJsonArray()
    };
}
