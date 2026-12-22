// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume that can take another's system, to start its machine.
/// </summary>
internal interface ISystemVolume : IEditableVolume
{
    /// <summary>
    ///  Gets the names of the files that start the system, for a volume that has it, or none when it is on tracks of
    ///  its own.
    /// </summary>
    IReadOnlyList<string> SystemFiles { get; }

    /// <summary>
    ///  Copies the parts of a system that are not files, such as its boot sectors.
    /// </summary>
    /// <param name="system">A volume that has the system.</param>
    /// <returns>The image with them.</returns>
    /// <exception cref="ArgumentException">The other volume is of another system, or of another shape.</exception>
    byte[] CopyBoot(IMediaVolume system);
}
