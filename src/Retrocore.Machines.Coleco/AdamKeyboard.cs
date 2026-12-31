// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6800;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  The Adam's keyboard: ADAMnet device 1, a 6801 in single-chip mode scanning a matrix of 13 rows by 8 columns.
/// </summary>
/// <remarks>
///  <para>
///   Port 3 and port 4's low five bits select the rows (Y0-Y12, low to select), port 1 reads the columns (X0-X7, low
///   for a key down in a selected row), and port 2 is the network, as on every node: bit 3 receives and bit 4
///   transmits. MAME's <c>kb.cpp</c> (BSD-3-Clause, Curt Coder) wires it so.
///  </para>
/// </remarks>
public sealed class AdamKeyboard
{
    /// <summary>
    ///  The matrix's rows.
    /// </summary>
    public const int Rows = 13;

    private readonly AdamKeyboardPins _pins;

    /// <summary>
    ///  Creates the keyboard on the network.
    /// </summary>
    /// <param name="rom">The 6801's ROM.</param>
    /// <param name="net">The network.</param>
    internal AdamKeyboard(ReadOnlySpan<byte> rom, AdamNet net)
    {
        _pins = new(net);
        Processor = new(bus: default, _pins, rom);
    }

    /// <summary>
    ///  Gets the 6801.
    /// </summary>
    public M6801Microcomputer<AdamNoBus, AdamKeyboardPins> Processor { get; }

    /// <summary>
    ///  Gets the 6801's pins: the matrix and the network.
    /// </summary>
    internal AdamKeyboardPins Pins => _pins;

    /// <summary>
    ///  Presses or releases a key.
    /// </summary>
    /// <param name="row">The row, 0 to 12.</param>
    /// <param name="column">The column, 0 to 7.</param>
    /// <param name="down">Whether the key is down.</param>
    public void SetKey(int row, int column, bool down)
    {
        ArgumentOutOfRangeException.ThrowIfNegative(row);
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual(row, Rows);
        ArgumentOutOfRangeException.ThrowIfNegative(column);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(column, 7);
        _pins.SetKey(row, column, down);
    }

    /// <summary>
    ///  Presses or releases a key.
    /// </summary>
    /// <param name="key">The key.</param>
    /// <param name="down">Whether the key is down.</param>
    public void SetKey(AdamKey key, bool down)
    {
        ArgumentOutOfRangeException.ThrowIfNegative((int)key, nameof(key));
        ArgumentOutOfRangeException.ThrowIfGreaterThanOrEqual((int)key, Rows * 8, nameof(key));
        _pins.SetKey((int)key >> 3, (int)key & 7, down);
    }

    /// <summary>
    ///  Holds a typed key, apart from the keys pressed: alone, with another such as SHIFT, or none.
    /// </summary>
    /// <param name="key">The key, or null for none.</param>
    /// <param name="with">The key held with it, or null for none.</param>
    internal void SetTyped(AdamKey? key, AdamKey? with) => _pins.SetTyped(key, with);

    /// <summary>
    ///  Releases every key pressed with <see cref="SetKey(AdamKey, bool)"/>; a key being typed stays down.
    /// </summary>
    public void ReleaseAll() => _pins.ReleaseAll();
}
