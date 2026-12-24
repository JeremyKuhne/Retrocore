// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  The machines whose ROMs the SDK can't build, and whether a folder has them: the Atari STE and Mega STE, the
///  Macintosh SE FDHD and the TI-99/4 (docs/AtariST.md, docs/Macintosh.md and docs/Ti99.md).
/// </summary>
internal static class MachineRoms
{
    private static readonly string[] s_unbuilt = ["atariste", "megaste", "macsefdhd", "ti99-4"];

    /// <summary>
    ///  Gets the machines' names, for a sentence.
    /// </summary>
    /// <param name="last">The word before the last, <c>and</c> or <c>or</c>.</param>
    /// <returns>The names, such as <c>Atari STE, Atari Mega STE and TI-99/4</c>.</returns>
    internal static string Machines(string last)
    {
        string[] names = [.. MachineCatalog.Machines.Where(IsUnbuilt).Select(machine => machine.Label)];
        return $"{string.Join(", ", names[..^1])} {last} {names[^1]}";
    }

    /// <summary>
    ///  Gets whether a machine's ROMs are ones the SDK can't build.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>True when they are.</returns>
    internal static bool IsUnbuilt(CatalogMachine machine) => s_unbuilt.Contains(machine.Id);

    /// <summary>
    ///  Gets why a machine would find no ROMs, or can't use those it finds.
    /// </summary>
    /// <param name="configuration">The machine's launch configuration.</param>
    /// <param name="folder">A folder to look in, or null for where a launch looks by itself.</param>
    /// <returns>The reason, without its full stop, or null when it has its ROMs or the SDK builds them.</returns>
    internal static string? Missing(JsonObject configuration, string? folder = null)
    {
        if (MachineCatalog.Find(configuration) is not { } machine || !s_unbuilt.Contains(machine.Id)) { return null; }
        JsonObject args = (JsonObject)configuration.DeepClone();
        if (folder is not null) { args["romDirectory"] = folder; }
        try
        {
            return machine.Id switch
            {
                "ti99-4" => Ti99DebugTarget.MissingRoms(args),
                "macsefdhd" => MacDebugTarget.MissingRoms(machine.Configuration["machine"], args),
                _ => StDebugTarget.MissingRoms(args),
            };
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidDataException or IOException or UnauthorizedAccessException)
        {
            return exception.Message.TrimEnd('.');
        }
    }

    /// <summary>
    ///  Gets the ROM files a machine needs, for a sentence that asks for their folder.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>The files, such as <c>MAME's ste set, unzipped</c>.</returns>
    internal static string Needed(CatalogMachine machine) => machine.Id switch
    {
        "atariste" => "MAME's ste set, unzipped",
        "megaste" => "MAME's megaste set, unzipped",
        "macsefdhd" => "MAME's macsefd set, unzipped",
        _ => "MAME's ti99_4 set, unzipped",
    };
}