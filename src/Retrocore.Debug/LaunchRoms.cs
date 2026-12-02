// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Debug.Project;
using System.Text.Json.Nodes;

namespace Retrocore.Debug;

/// <summary>
///  Chooses a launch's ROMs between MAME's dumps and the SDK's build of the same chips, by one rule for every machine
///  that follows it: the PET, the VIC-20 and the 64.
/// </summary>
/// <remarks>
///  <para>
///   The launch's <c>roms</c> option is <c>auto</c> (the default), <c>sdk</c> or <c>dumps</c>. <c>sdk</c> builds the
///   chips from the SDK's sources. Otherwise a non-blank <c>romDirectory</c>, else the machine's variable (such as
///   <c>RETROCORE_C64_ROMS</c>), names the dumps' folder, which must hold them. Without either, the dumps are looked
///   for in the machine's folder in the cache, <c>&lt;cache&gt;/&lt;machine&gt;-roms/extract</c>, where the cache is
///   <c>RETROCORE_CACHE</c> or <c>~/Retrocore</c>: <c>auto</c> uses them when they load from it and the SDK's build
///   when they do not, and <c>dumps</c> refuses the launch without them.
///  </para>
///  <para>
///   A machine's drives, whose ROMs are not the machine's, look for theirs in <see cref="Folder"/>, the same folders
///   whatever <c>roms</c> says, so <c>roms</c> chooses only the machine's own chips.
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
    /// <param name="folder">The machine's folder in the cache, such as <c>c64-roms</c>.</param>
    /// <param name="load">
    ///  Loads the dumps from a folder, as a full path, throwing <see cref="ArgumentException"/> when a chip is missing.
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

        string cached = Path.Join(cache ?? BootMedia.CacheDirectory, folder, "extract");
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
            ? throw new ArgumentException(
                $"roms is dumps, but there are none: set romDirectory or {variable}, or put them in {cached}.")
            : (build(), null);
    }

    /// <summary>
    ///  Gets the folder a machine's dumps are looked for in, whichever ROMs it runs: for its drives' ROMs, which sit
    ///  beside its own in MAME's layout.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="variable">The machine's variable, such as <c>RETROCORE_PET_ROMS</c>.</param>
    /// <param name="folder">The machine's folder in the cache, such as <c>pet-roms</c>.</param>
    /// <param name="cache">The cache, or null for <see cref="BootMedia.CacheDirectory"/>.</param>
    /// <returns>
    ///  A non-blank <c>romDirectory</c>, else the variable, else the cache's folder when it is there, as a full path;
    ///  else null.
    /// </returns>
    internal static string? Folder(JsonObject args, string variable, string folder, string? cache = null)
    {
        string? named = NonBlank(args.String("romDirectory")) ?? NonBlank(Environment.GetEnvironmentVariable(variable));
        if (named is not null) { return Path.GetFullPath(named); }
        string cached = Path.Join(cache ?? BootMedia.CacheDirectory, folder, "extract");
        return Directory.Exists(cached) ? cached : null;
    }

    private static string? NonBlank(string? value) => string.IsNullOrWhiteSpace(value) ? null : value;
}
