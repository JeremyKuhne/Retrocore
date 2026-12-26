// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Writes a machine's devices for the <c>retro/devices</c> request and event.
/// </summary>
/// <remarks>
///  <para>
///   Each device is an object with its <c>id</c>, <c>kind</c> (<c>floppyDrive</c>, <c>tapeDrive</c>,
///   <c>blockStorage</c>, <c>printer</c>, <c>serialPort</c> or <c>cartridge</c>), <c>name</c>, <c>description</c>, <c>controller</c>,
///   <c>formats</c>, <c>saveFormats</c>, <c>recordFormats</c>, <c>blanks</c> (the blank media <c>createBlank</c> makes,
///   each <c>id</c>, <c>label</c>, <c>description</c>, <c>formats</c>, <c>fileSystem</c>, <c>creation</c>
///   (<c>insert</c> or <c>record</c>) and, for one of a chosen size,
///   <c>size</c>'s <c>unit</c>, <c>minimum</c>, <c>maximum</c> and <c>default</c>; null for none), <c>operations</c>
///   (<c>insert</c>, <c>eject</c>, <c>record</c>, <c>writeProtect</c>, <c>save</c>, <c>keys</c>, <c>send</c>), <c>tracks</c> and <c>sides</c>; its
///   <c>media</c> (<c>label</c>, <c>format</c>, <c>writeProtected</c>, <c>changed</c>, and where the device can tell,
///   <c>contents</c> and <c>warning</c>) or null; a medium slot's <c>mountGeneration</c>, which changes when media
///   goes in or out; its
///   <c>activity</c> (<c>idle</c>, <c>seeking</c>, <c>reading</c>, <c>writing</c>); and its kind's state:
///   <c>head</c> (<c>motor</c>, <c>selected</c>, <c>track</c>, <c>side</c>, <c>sector</c>), <c>transport</c>
///   (<c>motor</c>, <c>mode</c>, <c>position</c>, <c>length</c>), <c>blocks</c> (<c>count</c>,
///   <c>last</c>) or <c>output</c> (<c>held</c>, the bytes no file has taken yet, and <c>written</c>, those its file
///   has). A serial port the host can send into has the <c>send</c> operation and <c>input</c> (<c>pending</c>, the
///   characters waiting to go, and <c>refusal</c>, why it can take none as it is set up, or null).
///  </para>
/// </remarks>
internal static class DeviceJson
{
    /// <summary>
    ///  Writes the devices.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <returns>The <c>retro/devices</c> body.</returns>
    internal static JsonObject Write(IReadOnlyList<IDevice> devices)
    {
        JsonArray list = [];
        foreach (IDevice device in devices) { list.Add((JsonNode)Write(device)); }
        return new JsonObject { ["devices"] = list };
    }

    // The blank media a drive makes, each with the formats it is written as.
    private static JsonArray Blanks(DeviceInfo info) =>
    [
        .. info.Blanks.Select(blank => (JsonNode)new JsonObject
        {
            ["id"] = blank.Id,
            ["label"] = blank.Label,
            ["description"] = blank.Description,
            ["formats"] = (blank.Formats.Count > 0 ? blank.Formats : info.SaveFormats).ToJsonArray(),
            ["fileSystem"] = blank.FileSystem,
            ["creation"] = Camel(blank.Creation.ToString()),
            ["size"] = Size(blank.Size)
        })
    ];

    private static JsonObject? Size(BlankSize? size) => size is null
        ? null
        : new JsonObject
        {
            ["unit"] = size.Unit,
            ["minimum"] = size.Minimum,
            ["maximum"] = size.Maximum,
            ["default"] = size.Default
        };

