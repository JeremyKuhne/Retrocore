// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Basic;

/// <summary>
///  A saved TI BASIC program's bytes at their addresses, with its header's words as the console's pointers.
/// </summary>
/// <param name="bytes">The 64 KB.</param>
internal sealed class TiBasicImageMemory(byte[] bytes) : IBasicMemory
{
    /// <inheritdoc/>
    public bool BigEndian => true;

    /// <inheritdoc/>
    public byte Read(int address) => bytes[address];

    /// <inheritdoc/>
    public void Write(int address, byte value) => bytes[address] = value;
}
