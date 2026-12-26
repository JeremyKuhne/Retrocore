// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting.Project;
using System.Text.Json.Nodes;

namespace Retrocore.Hosting;

/// <summary>
///  Chooses a launch's ROMs between MAME's dumps and the SDK's build of the same chips, by one rule for every machine
///  that follows it.
/// </summary>
/// <remarks>
///  <para>
///   The launch's <c>roms</c> option is <c>auto</c> (the default), <c>sdk</c> or <c>dumps</c>. <c>sdk</c> builds the
///   chips from the SDK's sources. Otherwise a non-blank <c>romDirectory</c>, else the machine's variable (such as
///   <c>RETROCORE_C64_ROMS</c>), names the dumps' folder, which must hold them. Without either, the dumps are looked
///   for in the machine's folder in the cache, the one its tests use, such as <c>&lt;cache&gt;/c64-roms/extract</c>,
///   where the cache is <c>RETROCORE_CACHE</c> or <c>~/Retrocore</c>: <c>auto</c> uses them when they load from it
///   and the SDK's build when they do not, as with a folder holding only some of a machine's sets, and <c>dumps</c>
///   refuses the launch without them.
///  </para>
///  <para>
///   The folders the user keeps for every machine (<see cref="WithFolders"/>) come after <c>romDirectory</c> and before
///   the variable: the first that a machine's dumps load from has them, and one that lacks a chip the
///   machine must have, or whose chips can't be read, is passed over.
///  </para>
///  <para>
///   A machine's drives and cards, whose ROMs are not the machine's, look for theirs in <see cref="Folders"/>, the same
///   folders whatever <c>roms</c> says, so <c>roms</c> chooses only the machine's own chips (the Adam's drives are its
///   own: its SDK build has them). The PROM of the Altair's North Star controller, which starts the machine, is chosen by
///   <c>roms</c> too.
///  </para>
/// </remarks>
internal static class LaunchRoms
{
    // The launch arguments the hosts give, which no launch configuration has: the user's folders, and whether the launch
    // only asks if its folder holds the dumps.
    private const string UserFoldersKey = "romFolders";
    private const string AsksKey = "asksForRoms";

    /// <summary>
    ///  Gives a launch the folders the user keeps ROM files in, for any machine.
    /// </summary>
    /// <param name="args">The launch's arguments, which are changed.</param>
    /// <param name="folders">The folders, in the order they are looked in.</param>
    internal static void WithFolders(JsonObject args, IReadOnlyList<string> folders) =>
        args[UserFoldersKey] = new JsonArray([.. folders.Select(folder => (JsonNode)folder)]);

    /// <summary>
    ///  Gets whether a folder holds the dumps a launch must have to use it in place of the SDK's build.
    /// </summary>
    /// <param name="args">The machine's launch configuration.</param>
    /// <param name="folder">The folder.</param>
    /// <param name="launch">Launches the machine, which is stopped once its dumps are found.</param>
    /// <returns>Whether it holds them: false for a machine that has no ROMs.</returns>
    internal static bool Holds(JsonObject args, string folder, Action<JsonObject> launch)
    {
        // As one of the user's folders, so the answer is what a launch with it would do.
        JsonObject asking = (JsonObject)args.DeepClone();
        asking.Remove("roms");
        asking.Remove("romDirectory");
        WithFolders(asking, [folder]);
        asking[AsksKey] = true;
        try
        {
            launch(asking);
            return false;
        }
        catch (RomsFoundException)
        {
            return true;
        }
        catch (Exception exception) when (IsUnreadable(exception))
        {
            return false;
        }
    }

    /// <summary>
    ///  Stops a launch that only asks whether its folder holds the dumps, now that they are found.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <exception cref="RomsFoundException">The launch only asks.</exception>
    internal static void Found(JsonObject args)
    {
        if (args.Bool(AsksKey) == true) { throw new RomsFoundException(); }
    }

