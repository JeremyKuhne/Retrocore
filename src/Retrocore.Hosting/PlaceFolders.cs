// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  The special folders and variables <see cref="RetrocorePlaces"/> works the places out from, so a test can give it
///  another system's.
/// </summary>
/// <param name="ApplicationData">The roaming application data folder.</param>
/// <param name="LocalApplicationData">The local application data folder.</param>
/// <param name="Documents">The user's Documents folder, which need not be there.</param>
/// <param name="UserProfile">The user's profile, or home, folder.</param>
/// <param name="Variable">Gets an environment variable, or null when it is not set.</param>
/// <param name="FolderExists">Gets whether a folder is there.</param>
internal sealed record PlaceFolders(
    string ApplicationData,
    string LocalApplicationData,
    string Documents,
    string UserProfile,
    Func<string, string?> Variable,
    Func<string, bool> FolderExists)
{
    /// <summary>
    ///  Gets this system's folders, unverified, with this process's variables, read each time they are asked for.
    /// </summary>
    internal static PlaceFolders System { get; } = new(
        Folder(Environment.SpecialFolder.ApplicationData),
        Folder(Environment.SpecialFolder.LocalApplicationData),
        Folder(Environment.SpecialFolder.MyDocuments),
        Folder(Environment.SpecialFolder.UserProfile),
        Environment.GetEnvironmentVariable,
        Directory.Exists);

    // A special folder's path, whether or not it is there.
    private static string Folder(Environment.SpecialFolder folder) =>
        Environment.GetFolderPath(folder, Environment.SpecialFolderOption.DoNotVerify);
}
