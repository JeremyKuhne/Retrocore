// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Roms;

namespace Retrocore.Desktop;

/// <summary>
///  What is asked before one of the person's ROM sets is renamed or deleted.
/// </summary>
internal static class RomSetDialogs
{
    /// <summary>
    ///  Asks for a set's new name.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <param name="catalog">The sets there are.</param>
    /// <param name="input">Asks for text, as <see cref="MainWindow.Input"/> does.</param>
    /// <returns>The name, or null when it stays.</returns>
    internal static async Task<string?> Rename(
        RomSet set,
        RomCatalog catalog,
        Func<string, string, string, Func<string, string?>, Task<string?>> input)
    {
        RomSet[] others = [.. catalog.Hardware.SelectMany(catalog.SetsFor).Where(other => other.Id != set.Id && other.Hardware.Intersect(set.Hardware).Any())];
        string? name = await input("Rename ROM Set", "ROM set name", set.Name, text => string.IsNullOrWhiteSpace(text)
            ? "Enter a name."
            : others.Any(other => other.Name == text.Trim()) ? "Another set has this name." : null);

        return name is null || name.Trim() == set.Name ? null : name.Trim();
    }

    /// <summary>
    ///  Asks whether to delete a set.
    /// </summary>
    /// <param name="set">The set.</param>
    /// <param name="session">What knows the machines that have it.</param>
    /// <param name="ask">Asks a question, as <see cref="MainWindow.Ask"/> does.</param>
    /// <returns>Whether to.</returns>
    internal static async Task<bool> Delete(RomSet set, MachineSession session, Func<string, IReadOnlyList<string>, Task<string?>> ask)
    {
        string shown = session.Host.Roms.Any(roms => roms.Set.Id == set.Id && !roms.IsDefault) ? $" {session.Name} goes back to its default set." : "";
        IReadOnlyList<string> others = session.MachinesWith(set);
        string used = others.Count switch
        {
            0 => "",
            1 => $" {others[0]} uses it, and won't start until you choose another set for it.",
            _ => $" {string.Join(", ", others)} use it, and won't start until you choose another set for each.",
        };

        return await ask($"Delete the ROM set {set.Name}?{shown}{used} No ROM files are deleted.", ["Delete"]) is not null;
    }
}
