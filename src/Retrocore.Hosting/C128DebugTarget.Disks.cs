// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.Serial;
using Retrocore.Machines.Devices;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal sealed partial class C128DebugTarget
{
    // The drive models the 128 takes: its own 1571, the 64's 1541, and the 1581 (Cbm1581Drives.Model).
    private const string Model1571 = "1571";
    private const string Model1541 = "1541";

    private Cbm1571Roms? _roms1571;
    private Cbm1541Roms? _roms1541;
    private Cbm1581Roms? _roms1581;

    /// <summary>
    ///  Gets or sets the folders MAME's drive ROMs are looked for in, in order: the launch's
    ///  <c>driveRomDirectory</c>, then those of the 128's dumps; and whether the launch names each
    ///  (<see cref="LaunchRoms.IsNamed"/>).
    /// </summary>
    internal (string Folder, bool Named)[] DriveRomDirectories { get; set; } = [];

    /// <summary>
    ///  Gets or sets the directory of the drives' DOS sources the drives run from when MAME's sets are missing, or null
    ///  for the copy beside the host.
    /// </summary>
    internal string? SdkDosDirectory { get; set; }

    /// <summary>
    ///  Connects the launch's drives and puts its disks in them.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   As on the 64: <c>diskUnits</c> lists the drives' device numbers, 8-11, and <c>disks</c> lists images
    ///   (<c>.d64</c>, <c>.g64</c>, <c>.nib</c>, <c>.nbz</c>, <c>.d81</c>, and for a 1571 <c>.d71</c> or <c>.g71</c>)
    ///   for those drives in the order <c>diskUnits</c> lists them, a null leaving a drive empty. Disks without units connect as many drives, from 8,
    ///   as they need; with neither, no drive is connected. <c>diskModel</c> is <c>1571</c> (the default),
    ///   <c>1541</c> or <c>1581</c>, and a <c>.d81</c>'s drive is a 1581 whatever it says. Their
    ///   ROMs come from the ROM library when the 128's do and there is no <c>driveRomDirectory</c>. Otherwise a 1571
    ///   runs MAME's <c>c1571</c> chip 310654-05, and a 1541 its <c>c1541</c> set, from <c>driveRomDirectory</c> or the folders the 128's dumps are in; without them, the SDK's build of the same
    ///   chips from <c>Serial/Dos1571.asm</c> and <c>Serial/Dos1541.asm</c>. A 1581 runs its <c>c1581</c> chip
    ///   318045-02, found likewise, or the SDK's build from <c>Serial/Dos1581.asm</c>. A folder's set may be in the folder, in
    ///   its folder named for the set (<c>c1571</c>, <c>c1541</c> or <c>c1581</c>), or in that folder beside
    ///   it. <c>cassette</c> puts a tape in the Datasette.
    ///  </para>
    /// </remarks>
    /// <param name="args">The launch's arguments.</param>
    /// <exception cref="ArgumentException">A number, model or path is invalid.</exception>
    /// <exception cref="IOException">MAME's set is missing and the SDK's DOS source cannot be read.</exception>
    /// <exception cref="InvalidDataException">MAME's set is missing and the SDK's DOS source has errors.</exception>
    /// <exception cref="UnauthorizedAccessException">
    ///  MAME's set is missing and the SDK's DOS source cannot be read.
    /// </exception>
    internal void LaunchDisks(JsonObject args)
    {
        string model = args.String("diskModel") ?? Model1571;
        if (!IsModel(model)) { throw new ArgumentException("diskModel is 1571, 1541 or 1581."); }

        string?[] disks = args.ImagePaths("disks", "game.d64");
        List<int> units = Vic20DebugTarget.DiskUnits(args, disks.Length);
        List<ISerialDrive> added = [];
        foreach ((int index, int address) in units.Index())
        {
            added.Add(AddDisk(Cbm1581Drives.ModelFor(disks.ElementAtOrDefault(index), model), address));
        }

        for (int index = 0; index < disks.Length; index++)
        {
            if (disks[index] is { } path) { Vic20DebugTarget.Insert(added[index].Drive, path); }
        }

        if (args.String("cassette") is { } tape) { CommodoreTapeMedia.Insert(_machine.Cassette, tape); }
    }

    // Connects a drive of a model.
    private ISerialDrive AddDisk(string model, int address)
    {
        if (_library is { HasDrives: true } library) { return AddLibraryDisk(library, model, address); }
        return model switch
        {
            Model1571 => _machine.AddDisk(_roms1571 ??= Roms1571(), address),
            Cbm1581Drives.Model => _machine.AddDisk(_roms1581 ??= Roms1581(), address),
            _ => _machine.AddDisk(_roms1541 ??= Roms1541(), address)
        };
    }

    private static bool IsModel(string? model) => model is Model1571 or Model1541 or Cbm1581Drives.Model;

    // The 1581's ROM: MAME's chip where a folder has it, else the SDK's build of 318045-02.
    private Cbm1581Roms Roms1581() =>
        Dumped(Cbm1581Drives.Load) ?? Cbm1581Drives.BuildRoms(directory: SdkDosDirectory);

    // The 1571's ROM: MAME's chip where a folder has it, else the SDK's build of 310654-05.
    private Cbm1571Roms Roms1571()
    {
        return Dumped(Load) ?? C128SdkModules.BuildDriveRoms(directory: SdkDosDirectory);

        // The folder, its c1571 set's folder, or the set beside it, as beside the 128's c128 folder.
        static Cbm1571Roms? Load(string directory) =>
            ((string[])[directory, Path.Join(directory, "c1571"), Path.Join(directory, "..", "c1571")])
                .FirstOrDefault(folder => File.Exists(Path.Join(folder, "310654-05.u2"))) is { } found
                    ? Cbm1571Roms.LoadFromDirectory(found)
                    : null;
    }

    // A drive's dumps from the first folder, or its 128 set's folder, that has them, or null.
    private TRoms? Dumped<TRoms>(Func<string, TRoms?> load) where TRoms : class => DriveRomDirectories
        .Select(directory => LaunchRoms.LoadFrom(directory.Folder, directory.Named, from => load(from) ?? load(DumpFolder(from))))
        .FirstOrDefault(roms => roms is not null);

    // The 1541's ROMs: MAME's set where a folder has it, searched as the VIC-20 searches, else the SDK's build.
    private Cbm1541Roms Roms1541()
    {
        return Dumped(directory => Vic20DebugTarget.LoadDiskRoms(directory).GetValueOrDefault(Model1541))
            ?? Cbm1541SdkModules.BuildRoms(Model1541, directory: SdkDosDirectory);
    }

    // A row for each device number a drive can take: the drive, or a free number.
    private IEnumerable<HardwareRow> DiskRows()
    {
        for (int address = Vic20DebugTarget.FirstDiskAddress; address <= Vic20DebugTarget.LastDiskAddress; address++)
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
                    $"Free: Add Card connects a 1571, a 1541 or a 1581 as device {address}, as the launch's disks and diskUnits do.",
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
        bool free = address is >= Vic20DebugTarget.FirstDiskAddress and <= Vic20DebugTarget.LastDiskAddress
            && !present;

        switch (action)
        {
            case "add1571" when free:
                AddDisk(Model1571, address);
                break;
            case "add1541" when free:
                AddDisk(Model1541, address);
                break;
            case "add1581" when free:
                AddDisk(Cbm1581Drives.Model, address);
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
        for (int address = Vic20DebugTarget.FirstDiskAddress; address <= Vic20DebugTarget.LastDiskAddress; address++)
        {
            cards[$"{address}"] = _machine.Disks.FirstOrDefault(unit => unit.Address == address) is { } unit
                ? unit.Model
                : "empty";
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
            bool known = card == "empty" || IsModel(card);
            if (!int.TryParse(key, out int address)
                || address is < Vic20DebugTarget.FirstDiskAddress or > Vic20DebugTarget.LastDiskAddress
                || !known)
            {
                problems.Add($"Device {key} cannot take the saved '{node}'.");
                continue;
            }

            ISerialDrive? present = _machine.Disks.FirstOrDefault(unit => unit.Address == address);
            if (present is not null && (card == "empty" || present.Model != card))
            {
                _machine.RemoveDisk(address);
                present = null;
            }

            if (card is not { } model || model == "empty" || present is not null) { continue; }
            try
            {
                if (_library is not { } library) { AddDisk(model, address); }
                else if (library.Restore(address, () => AddDisk(model, address)) is { } missing)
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

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   The drives' disks (insert, eject and writeProtect), as the 64's are worked, and the Datasette's keys and tape.
    ///  </para>
    /// </remarks>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device)
        {
            case IDiskDrive drive:
                Vic20DebugTarget.DriveAction(drive, action, args);
                break;
            case CommodoreDatasette deck:
                C64DebugTarget.DatasetteAction(deck, action, args);
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // retro/media, as the 64's: the Datasette's keys and tape, by device cassette, and the drives' disks, by device
    // disk8 to disk11.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        string id = args.String("device") ?? "cassette";
        IDevice device = _machine.Devices.FirstOrDefault(candidate => candidate.Id == id)
            ?? throw new ArgumentException("device must be cassette or a disk drive the 128 has, such as disk8.");

        // As retro/device does: the host saves and reverts, and keeps a changed disk or tape that leaves for Undo.
        if (MediaActions.Device(device, action, args, (what, with) => DeviceAction(device, what, with)) is { } answer)
        {
            return answer;
        }

        DeviceAction(device, action, args);
        return MediaState();
    }

    // The Datasette's and the drives' state, for retro/media.
    private JsonObject MediaState() => new()
    {
        ["cassette"] = Vic20DebugTarget.Cassette(_machine.Cassette),
        ["disks"] = Vic20DebugTarget.DiskState(_machine.Disks)
    };
}
