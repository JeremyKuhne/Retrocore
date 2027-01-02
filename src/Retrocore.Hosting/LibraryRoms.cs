// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting.Roms;

namespace Retrocore.Hosting;

/// <summary>
///  The ROMs that a machine and what is in it have from the ROM library.
/// </summary>
internal sealed class LibraryRoms
{
    private readonly RomSelector _selector;
    private readonly List<RomSelection> _selections = [];

    private LibraryRoms(RomSelector selector) => _selector = selector;

    /// <summary>
    ///  Gets a launch's.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <returns>
    ///  It, or null when the launch names its ROMs the old way, by <c>roms</c> as text or a <c>romDirectory</c>.
    /// </returns>
    internal static LibraryRoms? For(JsonObject args)
    {
        string? sources = args.FullPath("sdkRoms");
        return SelectorFor(args, SdkRoms.Builder(sources), name => SdkRoms.HasSources(name, sources)) is { } selector
            ? new(selector)
            : null;
    }

    /// <summary>
    ///  Gets what chooses a launch's ROMs.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="build">Builds one of the SDK's ROMs by its name.</param>
    /// <param name="hasSources">Gets whether the SDK has the sources of one.</param>
    /// <returns>It, or null when the launch names its ROMs the old way.</returns>
    internal static RomSelector? SelectorFor(JsonObject args, Func<string, byte[]> build, Func<string, bool> hasSources)
    {
        bool isOld = args["roms"] is not (null or JsonObject) || !string.IsNullOrWhiteSpace(args.String("romDirectory"));
        if (isOld) { return null; }
        bool isOwn = args.FullPath("sdkRoms") is not null || SdkModules.DefaultDirectory is not null;
        return new(LaunchRoms.Catalog(args), args.Object("roms"), [.. LaunchRoms.Places(args).Select(Source)]);

        IRomSource Source(RomPlace place) => place.Path is { } path
            ? new RomFolderSource(path, RomScanner.BuiltIn)
            : new RomSdkSource(build, isOwn, hasSources);
    }

    /// <summary>
    ///  Gets the known ROMs and sets.
    /// </summary>
    internal RomCatalog Catalog => _selector.Catalog;

    /// <summary>
    ///  Gets the ROMs chosen, the machine's own first.
    /// </summary>
    internal IReadOnlyList<RomSelection> Selections => _selections;

    /// <summary>
    ///  Chooses the ROMs of the machine or of something in it.
    /// </summary>
    /// <param name="args">The launch's arguments.</param>
    /// <param name="id">Its id in the library.</param>
    /// <param name="slot">The slot or device number it is at, or null.</param>
    /// <param name="usual">The set it has when none is chosen, or null for its own default.</param>
    /// <returns>The choice.</returns>
    /// <exception cref="MissingRomsException">One is missing, and the launch doesn't allow that.</exception>
    /// <exception cref="RomsFoundException">The launch only asks for them, and they are there.</exception>
    internal RomSelection Choose(JsonObject args, string id, int? slot = null, string? usual = null)
    {
        RomSelection chosen = _selector.Select(id, slot, usual);
        LaunchRoms.Require(args, chosen);
        _selections.Add(chosen);
        return chosen;
    }

    /// <summary>
    ///  Names a piece of hardware's set and ROMs, for the Machine view's row.
    /// </summary>
    /// <param name="roms">The ROMs.</param>
    /// <returns>The row's text.</returns>
    internal static string Describe(RomSelection roms) =>
        $"{roms.Set.Name}: {string.Join(", ", roms.Chips.Select(chip => chip.Name ?? "empty"))}";

    /// <summary>
    ///  Says where they come from, for the same row.
    /// </summary>
    internal const string Origin = "The set the machine has from the ROM library; the launch's roms option chooses it and each chip.";
}
