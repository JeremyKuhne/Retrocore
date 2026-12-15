// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Coleco;

/// <summary>
///  Opcode's Super Game Module in the expansion port: 32K of RAM, which can cover OS7 and the console's RAM, and an
///  AY-3-8910 at half the Z80's clock.
/// </summary>
/// <remarks>
///  <para>
///   Ports: <c>$50</c> latches the AY-3-8910's register, <c>$51</c> writes it and <c>$52</c> reads it. Bit 0 of a
///   write to <c>$53</c> puts the upper 24K of RAM at <c>$2000</c>-<c>$7FFF</c> (set) or takes it away (clear); bit 1
///   of a write to <c>$7F</c> puts OS7 at <c>$0000</c>-<c>$1FFF</c> (set) or the lower 8K of RAM there (clear). Both
///   are taken away at reset, which keeps what the RAM holds. The ports are only those addresses, not repeated.
///  </para>
///  <para>
///   Follows MAME's <c>bus/coleco/expansion/sgm.cpp</c> (BSD-3-Clause, copyright-holders: Dirk Best); see
///   THIRD-PARTY-NOTICES.
///  </para>
/// </remarks>
public sealed class ColecoSuperGameModule
{
    /// <summary>
    ///  The lower RAM's size, at <c>$0000</c>-<c>$1FFF</c>.
    /// </summary>
    public const int LowerSize = 0x2000;

    /// <summary>
    ///  The upper RAM's size, at <c>$2000</c>-<c>$7FFF</c>.
    /// </summary>
    public const int UpperSize = 0x6000;

    private readonly byte[] _ram = new byte[LowerSize + UpperSize];

    /// <summary>
    ///  Gets the sound chip.
    /// </summary>
    public Ay38910 Chip { get; } = new();

    /// <summary>
    ///  Gets whether the lower 8K of RAM is at <c>$0000</c>-<c>$1FFF</c>, in OS7's place.
    /// </summary>
    public bool LowerEnabled { get; private set; }

    /// <summary>
    ///  Gets whether the upper 24K of RAM is at <c>$2000</c>-<c>$7FFF</c>, in the console's RAM's place.
    /// </summary>
    public bool UpperEnabled { get; private set; }

    /// <summary>
    ///  Gets whether the module's RAM answers an address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>True where the RAM is enabled over it.</returns>
    public bool Covers(ushort address) => address < LowerSize ? LowerEnabled : address < 0x8000 && UpperEnabled;

    /// <summary>
    ///  Reads the module's RAM.
    /// </summary>
    /// <param name="address">An address below <c>$8000</c>.</param>
    /// <returns>The byte.</returns>
    public byte Read(ushort address) => _ram[address];

    /// <summary>
    ///  Writes the module's RAM.
    /// </summary>
    /// <param name="address">An address below <c>$8000</c>.</param>
    /// <param name="value">The byte.</param>
    public void Write(ushort address, byte value) => _ram[address] = value;

    /// <summary>
    ///  Reads one of its ports.
    /// </summary>
    /// <param name="port">The port's low byte.</param>
    /// <returns>The AY-3-8910's register at <c>$52</c>, else null for a port it doesn't answer.</returns>
    public byte? In(byte port) => port == 0x52 ? Chip.Read() : null;

    /// <summary>
    ///  Writes one of its ports; others are ignored.
    /// </summary>
    /// <param name="port">The port's low byte.</param>
    /// <param name="value">The byte.</param>
    public void Out(byte port, byte value)
    {
        switch (port)
        {
            case 0x50:
                Chip.LatchAddress(value);
                break;
            case 0x51:
                Chip.Write(value);
                break;
            case 0x53:
                UpperEnabled = (value & 1) != 0;
                break;
            case 0x7F:
                LowerEnabled = (value & 2) == 0;
                break;
        }
    }

    /// <summary>
    ///  Takes both RAM areas away and resets the sound chip, as the reset line does; the RAM keeps what it holds.
    /// </summary>
    public void Reset()
    {
        LowerEnabled = false;
        UpperEnabled = false;
        Chip.Reset();
    }
}
