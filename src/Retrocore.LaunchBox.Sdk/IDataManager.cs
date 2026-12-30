// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Unbroken.LaunchBox.Plugins.Data;

/// <summary>
///  LaunchBox's data.
/// </summary>
public interface IDataManager
{
    /// <summary>
    ///  Gets the emulators.
    /// </summary>
    /// <returns>All of them.</returns>
    IEmulator[] GetAllEmulators();

    /// <summary>
    ///  Adds an emulator.
    /// </summary>
    /// <returns>The new one.</returns>
    IEmulator AddNewEmulator();

    /// <summary>
    ///  Saves what changed.
    /// </summary>
    /// <param name="wait">Whether to return only once it is saved.</param>
    void Save(bool wait = false);
}
