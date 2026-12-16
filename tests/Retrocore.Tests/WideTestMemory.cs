// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  A 16 MB address space of plain memory, as a 68000 has, for debug modules to read.
/// </summary>
internal sealed class WideTestMemory : IDebugMemory
{
    /// <summary>
    ///  Gets the bytes, one for each address.
    /// </summary>
    public byte[] Bytes { get; } = new byte[0x100_0000];

    /// <inheritdoc/>
    public byte Peek(uint address) => Bytes[address];

    /// <inheritdoc/>
    /// <remarks>
    ///  <para>
    ///   It is all one area, plain memory with nothing mapped over it.
    ///  </para>
    /// </remarks>
    public Enum ReadArea(uint address) => DayOfWeek.Monday;
}
