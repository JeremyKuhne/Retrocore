// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  A W65C816 fixture cycle, including pin output on cycles that do not access memory.
/// </summary>
/// <param name="Address">The bus address, if the fixture reports one.</param>
/// <param name="Value">The data bus value, if the fixture reports one.</param>
/// <param name="Pins">The active qualifier and processor-state outputs.</param>
/// <param name="Rwb">The read/write output, which can be inactive on a stopped cycle.</param>
internal sealed record W65C816Cycle(
    uint? Address,
    byte? Value,
    W65C816BusPins Pins,
    W65C816Rwb Rwb)
{
    /// <summary>
    ///  Gets whether VDA, VPA or VPB qualifies the address.
    /// </summary>
    internal bool IsAddressValid =>
        (Pins & (W65C816BusPins.Vda | W65C816BusPins.Vpa | W65C816BusPins.Vpb)) != 0;

    /// <summary>
    ///  Gets whether this cycle performs a qualified memory read.
    /// </summary>
    internal bool IsMemoryRead => IsAddressValid && Rwb == W65C816Rwb.Read;

    /// <summary>
    ///  Gets whether this cycle performs a qualified memory write.
    /// </summary>
    internal bool IsMemoryWrite => IsAddressValid && Rwb == W65C816Rwb.Write;
}
