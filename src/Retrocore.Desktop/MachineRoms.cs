// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  The machines whose ROMs the SDK can't build, and whether a folder has them: the Macintosh SE, the Atari STs after
///  the first, and the TI-99/4 (docs/Macintosh.md, docs/AtariST.md and docs/Ti99.md).
/// </summary>
internal static class MachineRoms
{
    private static readonly string[] s_unbuilt = ["macse", "megast", "stacy", "atariste", "megaste", "ti99-4"];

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
        string kind = machine.Configuration["machine"];
        try
        {
            return kind switch
            {
                "atarist" => StDebugTarget.MissingRoms(args),
                "ti99-4a" => Ti99DebugTarget.MissingRoms(args),
                _ => MacDebugTarget.MissingRoms(kind, args),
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
    /// <returns>The files, such as <c>MAME's macse set, unzipped</c>.</returns>
    internal static string Needed(CatalogMachine machine) => machine.Id switch
    {
        "macse" => "MAME's macse set, unzipped",
        "megast" or "stacy" => "MAME's st set, unzipped",
        "atariste" => "MAME's ste set, unzipped",
        "megaste" => "MAME's megaste set, unzipped",
        _ => "MAME's ti99_4 set, unzipped",
    };
}