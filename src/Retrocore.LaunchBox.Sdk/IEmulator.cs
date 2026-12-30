// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Unbroken.LaunchBox.Plugins.Data;

/// <summary>
///  An emulator that LaunchBox starts games in.
/// </summary>
public interface IEmulator
{
    /// <summary>
    ///  Gets what tells it from the others.
    /// </summary>
    string Id { get; }

    /// <summary>
    ///  Gets or sets its name.
    /// </summary>
    string Title { get; set; }

    /// <summary>
    ///  Gets or sets its program, from LaunchBox's folder when it isn't a full path.
    /// </summary>
    string ApplicationPath { get; set; }

    /// <summary>
    ///  Gets or sets what goes on its command line before the game's file.
    /// </summary>
    string CommandLine { get; set; }

    /// <summary>
    ///  Gets or sets the AutoHotkey script that closes it.
    /// </summary>
    string ExitAutoHotkeyScript { get; set; }

    /// <summary>
    ///  Gets or sets the AutoHotkey script that changes the disk.
    /// </summary>
    string SwapDiscsAutoHotkeyScript { get; set; }

    /// <summary>
    ///  Gets the platforms whose games it starts.
    /// </summary>
    /// <returns>All of them.</returns>
    IEmulatorPlatform[] GetAllEmulatorPlatforms();

    /// <summary>
    ///  Adds a platform.
    /// </summary>
    /// <returns>The new one.</returns>
    IEmulatorPlatform AddNewEmulatorPlatform();
}
