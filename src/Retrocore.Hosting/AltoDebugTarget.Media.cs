// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Machines.Alto;
using Retrocore.Machines.Devices;

namespace Retrocore.Hosting;

// The Diablo drives as devices: loading, unloading, write-protecting and saving packs.
internal sealed partial class AltoDebugTarget
{
    /// <inheritdoc/>
    public override IEnumerable<(string Event, JsonObject Body)> StatusEvents()
    {
        yield return ("retro/media", MediaState());
    }

    /// <inheritdoc/>
    public override JsonObject DeviceState() => new() { ["media"] = MediaState() };

    /// <inheritdoc cref="IDeviceService.Installed"/>
    public override IReadOnlyList<IDevice> InstalledDevices => _machine.Disk.Drives;

    /// <inheritdoc cref="IDeviceService.DeviceAction"/>
    public override void DeviceAction(IDevice device, string action, JsonObject args)
    {
        switch (device, action)
        {
            case (DiabloDrive drive, "insert"):
                Insert(drive, args.String("path") ?? throw new ArgumentException("path is required."));
                break;
            case (DiabloDrive drive, "eject"):
                drive.Eject();
                break;
            case (DiabloDrive drive, "writeProtect"):
                drive.SetWriteProtected(args.Bool("writeProtected") ?? throw new ArgumentException("writeProtected is required."));
                break;
            default:
                throw new ArgumentException($"{device.Info.Name} does not support {action}.");
        }
    }

    // Loads a pack from a .dsk image, which saves back to its file. The image is read and checked before the pack in
    // the drive comes out, so a file that cannot be read leaves it in.
    private static void Insert(DiabloDrive drive, string path)
    {
        string full = Path.GetFullPath(path);
        byte[] bytes = File.ReadAllBytes(full);
        if (DiabloModel.ForImage(bytes.Length) is null)
        {
            throw new ArgumentException(
                $"{full} is {bytes.Length} bytes; a Diablo pack image is {DiabloModel.Model31.ImageBytes} (Model 31) or "
                    + $"{DiabloModel.Model44.ImageBytes} (Model 44).");
        }

        (DiabloPack pack, DiabloPackCodec codec) = DiabloPackCodec.Load(bytes);
        drive.Insert(pack, full, codec.Format);
        MediaActions.Register(pack, full, codec, bytes);
    }

    // retro/media: loads, unloads, write-protects, saves, reverts and undoes packs, as retro/device does, by drive 0-1.
    private JsonObject Media(JsonObject args)
    {
        string action = args.String("action") ?? throw new ArgumentException("action is required.");
        if (args.String("device") != "disk")
        {
            throw new ArgumentException("device must be disk; actions include insert, eject, writeProtect, save, revert and undo.");
        }

        int number = args.Int("drive") ?? 0;
        if (number < 0 || number >= _machine.Disk.Drives.Length)
        {
            throw new ArgumentException($"There is no drive {number}.");
        }

        // The host keeps a changed pack for Undo only after the machine has acted.
        IDevice device = _machine.Disk.Drives[number];
        JsonObject? answer = MediaActions.Device(device, action, args, (what, with) => DeviceAction(device, what, with));
        if (answer is null) { DeviceAction(device, action, args); }
        else if (answer.String("outcome") != "discarded") { return answer; }

        return MediaActions.WithAnswer(MediaState(), answer);
    }

    private JsonObject MediaState() => new()
    {
        ["disks"] = _machine.Disk.Drives.Select(drive => new JsonObject
        {
            ["drive"] = drive.Number,
            ["path"] = drive.Media?.Label,
            ["mounted"] = drive.Pack is not null,
            ["writeProtected"] = drive.Pack?.IsWriteProtected ?? false,
            ["cylinder"] = drive.Cylinder,
            ["selected"] = drive.Head.Selected
        }).ToJsonArray()
    };
}
