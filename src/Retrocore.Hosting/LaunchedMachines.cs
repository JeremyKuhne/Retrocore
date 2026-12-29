// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Hosting;

/// <summary>
///  The machines of games started from a launcher, such as ES-DE: one for each game and model, in local data's
///  <c>Launched\Machines</c>, that the game goes back to each time.
/// </summary>
/// <remarks>
///  <para>
///   They are apart from the recent quick starts, so they neither push those out nor go when newer ones come. Each has a
///   folder of its own, as a saved machine does, with its copies of the game's disks.
///  </para>
/// </remarks>
/// <param name="places">The user's places.</param>
internal sealed class LaunchedMachines(RetrocorePlaces places)
{
    /// <summary>
    ///  Gets the folder that holds the machines' folders.
    /// </summary>
    internal string Folder { get; } = Path.GetFullPath(Path.Join(places.LocalData, "Launched", "Machines"));

    /// <summary>
    ///  Gets whether a machine file is one of these.
    /// </summary>
    /// <param name="path">The machine file.</param>
    /// <returns>True when it is.</returns>
    internal bool Has(string path) => MediaLibrary.Inside(Folder, Path.GetFullPath(path)) is not null;

    /// <summary>
    ///  Finds the machine a game goes back to: the one its file was started in, or, when that file has moved, the one
    ///  started from the same contents, which then has the file's new path.
    /// </summary>
    /// <param name="image">The full path of the file the launcher gave.</param>
    /// <param name="model">The catalog machine it starts in.</param>
    /// <returns>
    ///  The machine file and whether the game's file has other contents than it had then, or null for a game that is new.
    /// </returns>
    /// <exception cref="IOException">The moved file's path cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal (string Path, bool Changed)? Find(string image, string model)
    {
        List<(string Path, LaunchedGame Game)> machines = [.. All().Where(machine => !machine.Game.Retired && machine.Game.Model == model)];
        string? sha256 = ImageHashes.Of(image);
        foreach ((string path, LaunchedGame game) in machines)
        {
            if (LibraryFile.PathComparer.Equals(game.Image, image))
            {
                return (path, sha256 is not null && game.Sha256 is not null && game.Sha256 != sha256);
            }
        }

        foreach ((string path, LaunchedGame game) in machines)
        {
            if (sha256 is not null && game.Sha256 == sha256 && !File.Exists(game.Image))
            {
                Change(path, before => before with { Image = image });
                return (path, false);
            }
        }

        return null;
    }

    /// <summary>
    ///  Makes the machine of a game.
    /// </summary>
    /// <param name="image">The full path of the file the launcher gave.</param>
    /// <param name="model">The catalog machine it starts in.</param>
    /// <param name="configuration">The launch configuration that starts the game.</param>
    /// <returns>The machine file.</returns>
    /// <exception cref="ArgumentException">The configuration is not a machine the catalog has.</exception>
    /// <exception cref="IOException">The file cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal string Create(string image, string model, JsonObject configuration)
    {
        JsonObject args = LaunchSetup.Of(configuration);
        args["name"] = Path.GetFileNameWithoutExtension(PackedImage.PlainPath(image));
        args["folder"] = Folder;
        args[LaunchedGame.Key] = new LaunchedGame(image, model, ImageHashes.Of(image)).ToJson();
        JsonObject made = new MachineLibrary(places).Create(args);
        return Path.GetFullPath(made.String("path") ?? throw new IOException("The machine was not made."));
    }

    /// <summary>
    ///  Has the game start in a new machine the next time. This one stays, with what was saved on its disks.
    /// </summary>
    /// <param name="path">The machine file.</param>
    /// <exception cref="InvalidDataException">The file cannot be read as a machine file.</exception>
    /// <exception cref="IOException">The file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static void Retire(string path) => Change(path, game => game with { Retired = true });

    /// <summary>
    ///  Has the game go back to this machine the next time, in place of any made since.
    /// </summary>
    /// <param name="path">The machine file.</param>
    /// <exception cref="InvalidDataException">The file cannot be read as a machine file.</exception>
    /// <exception cref="IOException">The file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal void Restore(string path)
    {
        if (MachineFile.Read(path).Launched is not { } game) { return; }
        foreach ((string other, LaunchedGame its) in All())
        {
            if (!its.Retired
                && its.Model == game.Model
                && LibraryFile.PathComparer.Equals(its.Image, game.Image)
                && !LibraryFile.PathComparer.Equals(other, path))
            {
                Retire(other);
            }
        }

        Change(path, before => before with { Retired = false });
    }

    /// <summary>
    ///  Changes what a machine file says of its game.
    /// </summary>
    /// <param name="path">The machine file.</param>
    /// <param name="change">The change.</param>
    /// <exception cref="InvalidDataException">The file cannot be read as a machine file.</exception>
    /// <exception cref="IOException">The file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static void Change(string path, Func<LaunchedGame, LaunchedGame> change)
    {
        MachineFile file = MachineFile.Read(path);
        if (file.Launched is not { } game) { return; }
        file.Launched = change(game);
        file.Save(path);
    }

    // The machines and their games. One that cannot be read is left out: the Machine Library says why.
    private IEnumerable<(string Path, LaunchedGame Game)> All()
    {
        foreach (string path in MachineLibrary.FilesIn(Folder))
        {
            LaunchedGame? game = null;
            try
            {
                game = MachineFile.Read(path).Launched;
            }
            catch (Exception exception) when (exception is InvalidDataException or IOException or UnauthorizedAccessException)
            {
            }

            if (game is not null) { yield return (path, game); }
        }
    }
}
