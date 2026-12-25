// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Machines.Chips.ProFile;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Lisa;
using Retrocore.Media;
using Retrocore.Media.Floppy;
using System.Globalization;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class LisaDebugTarget
{
    // MAME's file for each chip, and the sets they are in: the boot ROM's two chips (high bytes, then low bytes), the
    // video state PROM, the COPs' firmware, the floppy disk controller's ROM and its disk state machine PROM.
    private const string BootHigh = "341-0175-h";
    private const string BootLow = "341-0176-h";
    private const string VideoProm = "341-0229-a.rom";
    private const string CopRom = "341-0064a.u9f";
    private const string FloppyRom = "341-0290-b";
    private const string FloppyStateProm = "341-0172-a";

    // Sun Remarketing's floppy disk controller ROM for its 800K upgrade, which MAME has no set for.
    private const string SunFloppyRom = "341-8003-b";

    // Where the floppy disk controller's ROM is in its 6504's space.
    private const int FloppyRomOrigin = 0x1000;
    private static readonly string[] s_folders = ["lisa2", "lisa2fdc", "lisavideo", "sun800k"];

    // The machine's variable and its folder in the cache, as its tests use them.
    private const string RomVariable = "RETROCORE_LISA_ROMS";
    private const string RomFolder = "lisa-roms/extract";

    private const string RomsNeeded = "MAME's lisa2, lisa2fdc and lisavideo sets unzipped, in its folders or together";

    // How long the launch waits for the COP to turn the power on, which takes about 75 ms with Apple's firmware.
    private const double PowerOnSeconds = 1;

    /// <summary>
    ///  Builds a Lisa 2 from a launch's arguments: its ROMs, the floppy disk in <c>disks</c>, the ProFile image in
    ///  <c>profile</c> (or a blank one of <c>profileSize</c>, see <see cref="ProFileBlocks"/>: in memory without
    ///  <c>profile</c>, or written to <c>profile</c>'s file when it isn't there yet, unless the build only looks) and
    ///  the disk controller's RAM from the <c>parameterMemory</c> file, which keeps it between
    ///  sessions (see <see cref="SaveRecordings"/>) and the <c>sound</c>, <c>speaker</c> (the default) or
    ///  <c>off</c>, then runs it until the 68000 takes its reset exception and sets the COP's clock to the launch's
    ///  <c>time</c> or the host's. <c>floppyDrive</c> is <c>400K</c>, the Lisa 2's drive (the default), or
    ///  <c>800K</c>, Sun Remarketing's double-sided drive with its floppy disk controller ROM, 341-8003-B, which
    ///  MacWorks Plus reads 800K Macintosh disks with.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>roms</c> chooses the ROMs as <see cref="LaunchRoms"/> says: the dumps, MAME's and Sun's, in
    ///   <c>romDirectory</c>, <c>RETROCORE_LISA_ROMS</c> or the cache's <c>lisa-roms/extract</c> folder, each chip in
    ///   the folder or its <c>lisa2</c>, <c>lisa2fdc</c> or <c>lisavideo</c> folder, and Sun's ROM in the folder or
    ///   its <c>sun800k</c> folder; or every chip built from the SDK's sources, in <c>sdkRoms</c> or the host's SDK
    ///   (<see cref="SourceFolder"/>). The SDK's source of the boot ROM maps the dump's code
    ///   (<see cref="AddSdkModules"/>).
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="writesMedia">
    ///  Whether the build may write a blank ProFile's new image: false for an off machine's, which only looks, and
    ///  has the blank in memory instead.
    /// </param>
    /// <returns>The target, stopped where the reset exception enters the boot ROM.</returns>
    /// <exception cref="ArgumentException">An argument is wrong or a dump is missing.</exception>
    internal static LisaDebugTarget Launch(JsonObject args, bool writesMedia = true)
    {
        bool doubleSided = (args.String("floppyDrive") ?? "400K") switch
        {
            "400K" => false,
            "800K" => true,
            string other => throw new ArgumentException($"floppyDrive is 400K or 800K, not {other}.")
        };

        string needed = doubleSided ? $"{RomsNeeded}, and Sun Remarketing's {SunFloppyRom}" : RomsNeeded;
        string sources = SourceFolder(args.FullPath("sdkRoms"));
        (LisaMachine machine, string? dumps) = LaunchRoms.Choose(
            args,
            RomVariable,
            RomFolder,
            directory => LaunchRoms.Load(() => Build(directory, doubleSided), needed),
            () => BuildFromSources(sources, doubleSided));

        bool ready = (args.String("serialLines") ?? "ready") switch
        {
            "ready" => true,
            "none" => false,
            string other => throw new ArgumentException($"serialLines is ready or none, not {other}.")
        };

        machine.Bus.SerialA.FarEndReady = ready;
        machine.Bus.SerialB.FarEndReady = ready;
        LisaDebugTarget target = new(machine) { BuiltRoms = dumps is null };
        string?[] disks = args.ImagePaths("disks", "LisaOS.image");
        if (disks.Length > 1) { throw new ArgumentException("The Lisa 2 has one floppy drive."); }
        if (disks.Length == 1 && disks[0] is { } disk)
        {
            InsertFloppy(machine.Bus.Floppy.Drive, Path.GetFullPath(disk));
        }

        ProFileDrive proFile = machine.Bus.ProFile.Drive;
        string? profile = args.FullPath("profile");
        int? blank = profile is null || !File.Exists(profile) ? ProFileBlocks(args.String("profileSize")) : null;
        string? profileToCreate = null;
        if (profile is not null && blank is { } size && !File.Exists(profile))
        {
            if (writesMedia)
            {
                WriteProFile(proFile, profile, BlankProFile(size), mounted: false);
                profile = null;
            }
            else
            {
                profileToCreate = profile;
                profile = null;
            }
        }

        if (profile is not null)
        {
            InsertProFile(proFile, profile);
        }
        else if (blank is { } blocks && proFile.Image is null)
        {
            TaggedBlockDevice medium = BlankProFile(blocks);
            proFile.Insert(medium, "blank", "IMAGE");
            if (profileToCreate is not null)
            {
                target._pendingProfileCreation = (profileToCreate, medium);
            }
        }

        bool loaded = args.FullPath("parameterMemory") is { } parameters && target.KeepParameterMemory(parameters);
        DateTime time = args.String("time") is { } text ? ParseTime(text) : DateTime.Now;
        target.SetSound(args.String("sound") ?? "speaker");
        target.PowerOn();
        SetClock(machine, time);

        // A checkpoint writes a loaded file once the RAM differs from what it is as the 68000 starts, past the 6504's
        // own start-up; a new file is written at the first checkpoint, or as the session ends.
        if (loaded) { target._parameterMemory?.MarkSaved(machine.Bus.Floppy.Ram); }
        return target;
    }

    // Sets the COP's clock to a time, once the power is on. The clock keeps the year as a nibble, years from 1980, so
    // the year moves by twelve years at a time into 1983-1994, which keeps its leap years (but for centuries); the
    // Office System warns of a clock before 1983.
    private static void SetClock(LisaMachine machine, DateTime time)
    {
        int year = 1983 + ((((time.Year - 1983) % 12) + 12) % 12);
        int tenths = time.Millisecond / 100;
        machine.Bus.Cops.SetClock(year - 1980, time.DayOfYear, time.Hour, time.Minute, time.Second, tenths);
    }

    private static DateTime ParseTime(string time) =>
        DateTime.TryParse(time, CultureInfo.InvariantCulture, DateTimeStyles.AllowWhiteSpaces, out DateTime parsed)
            ? parsed
            : throw new ArgumentException("time must be a date and time, such as 2026-12-15T09:30:00.");

    // Loads the floppy disk controller's RAM, which the battery keeps, from the launch's file when it exists, and
    // keeps the file to save it to. Returns whether the file was loaded.
    private bool KeepParameterMemory(string path)
    {
        _parameterMemory = new(path);
        return _parameterMemory.Load(_machine.Bus.Floppy.Ram, "parameter memory", "the disk controller's RAM");
    }

    /// <summary>
    ///  Runs the machine for a while, ending at an instruction boundary while the 68000 runs.
    /// </summary>
    /// <param name="seconds">The machine time to run.</param>
    internal void Boot(double seconds)
    {
        _machine.Run((ulong)(seconds * LisaMachine.ClocksPerSecond));
        ToBoundary();
    }

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => ((Machines.IMachine)_machine).Devices;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        string? path = args.String("path");
        switch (device, action)
        {
            case (LisaSonyDrive drive, "insert"):
                InsertFloppy(drive, Path.GetFullPath(path ?? throw new ArgumentException("path is required.")));
                break;
            case (LisaSonyDrive drive, "eject"):
                drive.Eject();
                break;
            case (LisaSonyDrive drive, "writeProtect"):
                drive.SetWriteProtected(WriteProtected(args));
                break;
            case (ProFileDrive drive, "insert"):
                InsertProFile(drive, Path.GetFullPath(path ?? throw new ArgumentException("path is required.")));
                break;
            case (ProFileDrive drive, "eject"):
                drive.Eject();
                break;
            case (ProFileDrive drive, "writeProtect"):
                drive.SetWriteProtected(WriteProtected(args));
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // Loads the chips from a folder of MAME's sets: the boot ROM's two chips interleaved, high byte first. The 800K
    // drive comes with Sun's floppy disk controller ROM in place of the Lisa 2's.
    private static LisaMachine Build(string directory, bool doubleSided)
    {
        byte[] high = Chip(directory, BootHigh);
        byte[] low = Chip(directory, BootLow);
        if (high.Length != LisaBus.BootRomSize / 2 || low.Length != LisaBus.BootRomSize / 2)
        {
            throw new ArgumentException(
                $"{BootHigh} and {BootLow} are each {LisaBus.BootRomSize / 2} bytes.",
                nameof(directory));
        }

        byte[] boot = new byte[LisaBus.BootRomSize];
        for (int index = 0; index < high.Length; index++)
        {
            boot[2 * index] = high[index];
            boot[(2 * index) + 1] = low[index];
        }

        LisaMachine machine = new(
            boot,
            Chip(directory, VideoProm),
            Chip(directory, CopRom),
            Chip(directory, doubleSided ? SunFloppyRom : FloppyRom),
            Chip(directory, FloppyStateProm));

        machine.Bus.Floppy.Drive.IsDoubleSided = doubleSided;
        return machine;
    }

    // Builds every chip from the SDK's sources in a folder. The 800K drive comes with Sun's floppy disk controller ROM.
    private static LisaMachine BuildFromSources(string folder, bool doubleSided)
    {
        LisaMachine machine = new(
            Assemble(folder, "BootRom.asm", BootRomOrigin, LisaBus.BootRomSize),
            Assemble(folder, "VideoStateProm.asm", 0, LisaVideo.StatePromSize),
            Assemble(folder, "CopRom.asm", 0, LisaCops.RomSize),
            Assemble(
                folder,
                doubleSided ? "SunFloppyRom.asm" : "FloppyRom.asm",
                FloppyRomOrigin,
                LisaFloppyController.RomSize),
            Assemble(folder, "FloppyStateProm.asm", 0, LisaFloppyController.StatePromSize));

        machine.Bus.Floppy.Drive.IsDoubleSided = doubleSided;
        return machine;
    }

    // A chip built from its source in the folder.
    private static byte[] Assemble(string folder, string file, int origin, int size)
    {
        string path = Path.Join(folder, file);
        if (!File.Exists(path))
        {
            throw new ArgumentException($"The Lisa's SDK source {file} is missing from {folder}: set sdkRoms or roms.");
        }

        AssemblyResult result = AssembleChip(path, origin, size);
        return result.Success
            ? result.Sections[0].Bytes.ToArray()
            : throw new ArgumentException(
                $"The Lisa's SDK source {file} does not assemble: {result.Diagnostics[0].Message}");
    }

    // A chip's dump, in the folder or one of its sets' folders.
    private static byte[] Chip(string directory, string name)
    {
        string path = Trs80Model3DebugTarget.Find(directory, s_folders, name)
            ?? throw new FileNotFoundException($"{name} is missing.", Path.Join(directory, name));

        return File.ReadAllBytes(path);
    }

    // Puts a DiskCopy image in the floppy drive, which saves back to its file, or a flux image's sectors, which do not. The
    // image is read before the disk in the drive comes out, so a file that cannot be read leaves it in.
    private static void InsertFloppy(LisaSonyDrive drive, string path)
    {
        byte[] bytes = KryoFluxImage.ReadFile(path, out byte[] own);
        if (AppleFlux.LoadDisk35(bytes, Path.GetExtension(path)) is { } flux)
        {
            RecordedSectors35 sectors = RecordedSectors35.Read(flux.Disk);
            if (sectors.Unread() is [string lost, ..])
            {
                throw new InvalidDataException($"Not all of the disk reads from the {flux.Format} image. {lost}");
            }

            DiskCopyImage read = sectors.ToDiskCopy();
            read.IsWriteProtected = flux.Disk.IsWriteProtected;
            drive.Insert(read, path, flux.Format);
            MediaActions.Register(read, path, codec: null, own);
            return;
        }

        (DiskCopyImage disk, DiskCopyCodec codec) = DiskCopyCodec.Load(bytes, Path.GetExtension(path));
        drive.Insert(disk, path, codec.Format);
        MediaActions.Register(disk, path, codec, bytes);
    }

    // Puts a ProFile image, raw or DiskCopy by what it holds, on the parallel port; it saves back as it was.
    private static void InsertProFile(ProFileDrive drive, string path)
    {
        byte[] bytes = File.ReadAllBytes(path);
        (TaggedBlockDevice blocks, ProFileImageCodec codec) = ProFileImageCodec.Load(bytes);
        drive.Insert(blocks, path, codec.Format);
        MediaActions.Register(blocks, path, codec, bytes);
    }

    /// <summary>
    ///  Gets the blocks of the blank ProFile a launch's <c>profileSize</c> asks for: <c>none</c> (the default) for no
    ///  blank drive, or a whole number of megabytes, such as <c>5MB</c>, <c>10MB</c>, <c>16MB</c> or <c>32MB</c>, up to
    ///  <see cref="ProFileDrive.MostBlankMegabytes"/>, as <see cref="ProFileDrive.BlocksOf"/> gives them.
    /// </summary>
    /// <param name="size">The launch's <c>profileSize</c>, or null.</param>
    /// <returns>The blocks, whole groups of 16 so that a DiskCopy image holds them, or null for none.</returns>
    /// <exception cref="ArgumentException">The size is none of these.</exception>
    internal static int? ProFileBlocks(string? size)
    {
        if (size is null or "none") { return null; }
        if (size.EndsWith("MB", StringComparison.OrdinalIgnoreCase)
            && int.TryParse(size.AsSpan(0, size.Length - 2), NumberStyles.None, CultureInfo.InvariantCulture, out int megabytes)
            && megabytes is > 0 and <= ProFileDrive.MostBlankMegabytes)
        {
            return ProFileDrive.BlocksOf(megabytes);
        }

        throw new ArgumentException(
            $"profileSize is none, 5MB, 10MB or another whole number of megabytes up to {ProFileDrive.MostBlankMegabytes}MB, not {size}.");
    }

    // A blank ProFile's blocks, its data and tags all zeros, as a drive fresh from the factory's format.
    private static TaggedBlockDevice BlankProFile(int blocks) =>
        new(new byte[blocks * ProFileImage.BlockSize], new byte[blocks * ProFileImage.TagSize], ProFileImage.TagSize);

    // Writes a blank ProFile's image where a launch's profile names a file that isn't there yet, raw for a .image and
    // DiskCopy for a .dc42, never over a file.
    private static void WriteProFile(ProFileDrive drive, string path, TaggedBlockDevice medium, bool mounted)
    {
        ProFileImageCodec codec = ProFileImageCodec.For(Path.GetExtension(path))
            ?? throw new ArgumentException($"profile {Path.GetFileName(path)} is not there to read; a new ProFile is a .image or a .dc42.");

        if (MediaLibraries.WritesIntoReadOnly(path))
        {
            throw new ArgumentException($"profile {path} is in a read-only library, into which no new ProFile is written.");
        }

        byte[] image = codec.IsDiskCopy
            ? ProFileImage.ToDiskCopyImage(medium, codec.Name)
            : ProFileImage.ToRawImage(medium);

        ImageWrite written = ImageWriter.Write(path, image, expected: null);
        if (written.Outcome == "conflict")
        {
            throw new IOException($"{Path.GetFileName(path)} already exists; the new ProFile was not written.");
        }

        if (written.Outcome != "written")
        {
            throw new UnauthorizedAccessException($"{Path.GetFileName(path)} could not be written: {written.Reason}.");
        }

        if (mounted) { drive.Saved(path, codec.Format); }
        else { drive.Insert(medium, path, codec.Format); }
        MediaActions.Register(medium, path, codec, image);
    }

    /// <summary>
    ///  Creates the missing ProFile image after the saved machine's media have had the chance to replace the launch's
    ///  blank disk.
    /// </summary>
    internal void CreateMissingProfileImage()
    {
        if (_pendingProfileCreation is not { } pending) { return; }
        ProFileDrive drive = Machine.Bus.ProFile.Drive;
        if (ReferenceEquals(drive.Image, pending.Medium))
        {
            WriteProFile(drive, pending.Path, pending.Medium, mounted: true);
        }

        _pendingProfileCreation = null;
    }

    private static bool WriteProtected(JsonObject args) =>
        args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required.");

    // Runs from power-up until the 68000 has taken its reset exception, at the boot ROM's entry.
    private void PowerOn()
    {
        ulong end = (ulong)(PowerOnSeconds * LisaMachine.ClocksPerSecond);
        do
        {
            _machine.Step();
        }
        while ((!_machine.IsRunning || !_machine.Processor.IsInstructionBoundary) && _machine.Clock < end);

        if (!_machine.IsRunning)
        {
            throw new InvalidOperationException(
                $"The Lisa's COP did not turn the power on within {PowerOnSeconds} second; is {CopRom} its firmware?");
        }

        Stepper.Forget();
    }

    // Runs on to the 68000's next boundary, as a run of whole clocks may end inside an instruction; a 68000 that is not
    // running, with the power off or after a double bus fault, or stopped, is left where it is.
    private void ToBoundary()
    {
        while (_machine.IsRunning && !_machine.Processor.IsInstructionBoundary) { _machine.Step(); }
        Stepper.Forget();
    }

    // retro/media: inserts, ejects, saves, reverts and undoes the floppy disk and the ProFile's image.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        IDevice device = args.String("device") switch
        {
            "disk" => _machine.Bus.Floppy.Drive,
            "profile" => _machine.Bus.ProFile.Drive,
            _ => throw new ArgumentException("device must be disk or profile; actions include insert, eject, writeProtect, save, revert and undo.")
        };

        // The host keeps a changed disk for Undo only after the machine has acted.
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => DeviceAction(device, what, with));
        if (answer is null) { DeviceAction(device, action, args); }
        else if (answer.String("outcome") != "discarded") { return answer; }

        return MediaActions.WithAnswer(MediaState(), answer);
    }

    private JsonObject MediaState() => new JsonObject
    {
        ["disks"] = new JsonArray(
            new JsonObject
            {
                ["drive"] = 0,
                ["path"] = _machine.Bus.Floppy.Drive.Media?.Label,
                ["mounted"] = _machine.Bus.Floppy.Drive.Disk is not null,
                ["cylinder"] = _machine.Bus.Floppy.Drive.Track,
                ["selected"] = _machine.Bus.Floppy.Drive.IsMotorOn
            }),
        ["profile"] = new JsonObject
        {
            ["path"] = _machine.Bus.ProFile.Drive.Media?.Label,
            ["mounted"] = _machine.Bus.ProFile.Drive.Connected
        }
    };
}
