// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Unbroken.LaunchBox.Plugins.Data;

namespace Retrocore.Tests;

/// <summary>
///  A platform of a <see cref="LaunchBoxTestEmulator"/>.
/// </summary>
internal sealed class LaunchBoxTestPlatform : IEmulatorPlatform
{
    /// <inheritdoc/>
    public string Platform { get; set; } = "";

    /// <inheritdoc/>
    public string? CommandLine { get; set; }

    /// <inheritdoc/>
    public bool IsDefault { get; set; }

    /// <inheritdoc/>
    public bool M3uDiscLoadEnabled { get; set; }
}