    /// <summary>
    ///  Chooses a launch's ROMs.
    /// </summary>
    /// <typeparam name="TRoms">The machine's ROMs.</typeparam>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="variable">The machine's variable, such as <c>RETROCORE_C64_ROMS</c>.</param>
    /// <param name="folder">The machine's folder in the cache, a path under it such as <c>c64-roms/extract</c>.</param>
    /// <param name="load">
    ///  Loads the dumps from a folder, as a full path, throwing <see cref="ArgumentException"/> when a chip is missing or
    ///  cannot be read, as <see cref="Load"/> does.
    /// </param>
    /// <param name="build">Builds the chips from the SDK's sources.</param>
    /// <param name="cache">The cache, or null for <see cref="BootMedia.CacheDirectory"/>.</param>
    /// <param name="holds">
    ///  Whether what loaded from one of the user's folders can take the place of the SDK's build, for a machine whose
    ///  <paramref name="load"/> does without some dumps; or null when all that loads can.
    /// </param>
    /// <returns>The ROMs, and the dumps' folder, or null for the SDK's build.</returns>
    /// <exception cref="ArgumentException">
    ///  <c>roms</c> is not one of its values, or the dumps it calls for are missing.
    /// </exception>
    internal static (TRoms Roms, string? Directory) Choose<TRoms>(
        JsonObject args,
        string variable,
        string folder,
        Func<string, TRoms> load,
        Func<TRoms> build,
        string? cache = null,
        Func<TRoms, bool>? holds = null)
    {
        string mode = args.String("roms") ?? "auto";
        if (mode is not ("auto" or "sdk" or "dumps"))
        {
            throw new ArgumentException("roms must be auto, sdk or dumps.");
        }

        if (mode == "sdk") { return (build(), null); }

        // A blank romDirectory, as ${env:RETROCORE_C64_ROMS} gives when it is not set, names no dumps.
        string? named = NonBlank(args.String("romDirectory"));
        if (named is null)
        {
            foreach (string kept in UserFolders(args))
            {
                TRoms loaded;
                try
                {
                    loaded = load(kept);
                }
                catch (ArgumentException)
                {
                    // It has another machine's, or not all of this one's.
                    continue;
                }

                if (holds?.Invoke(loaded) == false) { continue; }
                Found(args);
                return (loaded, kept);
            }

            if (args.Bool(AsksKey) == true)
            {
                throw new MissingRomsException("The folder doesn't hold the machine's ROMs.");
            }

            named = NonBlank(Environment.GetEnvironmentVariable(variable));
        }

        if (named is not null)
        {
            string full = Path.GetFullPath(named);
            return (load(full), full);
        }

        string cached = Cached(folder, cache);
        if (Directory.Exists(cached))
        {
            if (mode == "dumps") { return (load(cached), cached); }
            try
            {
                return (load(cached), cached);
            }
            catch (ArgumentException)
            {
                // A set the cache's folder does not hold whole: the SDK's build, as with no folder.
            }
        }

        return mode == "dumps"
            ? throw new MissingRomsException(
                $"roms is dumps, but there are none: set romDirectory or {variable}, or put them in {cached}.")
            : (build(), null);
    }

    /// <summary>
    ///  Gets the folders a machine's dumps are looked for in, whichever ROMs it runs: for its drives' and cards' ROMs,
    ///  which sit beside its own in MAME's layout.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="variable">The machine's variable, such as <c>RETROCORE_PET_ROMS</c>.</param>
    /// <param name="folder">
    ///  The machine's folder in the cache, a path under it such as <c>pet-roms/extract</c>, or null when it has none.
    /// </param>
    /// <param name="first">The folder the machine's own dumps came from, which is looked in first, or null.</param>
    /// <param name="cache">The cache, or null for <see cref="BootMedia.CacheDirectory"/>.</param>
    /// <returns>
    ///  A non-blank <c>romDirectory</c> alone; else the user's folders that are there, then the variable's, or without it
    ///  the cache's when it is there. Each is a full path, and is there once.
    /// </returns>
    internal static List<string> Folders(JsonObject args, string variable, string? folder, string? first = null, string? cache = null)
    {
        if (NonBlank(args.String("romDirectory")) is { } only) { return [Path.GetFullPath(only)]; }
        List<string> folders = [.. UserFolders(args)];
        if (args.Bool(AsksKey) == true) { return folders; }
        if (NonBlank(Environment.GetEnvironmentVariable(variable)) is { } named)
        {
            folders.Add(Path.GetFullPath(named));
        }
        else if (folder is not null && Cached(folder, cache) is { } cached && Directory.Exists(cached))
        {
            folders.Add(cached);
        }

        if (first is not null) { folders.Insert(0, first); }
        return [.. folders.Distinct(PathComparer)];
    }

