// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.States;

/// <summary>
///  What a save state has for a part of a machine.
/// </summary>
internal enum StatePart : byte
{
    /// <summary>
    ///  The machine has no such part.
    /// </summary>
    None,

    /// <summary>
    ///  Its values follow.
    /// </summary>
    Here,

    /// <summary>
    ///  Its values came earlier.
    /// </summary>
    Seen
}
