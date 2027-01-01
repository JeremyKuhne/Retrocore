// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;

namespace Retrocore.Tests;

/// <summary>
///  A part of a ROM as the processor sees it, with zeros around it.
/// </summary>
/// <param name="rom">The bytes.</param>
/// <param name="origin">The address of the first.</param>
/// <param name="area">The memory area they are in.</param>
internal sealed class RomMemory(byte[] rom, int origin, Enum area) : IDebugMemory
{
    /// <inheritdoc/>
    public Dictionary<object, bool> Findings { get; } = [];

    /// <inheritdoc/>
    public byte Peek(uint address) => address >= origin && address < origin + rom.Length ? rom[(int)address - origin] : (byte)0;

    /// <inheritdoc/>
    public Enum ReadArea(uint address) => area;
}
