// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  A user of Retrocore Desktop of a test's own: their settings, and the places their machines are in, with their own
///  roaming settings, local data (the app's <c>desktop.json</c> and the recent quick starts) and default data folder.
///  The recovery journals are the test run's (<see cref="TestLocalData"/>), as <see cref="RecoveryJournal.Root"/> is.
/// </summary>
/// <param name="Settings">The app's settings, in the user's roaming settings file.</param>
/// <param name="Places">The user's places.</param>
internal sealed record DesktopUser(DesktopSettings Settings, RetrocorePlaces Places)
{
    /// <summary>
    ///  Makes a user whose folders are in a folder of their own.
    /// </summary>
    /// <param name="parent">The folder to make the user's in.</param>
    /// <returns>The user.</returns>
    internal static DesktopUser In(string parent)
    {
        string root = Path.Join(parent, $"user-{Guid.NewGuid():N}");
        RetrocorePlaces places = new(new PlaceFolders(
            Path.Join(root, "Roaming"),
            Path.Join(root, "Local"),
            Path.Join(root, "Documents"),
            root,
            _ => null,
            Directory.Exists));

        return new DesktopUser(DesktopSettings.Load(places.Settings), places);
    }

    /// <summary>
    ///  Gets the machines the app keeps for the user, read again, as the app's next start reads them.
    /// </summary>
    internal DesktopMachines Machines => DesktopMachines.Load(Places);
}
