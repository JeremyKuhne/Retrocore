// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;
using System.Security.Cryptography;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

internal static partial class MediaActions
{
    /// <summary>
    ///  The source a debugger-loaded cartridge overlay has, not an image that can be reinserted.
    /// </summary>
    internal const string CartridgeOverlay = "overlay";

    /// <summary>
    ///  The source of a cartridge assembled from several launch files, which is launch-only.
    /// </summary>
    internal const string CartridgeSplit = "split";

    /// <summary>
    ///  Reads a cartridge image before a replacement can touch the current mount.
    /// </summary>
    /// <param name="path">The image path.</param>
    /// <param name="expectedHash">The hash the picker read, when it named an exact revision.</param>
    /// <returns>Its full path, bytes, format and hash.</returns>
    internal static (string Path, byte[] Bytes, string Format, string Hash) CartridgeImage(string path, string? expectedHash = null)
    {
        string full = Path.GetFullPath(path);
        try
        {
            byte[] bytes = File.ReadAllBytes(full);
            string hash = CartridgeHash(bytes);
            if (expectedHash is not null && !string.Equals(expectedHash, hash, StringComparison.OrdinalIgnoreCase))
            {
                throw new InvalidOperationException("The cartridge image changed since it was chosen; choose it again.");
            }

            return (full, bytes, CartridgeFormat(full), hash);
        }
        catch (Exception exception) when (exception is IOException or UnauthorizedAccessException)
        {
            throw new ArgumentException($"The cartridge cannot be loaded: {exception.Message}", exception);
        }
    }

    /// <summary>
    ///  Gets the format of a cartridge image, or ROM when its path has no extension.
    /// </summary>
    /// <param name="path">The path.</param>
    /// <returns>The format.</returns>
    internal static string CartridgeFormat(string path)
    {
        string format = Path.GetExtension(path).TrimStart('.').ToUpperInvariant();
        return format.Length == 0 ? "ROM" : format;
    }

    /// <summary>
    ///  Gets a cartridge source's lower-case SHA-256.
    /// </summary>
    /// <param name="bytes">The cartridge bytes.</param>
    /// <returns>The hash.</returns>
    internal static string CartridgeHash(ReadOnlySpan<byte> bytes) => Convert.ToHexStringLower(SHA256.HashData(bytes));

    /// <summary>
    ///  Checks the generation a cartridge action names, accepting the existing <c>generation</c> and the explicit
    ///  <c>mountGeneration</c> spelling.
    /// </summary>
    /// <param name="slot">The slot.</param>
    /// <param name="args">The action's arguments.</param>
    /// <returns>The generation named, or null.</returns>
    internal static int? CartridgeGeneration(ICartridgeSlot slot, JsonObject args)
    {
        int? generation = args.Int("generation");
        int? mount = args.Int("mountGeneration");
        if (generation is { } first && mount is { } second && first != second)
        {
            throw new ArgumentException("generation and mountGeneration must name the same cartridge mount.");
        }

        int? named = generation ?? mount;
        if (named is { } current && current != slot.MountGeneration)
        {
            throw new InvalidOperationException(
                $"Another cartridge went in {slot.Info.Name} since you were asked about it, so nothing was done.");
        }

        return named;
    }

    /// <summary>
    ///  Checks whether a generation still names a cartridge slot, returning the slot now there for a stale answer.
    ///  The caller holds the machine gate through reset.
    /// </summary>
    /// <param name="devices">The machine's devices.</param>
    /// <param name="id">The slot's id.</param>
    /// <param name="generation">The generation the action named.</param>
    /// <param name="slot">The slot now there, or null when its id is not a cartridge.</param>
    /// <returns>Whether the generation still names the slot.</returns>
    internal static bool CartridgeAtGeneration(
        IReadOnlyList<IDevice> devices,
        string id,
        int generation,
        out ICartridgeSlot? slot)
    {
        slot = devices.OfType<ICartridgeSlot>().FirstOrDefault(candidate => candidate.Id == id);
        return slot is not null && slot.MountGeneration == generation;
    }

    /// <summary>
    ///  Carries out a ROM-only cartridge action, with a generation guard and no writable-media handling.
    /// </summary>
    /// <param name="device">The device.</param>
    /// <param name="slot">Its cartridge slot.</param>
    /// <param name="action">Insert or eject.</param>
    /// <param name="args">The action's arguments.</param>
    /// <param name="machine">The machine's action, or null to delegate it to the caller.</param>
    /// <returns>The action's answer, or null for the caller to act.</returns>
    internal static JsonObject? Cartridge(
        IDevice device,
        ICartridgeSlot slot,
        string action,
        JsonObject args,
        Action<string, JsonObject>? machine)
    {
        int? generation = CartridgeGeneration(slot, args);
        if (action is not ("insert" or "eject"))
        {
            throw new ArgumentException($"{device.Info.Name} does not support {action}; cartridges are ROM-only.");
        }

        CartridgeSlotCapabilities capabilities = slot.Capabilities;
        if (capabilities.HasFlag(CartridgeSlotCapabilities.LaunchOnly))
        {
            throw new NotSupportedException($"{device.Info.Name} is launch-only; restart to change it.");
        }

        if (action == "insert" && !capabilities.HasFlag(CartridgeSlotCapabilities.Insert)
            || action == "eject" && !capabilities.HasFlag(CartridgeSlotCapabilities.Eject))
        {
            throw new NotSupportedException($"{device.Info.Name} does not support {action}.");
        }

        if (slot.Source == CartridgeOverlay && args.Bool("discard") != true)
        {
            if (args["supportsRetrocoreMedia"] is null)
            {
                throw new InvalidOperationException(
                    $"The loaded program in {device.Info.Name} is an in-memory overlay. Discard it with discard: true and its generation first.");
            }

            return new JsonObject
            {
                ["outcome"] = "cartridgeOverlay",
                ["device"] = device.Id,
                ["label"] = device.Media?.Label,
                ["generation"] = slot.MountGeneration,
                ["mountGeneration"] = slot.MountGeneration,
                ["resetRequired"] = slot.ResetRequired
            };
        }

        if (slot.Source == CartridgeOverlay && generation is null)
        {
            throw new InvalidOperationException($"The loaded program in {device.Info.Name} needs its generation to be discarded.");
        }

        if (machine is null) { return null; }
        machine(action, args);
        return new JsonObject
        {
            ["outcome"] = action == "insert" ? "inserted" : "ejected",
            ["device"] = device.Id,
            ["generation"] = slot.MountGeneration,
            ["mountGeneration"] = slot.MountGeneration,
            ["resetRequired"] = slot.ResetRequired,
            ["resetOnChange"] = slot.Capabilities.HasFlag(CartridgeSlotCapabilities.ResetRequired),
            ["launchOnly"] = slot.Capabilities.HasFlag(CartridgeSlotCapabilities.LaunchOnly)
        };
    }
}