    /// <summary>
    ///  Writes one device.
    /// </summary>
    /// <param name="device">The device.</param>
    /// <returns>Its object.</returns>
    internal static JsonObject Write(IDevice device)
    {
        DeviceInfo info = device.Info;
        JsonObject result = new()
        {
            ["id"] = device.Id,
            ["kind"] = Camel(device.Kind.ToString()),
            ["name"] = info.Name,
            ["description"] = info.Description,
            ["controller"] = info.Controller,
            ["formats"] = info.Formats.ToJsonArray(),
            ["saveFormats"] = info.SaveFormats.ToJsonArray(),
            ["recordFormats"] = info.RecordFormats.Count > 0 ? info.RecordFormats.ToJsonArray() : null,
            ["blanks"] = info.Blanks.Count > 0 ? Blanks(info) : null,
            ["operations"] = Operations(info.Operations),
            ["floppySize"] = info.FloppySize == FloppySize.None ? null : Camel(info.FloppySize.ToString()),
            ["tracks"] = info.Tracks,
            ["sides"] = info.Sides,
            ["media"] = device.Media is { } media ? Media(device, media) : null,
            ["activity"] = Camel(device.Activity.ToString())
        };

        if (device is Retrocore.Media.IMediumSlot slot) { result["mountGeneration"] = slot.MountGeneration; }

        // The disk Undo puts back, and the changed disks the machine ejected, which the host keeps out of the drive.
        if (device is not ICartridgeSlot && MediaActions.Undoable(device) is { } undo)
        {
            result["undo"] = undo.ToJson();
        }

        if (device is not ICartridgeSlot && MediaActions.Ejected(device) is { Count: > 0 } ejected)
        {
            result["ejected"] = new JsonArray([.. ejected.Select(kept => (JsonNode)kept.ToJson())]);
        }

        switch (device)
        {
            case ICartridgeSlot cartridge:
                CartridgeSlotCapabilities capabilities = cartridge.Capabilities;
                result["mountGeneration"] = cartridge.MountGeneration;
                result["launchOnly"] = capabilities.HasFlag(CartridgeSlotCapabilities.LaunchOnly);
                result["resetRequired"] = cartridge.ResetRequired;
                result["resetOnChange"] = capabilities.HasFlag(CartridgeSlotCapabilities.ResetRequired);
                result["resetsMachine"] = capabilities.HasFlag(CartridgeSlotCapabilities.ResetsMachine);
                result["board"] = cartridge.Board;
                result["source"] = cartridge.Source;
                result["sourceHash"] = cartridge.SourceHash;
                break;
            case IDiskDrive drive:
                DiskHead head = drive.Head;
                result["head"] = new JsonObject
                {
                    ["motor"] = head.Motor,
                    ["selected"] = head.Selected,
                    ["track"] = head.Track,
                    ["side"] = head.Side,
                    ["sector"] = head.Sector is { } sector ? sector : null
                };

                break;
            case ITapeDrive tape:
                TapeTransport transport = tape.Transport;
                result["transport"] = new JsonObject
                {
                    ["motor"] = transport.Motor,
                    ["mode"] = Camel(transport.Mode.ToString()),
                    ["position"] = transport.Position,
                    ["length"] = transport.Length
                };

                break;
            case IBlockStorage storage:
                result["blocks"] = new JsonObject
                {
                    ["count"] = storage.BlockCount,
                    ["last"] = storage.LastBlock is { } block ? block : null
                };

                break;
            case IOutputDevice output:
                result["output"] = new JsonObject
                {
                    ["held"] = output.Held.Length,
                    ["written"] = output.Written
                };

                // A serial port with an input the host sends into: what waits to go, and why it can take nothing.
                if (output is OutputDevice { Input: { } input })
                {
                    if (result["operations"] is JsonArray operations) { operations.Add((JsonNode)"send"); }
                    result["input"] = new JsonObject { ["pending"] = input.Pending, ["refusal"] = input.Refusal };
                }

                break;
        }

        return result;
    }

