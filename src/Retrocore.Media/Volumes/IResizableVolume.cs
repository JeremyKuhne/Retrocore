// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media.Volumes;

/// <summary>
///  A volume that can be made larger or smaller and keep its files.
/// </summary>
public interface IResizableVolume : IMediaVolume
{
    /// <summary>
    ///  Gets the fewest bytes that hold what is on the volume where it is now, or that a volume of its layout can have.
    /// </summary>
    /// <exception cref="InvalidDataException">The volume is damaged.</exception>
    /// <exception cref="IOException">The volume is locked.</exception>
    long LeastLength { get; }

    /// <summary>
    ///  Gets the most bytes that the volume can have with the allocation unit that it has.
    /// </summary>
    long MostLength { get; }

    /// <summary>
    ///  Makes the volume another size.
    /// </summary>
    /// <param name="length">Its bytes, from <see cref="LeastLength"/> to <see cref="MostLength"/>.</param>
    /// <returns>The volume's own bytes, without what is around it on its disk.</returns>
    /// <exception cref="ArgumentOutOfRangeException">The volume cannot have the size.</exception>
    /// <exception cref="InvalidDataException">The volume is damaged.</exception>
    /// <exception cref="IOException">The volume is locked.</exception>
    byte[] Resize(long length);
}
