// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Desktop;

/// <summary>
///  What the system's file manager is called.
/// </summary>
internal static class FileManager
{
    /// <summary>
    ///  Gets the menu item that opens a folder in it. Linux has no one file manager, and Ubuntu's is called Files.
    /// </summary>
    internal static string Open { get; } = OperatingSystem.IsWindows()
        ? "Open in File Explorer"
        : OperatingSystem.IsMacOS() ? "Open in Finder" : "Open Containing Folder";
}