    // The media, and for a drive whose medium the host knows, its medium id, mount generation and source.
    private static JsonObject Media(IDevice device, MediaState media)
    {
        JsonObject json = new()
        {
            ["label"] = media.Label,
            ["format"] = media.Format,
            ["writeProtected"] = media.WriteProtected,
            ["changed"] = media.Changed
        };

        // What the media holds and why the machine cannot read it, such as a tape for the other Level's ROM.
        if (media.Contents is { } contents) { json["contents"] = contents; }
        if (media.Warning is { } warning) { json["warning"] = warning; }

        if (device is ICartridgeSlot cartridge)
        {
            json["generation"] = cartridge.MountGeneration;
            json["board"] = cartridge.Board;
            json["source"] = cartridge.Source switch
            {
                MediaActions.CartridgeOverlay => new JsonObject { ["kind"] = "overlay", ["saves"] = false },
                MediaActions.CartridgeSplit => new JsonObject
                {
                    ["kind"] = "split", ["saves"] = false, ["sha256"] = cartridge.SourceHash
                },
                { } source => new JsonObject
                {
                    ["kind"] = "image", ["path"] = source, ["saves"] = false, ["sha256"] = cartridge.SourceHash
                },
                _ => new JsonObject { ["kind"] = "built", ["saves"] = false }
            };
        }

        // A changed disk the recovery journal kept from the last run, which a drive's row says.
        if (device is Retrocore.Media.IMediumSlot { Medium: { IsDirty: true } kept } && MediaActions.IsKept(kept))
        {
            json["kept"] = true;
        }

        if (device is Retrocore.Media.IMediumSlot { Medium: { } medium } slot)
        {
            json["generation"] = slot.MountGeneration;
            json["version"] = medium.Version;
            if (MediaActions.Source(medium) is { } source)
            {
                json["medium"] = source.MediumId;
                // Read-only: format for an image that can only be read, cache for one under RETROCORE_CACHE and library
                // for one in a read-only library or whose own link leads into one when its source was made, which save
                // only as another file, archive for one in an archive when the machine has no folder for its own copy, and file for a file marked read-only. Stale: the file changed or went since the disk
                // matched it, with the revision it matched and the one there now.
                bool stale = source.IsStale;
                json["source"] = new JsonObject
                {
                    ["kind"] = "image",
                    ["path"] = source.Path,
                    ["saves"] = source.Codec is not null,
                    ["readOnly"] = ReadOnly(device, source),
                    ["archive"] = source.Archive,
                    ["stale"] = stale,
                    ["baseline"] = stale ? source.Baseline.ToJson() : null,
                    ["current"] = stale ? source.Check.Current?.ToJson() : null,
                };
            }
            else
            {
                json["source"] = new JsonObject { ["kind"] = "built", ["saves"] = false };
            }

            if (MediaActions.HistoryState(device) is { } history) { json["history"] = history; }
        }

        return json;
    }

    // Why a disk's image cannot be written, or null when it can.
    private static string? ReadOnly(IDevice device, DiskSource source)
    {
        if (source.Codec is null) { return "format"; }
        if (MediaActions.IsCached(source.Path)) { return "cache"; }

        // A machine with a folder of its own saves an archive's disk as a copy there, so it needs no Save As.
        if (source.Archive is not null) { return MediaActions.HomeOf(device) is null ? "archive" : null; }
        if (source.InReadOnlyLibrary) { return "library"; }
        return source.Check.ReadOnly ? "file" : null;
    }

    private static JsonArray Operations(MediaOperations operations)
    {
        JsonArray result = [];
        if ((operations & MediaOperations.Insert) != 0) { result.Add((JsonNode)"insert"); }
        if ((operations & MediaOperations.Eject) != 0) { result.Add((JsonNode)"eject"); }
        if ((operations & MediaOperations.Record) != 0) { result.Add((JsonNode)"record"); }
        if ((operations & MediaOperations.WriteProtect) != 0) { result.Add((JsonNode)"writeProtect"); }
        if ((operations & MediaOperations.Save) != 0) { result.Add((JsonNode)"save"); }
        if ((operations & MediaOperations.Keys) != 0) { result.Add((JsonNode)"keys"); }
        if ((operations & MediaOperations.Folder) != 0) { result.Add((JsonNode)"folder"); }
        if ((operations & MediaOperations.NextPage) != 0) { result.Add((JsonNode)"nextPage"); }
        return result;
    }

    private static string Camel(string name) => string.Concat(char.ToLowerInvariant(name[0]).ToString(), name.AsSpan(1));
}
