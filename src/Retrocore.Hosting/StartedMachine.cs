// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  A machine that was started from a library's title, which <b>Continue</b> goes back to.
/// </summary>
/// <param name="Path">The machine file.</param>
/// <param name="Id">The machine's id, which it keeps when its file moves.</param>
/// <param name="Name">The machine's name.</param>
/// <param name="Title">What it was started from.</param>
internal sealed record StartedMachine(string Path, string Id, string Name, MachineTitle Title)
{
    /// <summary>
    ///  Finds the machines started from titles. It reads each machine file, so not on the UI thread.
    /// </summary>
    /// <returns>The machines, by the title's id, the last used first.</returns>
    internal static ILookup<string, StartedMachine> Find()
    {
        MachineLibrary library = new(RetrocorePlaces.Current);
        JsonObject list;
        try
        {
            list = library.List([]);
        }
        catch (Exception exception) when (exception is ArgumentException or InvalidDataException or IOException or UnauthorizedAccessException or NotSupportedException)
        {
            // The Machines view says why. The titles are still there to start.
            list = [];
        }

        return Entries(list["recent"])
            .Concat((list["dataFolders"] as JsonArray ?? []).OfType<JsonObject>().SelectMany(folder => Entries(folder["machines"])))
            .Select(entry => MachineTitle.Read(entry[MachineTitle.Key]) is { } title
                && entry.String("path") is { } path
                && entry.String("id") is { } id
                && entry.String("name") is { } name
                    ? new StartedMachine(path, id, name, title)
                    : null)
            .OfType<StartedMachine>()
            .OrderByDescending(machine => library.LastUsed(machine.Path, machine.Id))
            .ToLookup(machine => machine.Title.Id, StringComparer.OrdinalIgnoreCase);

        static IEnumerable<JsonObject> Entries(JsonNode? machines) => (machines as JsonArray ?? []).OfType<JsonObject>();
    }
}
