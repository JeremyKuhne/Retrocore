// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Devices.Documents;

internal static partial class TrueTypeFont
{
    /// <summary>
    ///  Bytes of a table, the high ones first.
    /// </summary>
    private sealed class TableData
    {
        private readonly List<byte> _bytes = [];

        /// <summary>
        ///  Gets how many there are.
        /// </summary>
        public int Length => _bytes.Count;

        /// <summary>
        ///  Adds a byte.
        /// </summary>
        /// <param name="value">The byte.</param>
        public void Byte(int value) => _bytes.Add((byte)value);

        /// <summary>
        ///  Adds a word of 16 bits.
        /// </summary>
        /// <param name="value">The word.</param>
        public void Word(int value)
        {
            Byte(value >> 8);
            Byte(value);
        }

        /// <summary>
        ///  Adds a word of 32 bits.
        /// </summary>
        /// <param name="value">The word.</param>
        public void Long(uint value)
        {
            Word((int)(value >> 16));
            Word((int)value);
        }

        /// <summary>
        ///  Adds bytes.
        /// </summary>
        /// <param name="values">The bytes.</param>
        public void Bytes(ReadOnlySpan<byte> values) => _bytes.AddRange(values);

        /// <summary>
        ///  Gets the bytes.
        /// </summary>
        /// <returns>A copy of them.</returns>
        public byte[] ToArray() => [.. _bytes];
    }
}
