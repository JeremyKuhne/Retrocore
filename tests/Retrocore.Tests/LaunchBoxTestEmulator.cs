// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Unbroken.LaunchBox.Plugins.Data;

namespace Retrocore.Tests;

/// <summary>
///  An emulator in <see cref="LaunchBoxData"/>.
/// </summary>
internal sealed class LaunchBoxTestEmulator : IEmulator
{
    /// <summary>
    ///  Gets its platforms.
    /// </summary>
    internal List<LaunchBoxTestPlatform> Platforms { get; } = [];

    /// <inheritdoc/>
    public string Id { get; } = Guid.NewGuid().ToString();

    /// <inheritdoc/>
    public string Title { get; set; } = "";

    /// <inheritdoc/>
    public string ApplicationPath { get; set; } = "";

    /// <inheritdoc/>
    public string CommandLine { get; set; } = "";

    /// <inheritdoc/>
    public string ExitAutoHotkeyScript { get; set; } = "";

    /// <inheritdoc/>
    public string SwapDiscsAutoHotkeyScript { get; set; } = "";

    /// <inheritdoc/>
    public IEmulatorPlatform[] GetAllEmulatorPlatforms() => [.. Platforms];

    /// <inheritdoc/>
    public IEmulatorPlatform AddNewEmulatorPlatform() => Add("");

    /// <summary>
    ///  Gets one of its platforms.
    /// </summary>
    /// <param name="name">The platform's name.</param>
    /// <returns>The platform.</returns>
    internal LaunchBoxTestPlatform Platform(string name) => Platforms.Single(each => each.Platform == name);

    /// <summary>
    ///  Adds a platform.
    /// </summary>
    /// <param name="name">The platform's name.</param>
    /// <returns>The platform.</returns>
    internal LaunchBoxTestPlatform Add(string name)
    {
        Platforms.Add(new() { Platform = name });
        return Platforms[^1];
    }
}
