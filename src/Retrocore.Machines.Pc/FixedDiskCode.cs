// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Machines.Pc;

/// <summary>
///  The error correction code of a fixed disk's sector.
/// </summary>
internal static class FixedDiskCode
{
    /// <summary>
    ///  Its bytes.
    /// </summary>
    internal const int Size = 4;

    /// <summary>
    ///  Writes the code over the data's address mark and the data: X32 + X28 + X26 + X19 + X17 + X10 + X6 + X2 + 1,
    ///  from all ones.
    /// </summary>
    /// <param name="sector">The data, and after it the code's place.</param>
    internal static void Write(Span<byte> sector)
    {
        uint code = Add(Add(uint.MaxValue, 0xA1), 0xF8);
        foreach (byte value in sector[..^Size]) { code = Add(code, value); }
        BinaryPrimitives.WriteUInt32BigEndian(sector[^Size..], code);
    }

    private static uint Add(uint code, byte value)
    {
        const uint Polynomial = 0x140A_0445;
        code ^= (uint)value << 24;
        for (int bit = 0; bit < 8; bit++) { code = (code << 1) ^ ((code & 0x8000_0000) != 0 ? Polynomial : 0); }
        return code;
    }
}
