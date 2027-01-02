// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Devices;
using Retrocore.Media;
using Retrocore.Media.Commodore;
using Retrocore.Media.Floppy;
using Retrocore.Media.Trs80;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class Vic20DebugTarget
{
    /// <summary>
    ///  The first serial-bus device number a drive can take.
    /// </summary>
    internal const int FirstDiskAddress = 8;

    /// <summary>
    ///  The last serial-bus device number a drive can take.
    /// </summary>
    internal const int LastDiskAddress = 11;

    /// <summary>
    ///  The drive models, in the order Add Card lists them.
    /// </summary>
    internal static readonly string[] DiskModels = ["1541", "1540"];

    // The chips each drive loads, all of which a folder must hold: a set missing one falls through to the next folder.
    private static readonly string[] s_1541Files = ["325302-01.uab4", "901229-06 aa.uab5"];
    private static readonly string[] s_1540Files = ["325302-01.uab4", "325303-01.uab5"];

    /// <summary>
    ///  Gets or sets the drives' ROMs by model, <c>1541</c> and <c>1540</c>, for drives added while the machine runs:
    ///  MAME's sets the launch found, and the SDK's builds once a drive has needed one.
    /// </summary>
    internal Dictionary<string, Cbm1541Roms> DiskRoms { get; set; } = [];

    /// <summary>
    ///  Gets or sets the directory of the drives' DOS source the drives run from when MAME's sets are missing, or null
    ///  for the copy beside the host.
    /// </summary>
    internal string? SdkDosDirectory { get; set; }

    /// <summary>
    ///  Loads the drives' ROMs from MAME's sets: the 1541's <c>c1541</c> in a directory, its <c>c1541</c>,
    ///  <c>vic20</c> or <c>vic20p</c> folder, or a <c>c1541</c> folder beside it; the 1540's <c>c1540</c> likewise,
    ///  in the directory, its <c>c1540</c> folder or one beside it.
    /// </summary>
    /// <param name="directory">The directory, or null.</param>
    /// <returns>The ROMs found, by model.</returns>
    internal static Dictionary<string, Cbm1541Roms> LoadDiskRoms(string? directory)
    {
        Dictionary<string, Cbm1541Roms> roms = [];
        if (string.IsNullOrWhiteSpace(directory)) { return roms; }
        string full = Path.GetFullPath(directory);
        string parent = Path.GetDirectoryName(full) ?? full;
        foreach (string folder in (string[])[Path.Join(full, "c1541"), full, Path.Join(full, "vic20"), Path.Join(full, "vic20p"), Path.Join(parent, "c1541")])
        {
            if (HasAll(folder, s_1541Files))
            {
                roms["1541"] = Cbm1541Roms.Load1541FromDirectory(folder);
                break;
            }
        }

        foreach (string folder in (string[])[Path.Join(full, "c1540"), full, Path.Join(parent, "c1540")])
        {
            if (HasAll(folder, s_1540Files))
            {
                roms["1540"] = Cbm1541Roms.Load1540FromDirectory(folder);
                break;
            }
        }

        return roms;

        static bool HasAll(string folder, string[] files) => files.All(file => File.Exists(Path.Join(folder, file)));
    }

    /// <summary>
    ///  Connects the launch's drives and puts its disks in them.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   <c>diskUnits</c> lists the drives' device numbers, 8-11, and <c>diskModel</c> says what they are, 1541 (the
    ///   default) or 1540; <c>disks</c> lists images (<c>.d64</c>, <c>.g64</c>, <c>.nib</c>, <c>.nbz</c> or flux) for those drives in
    ///   <c>diskUnits</c>' order, a null leaving a drive empty. Disks without units connect as many drives, from 8,
    ///   as they need. With neither, no drive is connected, as a VIC-20 came without one. The ROMs come from
    ///   the ROM library when the VIC-20's do and there is no <c>driveRomDirectory</c>. Otherwise they are MAME's
    ///   <c>c1541</c> (901229-06) or <c>c1540</c> set, in <c>driveRomDirectory</c>, else the folder the VIC-20's dumps
    ///   are looked for in (<see cref="LaunchRoms.Folders"/>), whichever ROMs it runs; without it, the SDK's build of the same chips from <c>Serial/Dos1541.asm</c>.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="folders">The folders the VIC-20's dumps are looked for in.</param>
    /// <exception cref="ArgumentException">A number, model or path is invalid.</exception>
    /// <exception cref="IOException">MAME's set is missing and the SDK's DOS source cannot be read.</exception>
    /// <exception cref="InvalidDataException">MAME's set is missing and the SDK's DOS source has errors.</exception>
    /// <exception cref="UnauthorizedAccessException">
    ///  MAME's set is missing and the SDK's DOS source cannot be read.
    /// </exception>
    internal void LaunchDisks(JsonObject args, List<string> folders)
    {
        if (_library is not { HasDrives: true }) { FindDumps(args, folders); }

        string model = args.String("diskModel") ?? "1541";
        if (!DiskModels.Contains(model)) { throw new ArgumentException("diskModel is 1541 or 1540."); }

        string?[] disks = args.ImagePaths("disks", "game.d64");
        List<int> units = DiskUnits(args, disks.Length);
        List<ISerialDrive> added = [.. units.Select(address => AddDisk(model, address))];
        for (int index = 0; index < disks.Length; index++)
        {
            if (disks[index] is { } path) { Insert(added[index].Drive, path); }
        }
    }

    // Finds the drives' dumps, for a launch that names its ROMs the old way.
    private void FindDumps(JsonObject args, List<string> folders)
    {
        DiskRoms = LoadDiskRoms(args.String("driveRomDirectory"));
        foreach (string folder in folders)
        {
            bool named = LaunchRoms.IsNamed(args, "RETROCORE_VIC20_ROMS", folder);
            foreach ((string found, Cbm1541Roms roms) in LaunchRoms.LoadFrom(folder, named, LoadDiskRoms) ?? [])
            {
                DiskRoms.TryAdd(found, roms);
            }
        }
    }

    // Connects a drive of a model.
    private ISerialDrive AddDisk(string model, int address) => _library is { HasDrives: true } library
        ? AddLibraryDisk(library, model, address)
        : _machine.AddDisk(RomsFor(model), address);

    /// <summary>
    ///  Reads a launch's <c>diskUnits</c>, the serial bus's device numbers its drives take, 8-11: as many drives as
    ///  <c>disks</c> names images, from 8, when it lists none.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="disks">How many images <c>disks</c> lists.</param>
    /// <returns>The device numbers.</returns>
    /// <exception cref="ArgumentException">A number is invalid, or there are more images than drives.</exception>
    internal static List<int> DiskUnits(JsonObject args, int disks)
    {
        List<int> units = [];

        // Anything but a list of numbers is a mistake, not a request for the default units.
        if (args["diskUnits"] is { } listed && listed is not JsonArray && listed.GetValueKind() != JsonValueKind.Null)
        {
            throw new ArgumentException("diskUnits must be a list of device numbers, 8 to 11, such as [8].");
        }

        if (args.Array("diskUnits") is { } numbers)
        {
            foreach (JsonNode? number in numbers)
            {
                int address = number is JsonValue value && value.TryGetValue(out int whole)
                    ? whole
                    : throw new ArgumentException("diskUnits holds device numbers, 8 to 11.");

                if (address is < FirstDiskAddress or > LastDiskAddress || units.Contains(address))
                {
                    throw new ArgumentException("diskUnits holds different device numbers, 8 to 11.");
                }

                units.Add(address);
            }
        }
        else
        {
            for (int unit = 0; unit < disks; unit++) { units.Add(FirstDiskAddress + unit); }
        }

        if (disks > units.Count)
        {
            throw new ArgumentException($"disks names {disks} images for {units.Count} drives.");
        }

        return units;
    }

    // A model's ROMs: MAME's set when the launch found it, else the SDK's build of the DOS (901229-06 for a 1541,
    // 325303-01 for a 1540), assembled the first time a drive needs it.
    private Cbm1541Roms RomsFor(string model)
    {
        if (!DiskRoms.TryGetValue(model, out Cbm1541Roms? roms))
        {
            roms = Cbm1541SdkModules.BuildRoms(model, directory: SdkDosDirectory);
            DiskRoms[model] = roms;
        }

        return roms;
    }

    // A row for each device number a drive can take: the drive, or a free number.
    private IEnumerable<HardwareRow> DiskRows()
    {
        for (int address = FirstDiskAddress; address <= LastDiskAddress; address++)
        {
            string id = $"serial{address}";
            string name = $"Device {address}";
            if (_machine.Disks.FirstOrDefault(unit => unit.Address == address) is { } unit)
            {
                yield return new(
                    id,
                    name,
                    $"{unit.Model} disk drive",
                    $"A {unit.Model} on the serial bus as device {address}, its DOS on its own 6502.",
                    [unit.Drive.Id],
                    ["removeCard"]);
            }
            else
            {
                yield return new(
                    id,
                    name,
                    "empty",
                    $"Free: Add Card connects a {string.Join(" or ", DiskModels)} as device {address}.",
                    Actions: ["addCard"]);
            }
        }
    }

    /// <inheritdoc cref="IDeviceService.HardwareAction"/>
    public override void HardwareAction(string id, string action, JsonObject args)
    {
        int address = id.StartsWith("serial", StringComparison.Ordinal) && int.TryParse(id.AsSpan(6), out int number)
            ? number
            : -1;

        bool present = _machine.Disks.Any(unit => unit.Address == address);
        switch (action)
        {
            case "add1541" or "add1540" when address is >= FirstDiskAddress and <= LastDiskAddress && !present:
                AddDisk(action[3..], address);
                break;
            case "removeCard" when present:
                _machine.RemoveDisk(address);
                break;
            default:
                throw new ArgumentException($"The {id} hardware does not support {action}.");
        }
    }

    /// <inheritdoc cref="IDeviceService.Cards"/>
    public override JsonObject? Cards()
    {
        JsonObject cards = [];
        for (int address = FirstDiskAddress; address <= LastDiskAddress; address++)
        {
            cards[$"{address}"] = _machine.Disks.FirstOrDefault(unit => unit.Address == address)?.Model ?? "empty";
        }

        return cards;
    }

    /// <inheritdoc cref="IDeviceService.RestoreCards"/>
    public override IEnumerable<string> RestoreCards(JsonObject cards)
    {
        List<string> problems = [];
        foreach ((string key, JsonNode? node) in cards)
        {
            string? card = node?.GetValueKind() == JsonValueKind.String ? node.GetValue<string>() : null;
            bool known = card == "empty" || (card is not null && DiskModels.Contains(card));
            if (!int.TryParse(key, out int address) || address is < FirstDiskAddress or > LastDiskAddress || !known)
            {
                problems.Add($"Device {key} cannot take the saved '{node}'.");
                continue;
            }

            Cbm1541? present = _machine.Disks.FirstOrDefault(unit => unit.Address == address);
            if (present is not null && present.Model != card)
            {
                _machine.RemoveDisk(address);
                present = null;
            }

            if (card is null or "empty" || present is not null) { continue; }
            try
            {
                if (_library is not { } library) { AddDisk(card, address); }
                else if (library.Restore(address, () => AddDisk(card, address)) is { } missing)
                {
                    problems.Add(missing);
                }
            }
            catch (Exception exception) when (LaunchRoms.IsUnreadable(exception))
            {
                problems.Add($"Device {address}'s {card} has no ROMs: {exception.Message}");
            }
        }

        return problems;
    }

    /// <summary>
    ///  Puts a disk in a serial-bus drive, a G64 or D64 image (a D81 in a 1581), which saves back to its file, or a NIB or
    ///  NBZ or flux captures, which save only as another; or in a 1571 an MFM disk's image, such as a CP/M disk of another
    ///  machine's. The image is read before the disk in the drive comes out, so a file that cannot be read leaves it in.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="path">The image's path.</param>
    internal static void Insert(IDiskDrive drive, string path)
    {
        if (drive is FloppyDrive floppy)
        {
            FloppyMedia.Insert(floppy, path, FloppyFamily.Commodore1581);
            return;
        }

        if (drive is not CommodoreFloppyDrive gcr)
        {
            throw new ArgumentException($"{drive.Info.Name} takes no disk image.");
        }

        string full = Path.GetFullPath(path);
        byte[] bytes = KryoFluxImage.ReadFile(full, out byte[] own);
        string extension = Path.GetExtension(full);
        if (gcr.TakesFloppies && FloppyMedia.Read1571(bytes, extension) is { } mfm)
        {
            InsertFloppy(mfm);
            return;
        }

        CommodoreDisk disk;
        CommodoreDiskCodec? codec;
        string format;
        try
        {
            (disk, codec, format) = CommodoreDiskCodec.LoadAny(bytes);
        }
        catch (InvalidDataException) when (gcr.TakesFloppies)
        {
            // A flux capture with no Commodore sectors can be of an MFM disk.
            if (FluxImage.Read(bytes, extension) is not { Disk.Cylinders: > 0 } captured) { throw; }
            FloppyMedia.CheckReach1571(captured.Disk);
            InsertFloppy(captured);
            return;
        }

        if (!gcr.Takes(format))
        {
            string formats = string.Join(" or ", drive.Info.Formats.Select(taken => "." + taken));
            throw new ArgumentException($"{drive.Info.Name} takes {formats} images, not .{format.ToLowerInvariant()}.");
        }

        gcr.Eject();
        gcr.Insert(disk, full, format);
        MediaActions.Register(disk, full, codec, own);

        void InsertFloppy((FloppyDisk Disk, string Format) read)
        {
            gcr.Eject();
            gcr.Insert(read.Disk, full, read.Format);
            MediaActions.Register(read.Disk, full, FloppyImageCodec.ForImage(read.Format, bytes), own);
        }
    }

    /// <summary>
    ///  Does a serial-bus drive's action: insert, eject or writeProtect; saving is the session's.
    /// </summary>
    /// <param name="drive">The drive.</param>
    /// <param name="action">The action.</param>
    /// <param name="args">The action's arguments: <c>path</c> or <c>writeProtected</c>.</param>
    /// <exception cref="ArgumentException">The action or its arguments are invalid.</exception>
    internal static void DriveAction(IDiskDrive drive, string action, JsonObject args)
    {
        switch (action)
        {
            case "insert":
                Insert(drive, args.String("path") ?? throw new ArgumentException("path is required."));
                break;
            case "eject":
                (drive as IMediumSlot)?.Unmount();
                break;
            case "writeProtect":
                bool isProtected = args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required.");
                (drive as CommodoreFloppyDrive)?.SetWriteProtected(isProtected);
                (drive as FloppyDrive)?.SetWriteProtected(isProtected);
                break;
            default:
                throw new ArgumentException($"{drive.Info.Name} does not support {action}.");
        }
    }

    private JsonArray DiskState() => DiskState(_machine.Disks);

    /// <summary>
    ///  Describes serial-bus drives for <c>retro/media</c>: each one's device, disk, write protection, track and motor.
    /// </summary>
    /// <param name="disks">The drives.</param>
    /// <returns>A state for each drive.</returns>
    internal static JsonArray DiskState(IEnumerable<ISerialDrive> disks) => disks.Select(unit => unit.Drive)
        .Select(drive => (JsonNode)new JsonObject
        {
            ["device"] = drive.Id,
            ["path"] = drive.Media?.Label,
            ["mounted"] = drive.Media is not null,
            ["writeProtected"] = drive.Media?.WriteProtected ?? false,
            ["track"] = drive.Head.Track,
            ["motor"] = drive.Head.Motor
        }).ToJsonArray();
}
