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
///   A machine's drives, whose ROMs are not the machine's, look for theirs in <see cref="Folder"/>, the same folders
///   whatever <c>roms</c> says, so <c>roms</c> chooses only the machine's own chips (the Adam's drives are its own:
///   its SDK build has them).
///  </para>
/// </remarks>
internal static class LaunchRoms
{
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
        string? cache = null)
    {
        string mode = args.String("roms") ?? "auto";
        if (mode is not ("auto" or "sdk" or "dumps"))
        {
            throw new ArgumentException("roms must be auto, sdk or dumps.");
        }

        if (mode == "sdk") { return (build(), null); }

        // A blank romDirectory, as ${env:RETROCORE_C64_ROMS} gives when it is not set, names no dumps.
        string? named = NonBlank(args.String("romDirectory")) ?? NonBlank(Environment.GetEnvironmentVariable(variable));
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
    ///  Gets the folder a machine's dumps are looked for in, whichever ROMs it runs: for its drives' ROMs, which sit
    ///  beside its own in MAME's layout.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="variable">The machine's variable, such as <c>RETROCORE_PET_ROMS</c>.</param>
    /// <param name="folder">The machine's folder in the cache, a path under it such as <c>pet-roms/extract</c>.</param>
    /// <param name="cache">The cache, or null for <see cref="BootMedia.CacheDirectory"/>.</param>
    /// <returns>
    ///  A non-blank <c>romDirectory</c>, else the variable, else the cache's folder when it is there, as a full path;
    ///  else null.
    /// </returns>
    internal static string? Folder(JsonObject args, string variable, string folder, string? cache = null)
    {
        string? named = NonBlank(args.String("romDirectory")) ?? NonBlank(Environment.GetEnvironmentVariable(variable));
        if (named is not null) { return Path.GetFullPath(named); }
        string cached = Cached(folder, cache);
        return Directory.Exists(cached) ? cached : null;
    }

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

    // A path under the cache, such as c64-roms/extract, with the platform's separators.
    private static string Cached(string folder, string? cache) =>
        Path.GetFullPath(Path.Join(cache ?? BootMedia.CacheDirectory, folder));

    private static string? NonBlank(string? value) => string.IsNullOrWhiteSpace(value) ? null : value;
}
