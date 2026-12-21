// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Ti99;

namespace Retrocore.Tests;

/// <summary>
///  A <see cref="Ti99PeripheralCard"/> with a DSR at a CRU base, for <see cref="Ti99ExpansionBoxTests"/>: its block's
///  bit 5 reads 1 and its output bits are recorded.
/// </summary>
/// <param name="cruBase">The block's CRU address.</param>
/// <param name="rom">The DSR ROM's image from <c>&gt;4000</c>.</param>
internal sealed class Ti99DsrTestCard(ushort cruBase, byte[] rom) : Ti99PeripheralCard(cruBase, rom)
{
    /// <summary>
    ///  Gets the output bits written to the block, in order.
    /// </summary>
    public List<(int Bit, bool Value)> Outputs { get; } = [];

    /// <inheritdoc/>
    protected override bool? ReadBlockBit(int bit) => bit == 5 ? true : null;

    /// <inheritdoc/>
    protected override void WriteBlockBit(int bit, bool value) => Outputs.Add((bit, value));
}
