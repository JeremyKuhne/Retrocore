// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;

namespace Retrocore.Hosting;

/// <summary>
///  Verified packaged assemblies that compatible Apple II launches can reuse on the same connection.
/// </summary>
/// <param name="directory">The packaged directory of the Apple II's ROM sources.</param>
/// <param name="model">The launched Apple II model.</param>
/// <param name="autostart">Whether the II uses its Autostart Monitor.</param>
internal sealed class Apple2LaunchRomSources(string directory, Apple2Model model, bool autostart)
{
    /// <summary>
    ///  Gets the handoff for native AppleSoft, whose shared modules are beside the Apple II's folder.
    /// </summary>
    internal PackagedRomAssembly AppleSoft { get; } = new(
        Path.GetDirectoryName(Path.TrimEndingDirectorySeparator(directory)) ?? directory,
        new OverlayBaseResolver(Path.Join(directory, "..", "Microsoft6502Basic")));

    /// <summary>
    ///  Gets the handoff for the Monitor.
    /// </summary>
    internal PackagedRomAssembly Monitor { get; } = new(directory, new SdkSourceResolver());

    /// <summary>
    ///  Gets the handoff for the 1983 DOS 3.3 runtime image.
    /// </summary>
    internal PackagedRomAssembly Dos33From1983 { get; } = new(directory, new SdkSourceResolver());

    /// <summary>
    ///  Gets the handoff for the 1980 DOS 3.3 runtime image.
    /// </summary>
    internal PackagedRomAssembly Dos33From1980 { get; } = new(directory, new SdkSourceResolver());

    /// <summary>
    ///  Gets the handoff for the DOS 3.2 runtime image.
    /// </summary>
    internal PackagedRomAssembly Dos32 { get; } = new(directory, new SdkSourceResolver());

    /// <summary>
    ///  Gets whether another request selects the same SDK sources and ROM variants.
    /// </summary>
    /// <param name="root">The requested ROM source directory.</param>
    /// <param name="requestedModel">The requested Apple II model.</param>
    /// <param name="requestedAutostart">Whether the II uses its Autostart Monitor.</param>
    /// <param name="source">The requested AppleSoft listing.</param>
    /// <returns>Whether the ROM assemblies can be considered for reuse.</returns>
    internal bool Matches(string root, Apple2Model requestedModel, bool requestedAutostart, BasicSourceKind source)
    {
        bool sameVariant = model == requestedModel && autostart == requestedAutostart;
        return sameVariant && source == BasicSourceKind.Native && string.Equals(directory, root, StringComparison.Ordinal);
    }
}
