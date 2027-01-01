// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Roland;

/// <summary>
///  Roland's sound modules with an <see cref="La32"/>.
/// </summary>
public enum RolandModel
{
    /// <summary>
    ///  The MT-32.
    /// </summary>
    Mt32,

    /// <summary>
    ///  The CM-32L, with 33 more sounds of effects in a sound ROM twice as large. The LAPC-I card has the same parts.
    /// </summary>
    Cm32L
}
