// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A source that this copy of Retrocore's SDK doesn't have, as <c>sdk/RomSources.props</c> can leave a ROM's out, so the
///  ROM can't be built and its own file is needed.
/// </summary>
/// <param name="path">The source's path in the SDK's folder.</param>
internal sealed class MissingSourceException(string path) : FileNotFoundException(
    $"This copy of Retrocore can't build a ROM the machine needs, as it has no source of it ({NameOf(path)}). "
        + "Put the ROM's own file with the machine's other dumps, or name it with the option for it, where the machine takes one.",
    path)
{
    /// <summary>
    ///  Gets the source's path under the SDK's folder, such as <c>Roms/Apple1/WozMonitor.asm</c>.
    /// </summary>
    internal string SdkName { get; } = NameOf(path);

    private static string NameOf(string path) => Path.GetRelativePath(SdkModules.SdkDirectory, path).Replace('\\', '/');
}
