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
    /// <param name="part">The image's name in the file, for an archive with several, or null.</param>
    /// <returns>
    ///  The machine file and whether the game's file has other contents than it had then, or null for a game that is new.
    /// </returns>
    /// <exception cref="IOException">The moved file's path cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal (string Path, bool Changed)? Find(string image, string model, string? part = null)
    {
        // A machine whose first start never got as far as copies of its images still names them where they were, so it is
        // not gone back to once the file moves.
        List<(string Path, LaunchedGame Game)> every =
            [.. All().Where(machine => machine.Game.Media is not null || LibraryFile.PathComparer.Equals(machine.Game.Image, image))];

        List<(string Path, LaunchedGame Game)> machines =
            [.. every.Where(machine => !machine.Game.Retired && machine.Game.Model == model && machine.Game.Part == part)];

        string? sha256 = DiskList.HashOf(image);
        foreach ((string path, LaunchedGame game) in machines)
        {
            if (LibraryFile.PathComparer.Equals(game.Image, image))
            {
                return (path, sha256 is not null && game.Sha256 is not null && game.Sha256 != sha256);
            }
        }

        // One of the same name first, as two games' files with the same contents may have moved.
        string name = Path.GetFileName(image);
        (string? moved, LaunchedGame? its) = machines
            .Where(machine => sha256 is not null && machine.Game.Sha256 == sha256 && !File.Exists(machine.Game.Image))
            .OrderByDescending(machine => LibraryFile.PathComparer.Equals(Path.GetFileName(machine.Game.Image), name))
            .FirstOrDefault();

        if (moved is null || its is null) { return null; }

        // The file's other machines too, whichever the model, so each can still be gone back to or used again.
        foreach ((string path, LaunchedGame game) in every)
        {
            if (LibraryFile.PathComparer.Equals(game.Image, its.Image))
            {
                Change(path, before => before with { Image = image });
            }
        }

        return (moved, false);
    }

    /// <summary>
    ///  Gets whether a machine never got its copies of a game's disks and still names other files to copy than the list
    ///  does now, as when the list was corrected after a first start that failed. It has nothing of the game's to go back to.
    /// </summary>
    /// <param name="path">The machine file.</param>
    /// <param name="disks">The full paths of the game's disks now, or null for a game on one.</param>
    /// <returns>True when it does.</returns>
    /// <exception cref="InvalidDataException">The file cannot be read as a machine file.</exception>
    /// <exception cref="IOException">The file cannot be read.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static bool IsOutdated(string path, IReadOnlyList<string>? disks) =>
        disks is not null
            && MachineFile.Read(path).Launched is { Media: null } game
            && !disks.SequenceEqual(game.Disks ?? [], LibraryFile.PathComparer);

    /// <summary>
    ///  Makes the machine of a game.
    /// </summary>
    /// <param name="image">The full path of the file the launcher gave.</param>
    /// <param name="model">The catalog machine it starts in.</param>
    /// <param name="configuration">The launch configuration that starts the game.</param>
    /// <param name="part">The image's name in the file, for an archive with several, or null.</param>
    /// <param name="disks">The full paths of a game's disks in order when it has several, or null.</param>
    /// <returns>The machine file.</returns>
    /// <exception cref="ArgumentException">The configuration is not a machine the catalog has.</exception>
    /// <exception cref="IOException">The file cannot be written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal string Create(string image, string model, JsonObject configuration, string? part = null, IReadOnlyList<string>? disks = null)
    {
        JsonObject args = LaunchSetup.Of(configuration);
        args["name"] = Path.GetFileNameWithoutExtension(PackedImage.PlainPath(part is null ? image : ArchivedImages.FileName(part)));
        args["folder"] = Folder;
        args[LaunchedGame.Key] = new LaunchedGame(image, model, DiskList.HashOf(image), part, Disks: disks).ToJson();
        JsonObject made = new MachineLibrary(places).Create(args);
        return Path.GetFullPath(made.String("path") ?? throw new IOException("The machine was not made."));
    }

    /// <summary>
    ///  Has the game go on in its machine though its file has other contents now, which are not asked about again.
    /// </summary>
    /// <param name="path">The machine file.</param>
    /// <param name="image">The game's file.</param>
    /// <exception cref="InvalidDataException">The file cannot be read as a machine file.</exception>
    /// <exception cref="IOException">The file cannot be read or written.</exception>
    /// <exception cref="UnauthorizedAccessException">Likewise.</exception>
    internal static void KeepPlaying(string path, string image) =>
        Change(path, game => game with { Sha256 = DiskList.HashOf(image) ?? game.Sha256 });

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
                && its.Part == game.Part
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
