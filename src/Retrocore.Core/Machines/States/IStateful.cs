// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.States;

/// <summary>
///  A part of a machine whose values a save state keeps. <see cref="StatefulAttribute"/> writes this for a class.
/// </summary>
public interface IStateful
{
    /// <summary>
    ///  Gets a number that changes when the values saved, their order or their types do.
    /// </summary>
    ulong StateLayout { get; }

    /// <summary>
    ///  Writes the values.
    /// </summary>
    /// <param name="writer">What they are written to.</param>
    void WriteState(StateWriter writer);

    /// <summary>
    ///  Puts the values in this object, which was made as the one that wrote them was.
    /// </summary>
    /// <param name="reader">What they are read from.</param>
    void ReadState(StateReader reader);
}
