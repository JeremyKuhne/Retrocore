// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  The AppImage the app runs from on Linux, a file whose contents are at another temporary place in each run, where
///  nothing can be written.
/// </summary>
internal static class AppImage
{
    /// <summary>
    ///  Gets the AppImage's file, or null for none.
    /// </summary>
    internal static string? File { get; } = Find(
        Environment.GetEnvironmentVariable("APPIMAGE"),
        Environment.GetEnvironmentVariable("APPDIR"),
        AppContext.BaseDirectory);

    /// <summary>
    ///  Finds the AppImage a program runs from.
    /// </summary>
    /// <param name="file">The file that APPIMAGE names, for what the AppImage starts too.</param>
    /// <param name="contents">The folder that has its contents.</param>
    /// <param name="program">The program's folder.</param>
    /// <returns>The file, or null when the program is not in it.</returns>
    internal static string? Find(string? file, string? contents, string program) =>
        file is { Length: > 0 }
            && contents is { Length: > 0 }
            && program.StartsWith($"{Path.TrimEndingDirectorySeparator(contents)}{Path.DirectorySeparatorChar}", StringComparison.Ordinal)
                ? file
                : null;
}
