// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume whose disk says which program its system runs first.
/// </summary>
public interface IStartupVolume : IEditableVolume
{
    /// <summary>
    ///  Reads what the disk's tracks for the system have on them.
    /// </summary>
    /// <returns>What is there.</returns>
    StartupArea Startup();

    /// <summary>
    ///  Gets whether the system could run a file first.
    /// </summary>
    /// <param name="path">The file's path.</param>
    /// <returns>Whether it could: the disk has the system, and the file is a program that it runs.</returns>
    bool CanStart(string path);

    /// <summary>
    ///  Has the system run a file first.
    /// </summary>
    /// <param name="path">The file's path.</param>
    /// <returns>The new image.</returns>
    /// <exception cref="ArgumentException">The system can't run it, or isn't on the disk.</exception>
    /// <exception cref="FileNotFoundException">The volume has no such file.</exception>
    byte[] SetStartup(string path);
}
