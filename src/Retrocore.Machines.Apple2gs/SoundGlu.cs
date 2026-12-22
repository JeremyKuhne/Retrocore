// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The Sound GLU: the registers at <c>$C03C</c>-<c>$C03F</c> between the 65C816, and the sound chip and its RAM.
/// </summary>
/// <remarks>
///  <para>
///   Designed from [1 ch. 5], by the numbers of <c>docs/backlog/AppleIIgs.md</c>. A read of the data register gives the
///   byte the read before it fetched, and fetches the one at the address [1 ch. 5, "Read operation"]; the ROM reads the
///   chip's registers twice as well as the RAM. The volume can't be read [2 App. E];
///   that its bits, and the reserved one above them, read as ones is taken from MAME 0.289's <c>apple2gs.cpp</c>
///   (BSD-3-Clause, R. Belmont, whose license THIRD-PARTY-NOTICES carries).
///  </para>
///  <para>
///   An access is over at once, so the busy flag always reads 0. The documents do not give the time, which waits for
///   the sound chip's next free moment.
///  </para>
/// </remarks>
public sealed class SoundGlu
{
    private const byte SelectRam = 0x40;
    private const byte AutoIncrement = 0x20;
    private const byte VolumeMask = 0x0F;
    private const byte WriteOnly = 0x1F;
    private byte _control;
    private byte _data = 0xFF;

    /// <summary>
    ///  Gets the sound chip, with its RAM.
    /// </summary>
    public Es5503 Doc { get; } = new();

    /// <summary>
    ///  Gets the address of the RAM, or in its low byte the register of the sound chip, that the next access reaches.
    /// </summary>
    public ushort Address { get; private set; }

    /// <summary>
    ///  Gets the volume, 0 to 15, of both the sound chip and the speaker.
    /// </summary>
    public int Volume => _control & VolumeMask;

    /// <summary>
    ///  Resets the sound chip and clears the control and address registers.
    /// </summary>
    internal void Reset()
    {
        Doc.Reset();
        _control = 0;
        Address = 0;
    }

    /// <summary>
    ///  Reads one of the registers, changing nothing.
    /// </summary>
    /// <param name="address">The address, <c>$C03C</c> to <c>$C03F</c>.</param>
    /// <returns>The value.</returns>
    internal byte Peek(ushort address) => address switch
    {
        0xC03C => (byte)((_control & (SelectRam | AutoIncrement)) | WriteOnly),
        0xC03D => _data,
        0xC03E => (byte)Address,
        _ => (byte)(Address >> 8)
    };

    /// <summary>
    ///  Reads one of the registers.
    /// </summary>
    /// <param name="address">The address, <c>$C03C</c> to <c>$C03F</c>.</param>
    /// <returns>The value.</returns>
    internal byte Read(ushort address)
    {
        byte value = Peek(address);
        if (address == 0xC03D)
        {
            _data = (_control & SelectRam) != 0 ? Doc.Memory[Address] : Doc.Read((byte)Address);
            Advance();
        }

        return value;
    }

    /// <summary>
    ///  Writes one of the registers.
    /// </summary>
    /// <param name="address">The address, <c>$C03C</c> to <c>$C03F</c>.</param>
    /// <param name="value">The value.</param>
    internal void Write(ushort address, byte value)
    {
        switch (address)
        {
            case 0xC03C:
                _control = value;
                break;
            case 0xC03D:
                if ((_control & SelectRam) != 0) { Doc.Memory[Address] = value; }
                else { Doc.Write((byte)Address, value); }
                Advance();
                break;
            case 0xC03E:
                Address = (ushort)((Address & 0xFF00) | value);
                break;
            default:
                Address = (ushort)((value << 8) | (Address & 0xFF));
                break;
        }
    }

    private void Advance()
    {
        if ((_control & AutoIncrement) != 0) { Address++; }
    }
}
