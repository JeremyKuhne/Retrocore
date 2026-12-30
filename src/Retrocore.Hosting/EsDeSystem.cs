// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Hosting;

/// <summary>
///  A system of ES-DE's whose games Retrocore can start.
/// </summary>
/// <param name="Name">Its short name, such as <c>apple2</c>.</param>
/// <param name="FullName">The name ES-DE shows.</param>
/// <param name="Folder">The folder its games are in, or null when it has no path that is known here.</param>
/// <param name="Extensions">The extensions, with dots, of the files that it can list and Retrocore starts.</param>
/// <param name="Added">Whether Retrocore is one of its emulators.</param>
/// <param name="IsDefault">Whether Retrocore starts its games unless the person picks another emulator.</param>
internal sealed record EsDeSystem(
    string Name,
    string FullName,
    string? Folder,
    IReadOnlySet<string> Extensions,
    bool Added,
    bool IsDefault);
