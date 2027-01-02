// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.C128;
using Retrocore.Machines.Commodore.C64;
using System.Text.Json;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  The launch's <c>cartridge</c> option on the 64 and the 128, and what the Machine view says of the cartridge.
/// </summary>
internal static class CommodoreCartridge
{
    /// <summary>
    ///  The key code for a freezer cartridge's button.
    /// </summary>
    internal const int FreezeKey = 259;

    /// <summary>
    ///  Loads the launch's cartridge.
    /// </summary>
    /// <typeparam name="T">The cartridge.</typeparam>
    /// <param name="args">The launch's arguments: <c>cartridge</c> and <c>cartridgeUltimax</c>.</param>
    /// <param name="machine">The machine's name, for a refusal.</param>
    /// <param name="load">
    ///  Makes the cartridge from the file's bytes, its name and whether a raw ROM is an Ultimax one.
    /// </param>
    /// <returns>The cartridge and its file name, or nulls for none.</returns>
    /// <exception cref="ArgumentException">An option is invalid, or the file is no cartridge.</exception>
    internal static (T? Cartridge, string? Name) Launched<T>(
        JsonObject args,
        string machine,
        Func<byte[], string, bool, T> load)
        where T : class
    {
        JsonValueKind kind = args["cartridge"]?.GetValueKind() ?? JsonValueKind.Null;
        if (kind is not (JsonValueKind.String or JsonValueKind.Null))
        {
            throw new ArgumentException($"cartridge is one file's path on the {machine}.");
        }

        bool ultimax = args.Bool("cartridgeUltimax") ?? false;
        if (args.String("cartridge") is not { } path)
        {
            return ultimax
                ? throw new ArgumentException("cartridgeUltimax needs a cartridge.")
                : (null, null);
        }

        string full = Path.GetFullPath(path);
        string name = Path.GetFileName(full);
        try
        {
            return (load(File.ReadAllBytes(full), name, ultimax), name);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            throw new ArgumentException($"The cartridge cannot be loaded: {exception.Message}");
        }
    }

    /// <summary>
    ///  Describes a 64 cartridge: its name and hardware, and whether it freezes.
    /// </summary>
    /// <param name="cartridge">The cartridge.</param>
    /// <param name="fileName">Its file's name, for one that carries no name.</param>
    /// <returns>The text.</returns>
    internal static string Text(C64Cartridge cartridge, string? fileName)
    {
        string type = cartridge.Type switch
        {
            C64CartridgeType.Normal => "",
            C64CartridgeType.ActionReplay => ", Action Replay",
            C64CartridgeType.FinalCartridge => ", the Final Cartridge",
            C64CartridgeType.FinalCartridgeIII => ", the Final Cartridge III",
            C64CartridgeType.EasyFlash => ", EasyFlash",
            C64CartridgeType.Ocean => ", Ocean's banks",
            C64CartridgeType.FunPlay => ", Fun Play's banks",
            C64CartridgeType.System3 => ", System 3's banks",
            C64CartridgeType.Dinamic => ", Dinamic's banks",
            C64CartridgeType.MagicDesk => ", Magic Desk's banks",
            _ => $", {cartridge.Type}"
        };

        return Name(cartridge.Name, fileName) + type + (cartridge.CanFreeze ? ", which Freeze stops" : "");
    }

    /// <summary>
    ///  Describes a 128 cartridge: its name and hardware.
    /// </summary>
    /// <param name="cartridge">The cartridge.</param>
    /// <param name="fileName">Its file's name, for one that carries no name.</param>
    /// <returns>The text.</returns>
    internal static string Text(C128Cartridge cartridge, string? fileName) => Name(cartridge.Name, fileName)
        + cartridge.Type switch
        {
            C128CartridgeType.Normal => "",
            C128CartridgeType.WarpSpeed => ", Warp Speed 128",
            C128CartridgeType.Partner => ", Partner 128",
            C128CartridgeType.MagicDesk => ", Magic Desk 128's banks",
            _ => $", {cartridge.Type}"
        };

    private static string Name(string name, string? fileName) =>
        name.Length != 0 ? name : fileName ?? "a cartridge";
}
