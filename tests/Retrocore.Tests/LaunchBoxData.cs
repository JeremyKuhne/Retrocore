// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Unbroken.LaunchBox.Plugins.Data;

namespace Retrocore.Tests;

/// <summary>
///  LaunchBox's data, for the plugin's tests.
/// </summary>
internal sealed class LaunchBoxData : IDataManager
{
    /// <summary>
    ///  Gets the emulators.
    /// </summary>
    internal List<LaunchBoxTestEmulator> Emulators { get; } = [];

    /// <summary>
    ///  Gets how many times it was saved.
    /// </summary>
    internal int Saves { get; private set; }

    /// <inheritdoc/>
    public IEmulator[] GetAllEmulators() => [.. Emulators];

    /// <inheritdoc/>
    public IEmulator AddNewEmulator()
    {
        Emulators.Add(new());
        return Emulators[^1];
    }

    /// <inheritdoc/>
    public void Save(bool wait = false) => Saves++;
}
