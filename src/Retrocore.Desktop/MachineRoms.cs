// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  The machines that take their ROM files from the person's folders in place of the SDK's build, and whether a folder
///  has them: the TI-99/4 (docs/Ti99.md).
/// </summary>
internal static class MachineRoms
{
    private static readonly string[] s_machines = ["ti99-4"];

    /// <summary>
    ///  Gets whether a machine takes its ROM files from the person's folders.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <returns>True when it does.</returns>
    internal static bool Uses(CatalogMachine machine) => s_machines.Contains(machine.Id);

    /// <summary>
    ///  Gets why a machine can't take its ROM files from a folder.
    /// </summary>
    /// <param name="configuration">The machine's launch configuration.</param>
    /// <param name="folder">The folder to look in.</param>
    /// <returns>The reason, without its full stop, or null when the folder has them.</returns>
    internal static string? Missing(JsonObject configuration, string folder)
    {
        if (MachineCatalog.Find(configuration) is not { } machine || !Uses(machine))
        {
            return "the machine takes no ROM files from a folder";
        }

        JsonObject args = (JsonObject)configuration.DeepClone();
        args["roms"] = "dumps";
        args["romDirectory"] = folder;
        try
        {
            return Ti99DebugTarget.MissingRoms(args);
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidDataException or IOException or UnauthorizedAccessException)
        {
            return exception.Message.TrimEnd('.');
        }
    }
}
