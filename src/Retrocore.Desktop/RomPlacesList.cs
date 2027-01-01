// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia;
using Avalonia.Layout;
using Retrocore.Hosting.Roms;

namespace Retrocore.Desktop;

/// <summary>
///  The places ROMs are looked for in, and their order, in the ROM library.
/// </summary>
internal static class RomPlacesList
{
    /// <summary>
    ///  Makes the list.
    /// </summary>
    /// <param name="session">What keeps the places.</param>
    /// <param name="open">Opens a folder in the system's file manager.</param>
    /// <param name="changed">What to do once the places are changed.</param>
    /// <param name="notify">Says why the machine shown could not be set up again with them.</param>
    /// <returns>The list, which is empty until its places are shown.</returns>
    internal static FolderList Create(MachineSession session, Action<string> open, Action changed, Action<string> notify)
    {
        FolderList list = new("Where ROMs come from", "Add a folder of ROM files, or an SDK folder that builds ROMs. Nothing is copied from it.")
        {
            Width = double.NaN,
            Margin = new Thickness(8, 4),
            HorizontalAlignment = HorizontalAlignment.Stretch,
            CornerRadius = new CornerRadius(6),
            HasAddRow = false,
        };

        list.Open = folder => open(File.Exists(folder.Path) ? Path.GetDirectoryName(folder.Path) ?? folder.Path : folder.Path);
        list.Remove = folder => Change(() => session.RemoveRomFolder(folder.Path));
        list.Move = (folder, by) => Change(() => session.MoveRomFolder(folder.Path, by));
        list.Choice = folder =>
        {
            bool on = session.RomPlaces.Any(place => place.Key == folder.Path && place.IsOn);
            return new(Icon: null, on ? "Switch Off" : "Switch On", () => Change(() => session.SwitchRomPlace(folder.Path, !on)));
        };

        return list;

        void Change(Action change)
        {
            change();
            try
            {
                session.LookForRoms();
            }
            catch (Exception exception) when (MachineSession.IsRefusal(exception))
            {
                notify(exception.Message);
            }

            changed();
        }
    }

    /// <summary>
    ///  Gets a place's row.
    /// </summary>
    /// <param name="place">The place.</param>
    /// <param name="roms">How many known ROMs it has, or null while they are looked for.</param>
    /// <returns>The row.</returns>
    internal static FolderItem Item(RomPlace place, int? roms)
    {
        string? off = place.IsOn ? null : "off";
        if (place.Path is not { } path)
        {
            return new(place.Key, IsDefault: true, Note: off, Title: RomSdkSource.DisplayName, Detail: "Built from the SDK's sources");
        }

        if (RomProject.In(path) is { } sdk)
        {
            string note = sdk.Problem is null ? $"SDK, {Count(sdk.Targets.Count)}" : "SDK, has an error";
            return new(path, Note: off is null ? note : $"{note}, off", Title: sdk.Name, Detail: sdk.Problem ?? path);
        }

        bool gone = !Directory.Exists(path) && !File.Exists(path);
        return new(path, gone, Note: off ?? (gone ? "unavailable" : roms is { } count ? Count(count) : null));
    }

    /// <summary>
    ///  Gets what a place is called, given where a ROM was found.
    /// </summary>
    /// <param name="source">The place's name in <see cref="RomFound"/>.</param>
    /// <returns>Its short name.</returns>
    internal static string NameOf(string source) => source == RomSdkSource.DisplayName
        ? source
        : RomProject.In(source)?.Name ?? new FolderItem(source).Name;

    /// <summary>
    ///  Counts ROMs.
    /// </summary>
    /// <param name="roms">How many there are.</param>
    /// <returns>The words.</returns>
    internal static string Count(int roms) => $"{roms} {(roms == 1 ? "ROM" : "ROMs")}";
}
