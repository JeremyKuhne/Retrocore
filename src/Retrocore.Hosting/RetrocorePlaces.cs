// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Where Retrocore keeps its files on this PC, the one answer every host gives: the roaming settings file, local
///  data, the default data folder and the cache.
/// </summary>
/// <remarks>
///  <para>
///   Each place comes from a special folder, and a variable of its own moves it, as the tests move local data and
///   the cache; a variable that is set but empty means the place's default. The folders are asked for without
///   verifying them, as .NET otherwise gives an empty path for a folder that is not there. A folder the system cannot
///   name at all, as Windows cannot when a profile is not loaded, still comes back empty; the temporary folder stands
///   in for it, so an empty folder never makes a place relative to the working folder:
///  </para>
///  <para>
///   <b>Settings</b>: <c>Retrocore\settings.json</c> in the roaming application data, <c>%APPDATA%</c> on Windows,
///   <c>~/Library/Application Support</c> on macOS and <c>~/.config</c> on Linux. <c>RETROCORE_SETTINGS</c> names
///   the file.
///  </para>
///  <para>
///   <b>Local data</b>: <c>Retrocore</c> in the local application data, <c>%LOCALAPPDATA%</c> on Windows,
///   <c>~/Library/Application Support</c> on macOS and <c>~/.local/share</c> on Linux. <c>RETROCORE_LOCAL_DATA</c>
///   names the folder.
///  </para>
///  <para>
///   <b>The default data folder</b>: <c>Retrocore</c> in the user's Documents, or in the user's profile folder when
///   there is no Documents folder, as a Linux account can have none. <c>RETROCORE_DATA_FOLDER</c> names it.
///  </para>
///  <para>
///   <b>The cache</b> of fetched ROM dumps, test images and the SDK's boot media: <c>Retrocore</c> in the user's
///   profile folder. <c>RETROCORE_CACHE</c> names it.
///  </para>
///  <para>
///   <c>locations.json</c>, in local data, adds data folders and libraries (<see cref="Locations"/>).
///  </para>
/// </remarks>
/// <param name="folders">The special folders and variables the places come from.</param>
internal sealed class RetrocorePlaces(PlaceFolders folders)
{
    /// <summary>
    ///  The variable that names the roaming settings file.
    /// </summary>
    internal const string SettingsVariable = "RETROCORE_SETTINGS";

    /// <summary>
    ///  The variable that names the local data folder.
    /// </summary>
    internal const string LocalDataVariable = "RETROCORE_LOCAL_DATA";

    /// <summary>
    ///  The variable that names the default data folder.
    /// </summary>
    internal const string DataFolderVariable = "RETROCORE_DATA_FOLDER";

    /// <summary>
    ///  The variable that names the cache.
    /// </summary>
    internal const string CacheVariable = "RETROCORE_CACHE";

    /// <summary>
    ///  Gets the places of this PC's user, from the system's special folders and this process's variables.
    /// </summary>
    internal static RetrocorePlaces Current { get; } = new(PlaceFolders.System);

    /// <summary>
    ///  Gets the special folders and variables the places come from.
    /// </summary>
    internal PlaceFolders Folders => folders;

    /// <summary>
    ///  Gets the roaming settings file, which both hosts share.
    /// </summary>
    internal string Settings =>
        Variable(SettingsVariable) ?? Path.Join(Special(folders.ApplicationData), "Retrocore", "settings.json");

    /// <summary>
    ///  Gets the local data folder: the recovery journal, the media history, the backups and the image locks.
    /// </summary>
    internal string LocalData =>
        Variable(LocalDataVariable) ?? Path.Join(Special(folders.LocalApplicationData), "Retrocore");

    /// <summary>
    ///  Gets the default data folder: <c>RETROCORE_DATA_FOLDER</c> if it is set, else <c>Retrocore</c> in Documents or
    ///  the profile folder. <see cref="Describe"/> gives the default data folder, which <c>locations.json</c> can name
    ///  when the variable does not.
    /// </summary>
    internal string DataFolder => Variable(DataFolderVariable)
        ?? Path.Join(
            folders.Documents is { Length: > 0 } documents && folders.FolderExists(documents)
                ? documents
                : Special(folders.UserProfile),
            "Retrocore");

    /// <summary>
    ///  Gets the cache of fetched ROM dumps, test images and the SDK's boot media.
    /// </summary>
    internal string Cache => Variable(CacheVariable) ?? Path.Join(Special(folders.UserProfile), "Retrocore");

    /// <summary>
    ///  Gets <c>locations.json</c>, in local data.
    /// </summary>
    internal string LocationsFile => Path.Join(LocalData, "locations.json");

    /// <summary>
    ///  Gets the default data folder, where new machines go: <c>RETROCORE_DATA_FOLDER</c>, else the one
    ///  <c>locations.json</c> marks as the default, else <see cref="DataFolder"/>.
    /// </summary>
    /// <param name="locations">The PC's <c>locations.json</c>.</param>
    /// <returns>The folder, which need not be there yet.</returns>
    internal string DefaultDataFolder(Locations locations) => Variable(DataFolderVariable)
        ?? locations.DataFolders.FirstOrDefault(folder => folder.IsDefault)?.Path
        ?? DataFolder;

    /// <summary>
    ///  Gets whether <c>RETROCORE_DATA_FOLDER</c> names the default data folder, whatever <c>locations.json</c> marks.
    /// </summary>
    internal bool DefaultDataFolderIsSet => Variable(DataFolderVariable) is not null;

    /// <summary>
    ///  Answers the language server's <c>retrocore/places</c>: each place, and the data folders and libraries
    ///  <c>locations.json</c> names.
    /// </summary>
    /// <returns>
    ///  <c>settings</c>, <c>localData</c>, <c>cache</c> and <c>locations</c> (the file); <c>dataFolder</c>, the
    ///  default data folder, which is <c>RETROCORE_DATA_FOLDER</c>, else the one <c>locations.json</c> marks as the
    ///  default, else <see cref="DataFolder"/>; and <c>dataFolders</c> and <c>libraries</c> as <c>locations.json</c>
    ///  gives them.
    ///  A <c>locations.json</c> that cannot be read gives none, and <c>locationsError</c> says why.
    /// </returns>
    internal JsonObject Describe()
    {
        JsonObject answer = new()
        {
            ["settings"] = Settings,
            ["localData"] = LocalData,
            ["cache"] = Cache,
            ["locations"] = LocationsFile,
        };

        Locations locations;
        try
        {
            locations = Locations.Load(LocationsFile);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException)
        {
            locations = new Locations();
            answer["locationsError"] = exception.Message;
        }

        answer["dataFolder"] = DefaultDataFolder(locations);

        answer["dataFolders"] = new JsonArray([.. locations.DataFolders.Select(folder => (JsonNode)folder.ToJson())]);
        answer["libraries"] = new JsonArray([.. locations.Libraries.Select(library => (JsonNode)library.ToJson())]);
        return answer;
    }

    // A special folder, or the temporary folder when the system has none, as Path.Join would otherwise make the place
    // relative to the working folder.
    private static string Special(string folder) => folder is { Length: > 0 } ? folder : Path.GetTempPath();

    // A variable's value, or null when it is not set or is empty, which means the place's default.
    private string? Variable(string name) => folders.Variable(name) is { Length: > 0 } value ? value : null;
}
