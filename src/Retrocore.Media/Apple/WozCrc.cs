// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Media;

/// <summary>
///  Standard reflected CRC-32 used by the WOZ specification.
/// </summary>
internal static class WozCrc
{
    private static readonly uint[] s_table = CreateTable();

    /// <summary>
    ///  Computes a WOZ checksum over all bytes following its twelve-byte header.
    /// </summary>
    /// <param name="data">The bytes to checksum.</param>
    /// <returns>The CRC-32 value.</returns>
    internal static uint Compute(ReadOnlySpan<byte> data)
    {
        uint value = uint.MaxValue;
        uint[] table = s_table;
        for (int index = 0; index < data.Length; index++)
        {
            value = (value >> 8) ^ table[(byte)(value ^ data[index])];
        }

        return ~value;
    }

    private static uint[] CreateTable()
    {
        uint[] table = new uint[256];
        for (uint entry = 0; entry < table.Length; entry++)
        {
            uint crc = entry;
            for (int bit = 0; bit < 8; bit++)
            {
                crc = (crc >> 1) ^ ((crc & 1) != 0 ? 0xEDB88320u : 0);
            }

            table[entry] = crc;
        }

        return table;
    }
}