    /// <summary>
    ///  Loads a drive's or a card's dumps from one of the folders they are looked for in, passing over chips that can't be
    ///  read unless the launch names the folder.
    /// </summary>
    /// <typeparam name="TRoms">The dumps.</typeparam>
    /// <param name="folder">The folder.</param>
    /// <param name="named">Whether the launch names it (<see cref="IsNamed"/>).</param>
    /// <param name="load">Loads the dumps, or gives null when the folder has none.</param>
    /// <returns>The dumps, or null to look in the next folder.</returns>
    internal static TRoms? LoadFrom<TRoms>(string folder, bool named, Func<string, TRoms?> load) where TRoms : class
    {
        try
        {
            return load(folder);
        }
        catch (Exception exception) when (!named && IsUnreadable(exception))
        {
            return null;
        }
    }

    /// <summary>
    ///  Gets whether an exception says that a folder's dumps are missing, the wrong size or can't be read.
    /// </summary>
    /// <param name="exception">The exception.</param>
    /// <returns>Whether it does.</returns>
    internal static bool IsUnreadable(Exception exception) =>
        exception is ArgumentException or InvalidDataException or IOException or UnauthorizedAccessException;

    /// <summary>
    ///  Gets whether a launch names a folder of dumps, in <c>romDirectory</c> or the machine's variable, so that a chip in
    ///  it that can't be read refuses the launch rather than being passed over.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="variable">The machine's variable, such as <c>RETROCORE_PET_ROMS</c>.</param>
    /// <param name="folder">The folder, as <see cref="Choose"/> or <see cref="Folders"/> gives it.</param>
    /// <returns>Whether it is named, rather than only one of the user's or the cache's.</returns>
    internal static bool IsNamed(JsonObject args, string variable, string folder) =>
        NonBlank(args.String("romDirectory")) is not null
            || (NonBlank(Environment.GetEnvironmentVariable(variable)) is { } named
                && string.Equals(Path.GetFullPath(named), folder, LaunchMedia.PathComparison));

    /// <summary>
    ///  Loads dumps, turning a chip that is missing or cannot be read into the <see cref="ArgumentException"/> that
    ///  <see cref="Choose"/> falls back from.
    /// </summary>
    /// <typeparam name="TRoms">The machine's ROMs.</typeparam>
    /// <param name="load">Loads the dumps.</param>
    /// <param name="needs">What the folder needs, for the message, such as <c>MAME's c64 ROM set</c>.</param>
    /// <returns>The ROMs.</returns>
    /// <exception cref="ArgumentException">
    ///  A chip is missing (<c>... is missing; romDirectory needs ...</c>), or cannot be read (<c>romDirectory's chips
    ///  cannot be read: ...</c>), as a folder that is not there, or a chip of the wrong size, cannot.
    /// </exception>
    internal static TRoms Load<TRoms>(Func<TRoms> load, string needs)
    {
        try
        {
            return load();
        }
        catch (FileNotFoundException exception)
        {
            string chip = exception.FileName is { } file ? Path.GetFileName(file) : "A chip";
            throw new MissingRomsException($"{chip} is missing; romDirectory needs {needs}.", exception);
        }
        catch (DirectoryNotFoundException exception)
        {
            throw new MissingRomsException($"romDirectory's chips cannot be read: {exception.Message}", exception);
        }
        catch (Exception exception)
            when (exception is IOException or UnauthorizedAccessException or InvalidDataException
                // A chip of the wrong size, as the ROMs' constructors check them.
                || exception is ArgumentException { ParamName: not null })
        {
            throw new ArgumentException($"romDirectory's chips cannot be read: {exception.Message}", exception);
        }
    }

    /// <summary>
    ///  Gets the user's folders that are there, as full paths.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>The folders, in the order they are looked in.</returns>
    internal static IEnumerable<string> UserFolders(JsonObject args) => (args.Array(UserFoldersKey) ?? [])
        .Select(folder => Path.GetFullPath((string?)folder ?? ""))
        .Where(Directory.Exists);

    private static StringComparer PathComparer => StringComparer.FromComparison(LaunchMedia.PathComparison);

    // A path under the cache, such as c64-roms/extract, with the platform's separators.
    private static string Cached(string folder, string? cache) =>
        Path.GetFullPath(Path.Join(cache ?? BootMedia.CacheDirectory, folder));

    private static string? NonBlank(string? value) => string.IsNullOrWhiteSpace(value) ? null : value;
}
