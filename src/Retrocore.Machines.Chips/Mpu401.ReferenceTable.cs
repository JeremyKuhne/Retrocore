// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Chips;

public sealed partial class Mpu401
{
    /// <summary>
    ///  A channel reference table, which counts each note's ons, so that tracks that share a note don't end it early.
    /// </summary>
    private sealed class ReferenceTable
    {
        private readonly byte[] _notes = new byte[128];

        /// <summary>
        ///  Gets or sets the channel that the table is for, from 0.
        /// </summary>
        internal int Channel { get; set; }

        /// <summary>
        ///  Gets or sets whether the table is used.
        /// </summary>
        internal bool IsOn { get; set; }

        /// <summary>
        ///  Gets how often each note is on.
        /// </summary>
        internal ReadOnlySpan<byte> Notes => _notes;

        /// <summary>
        ///  Gets whether every note is off.
        /// </summary>
        internal bool IsEmpty => !_notes.AsSpan().ContainsAnyExcept((byte)0);

        /// <summary>
        ///  Forgets the notes.
        /// </summary>
        internal void Clear() => _notes.AsSpan().Clear();

        /// <summary>
        ///  Counts a note's on.
        /// </summary>
        /// <param name="note">The note.</param>
        /// <returns>How often it is on now.</returns>
        internal int TurnOn(int note) => _notes[note] == byte.MaxValue ? byte.MaxValue : ++_notes[note];

        /// <summary>
        ///  Counts the off of a note that is on.
        /// </summary>
        /// <param name="note">The note.</param>
        /// <returns>How often it is on still.</returns>
        internal int TurnOff(int note) => --_notes[note];
    }
}
