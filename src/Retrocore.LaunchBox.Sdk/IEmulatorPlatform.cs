// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Unbroken.LaunchBox.Plugins.Data;

/// <summary>
///  A platform whose games an emulator starts.
/// </summary>
public interface IEmulatorPlatform
{
    /// <summary>
    ///  Gets or sets the platform's name.
    /// </summary>
    string Platform { get; set; }

    /// <summary>
    ///  Gets or sets what goes on the command line for its games, in place of the emulator's own.
    /// </summary>
    string? CommandLine { get; set; }

    /// <summary>
    ///  Gets or sets whether its games start in this emulator unless another is chosen.
    /// </summary>
    bool IsDefault { get; set; }

    /// <summary>
    ///  Gets or sets whether a game on several disks starts from an <c>.m3u</c> list of them.
    /// </summary>
    bool M3uDiscLoadEnabled { get; set; }
}
