// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Machines.Apple2gs;

/// <summary>
///  The Control Panel's settings in the clock chip's 256 bytes of battery RAM.
/// </summary>
/// <remarks>
///  <para>
///   A slot's setting is at <c>$20</c> plus its number, 0 for the built-in device and 1 for the card. The firmware
///   takes the settings at power-up only when their checksum is right, and otherwise writes the standard ones
///   [2 App. G].
///  </para>
///  <para>
///   No document here gives the checksum. It was worked out from what ROM 01 and ROM 03 write, and both agree: from
///   offset <c>$FA</c> down to 0, the sum so far is doubled, and the 16-bit word at the offset is added with the bit
///   that the doubling carried out. The sum is at <c>$FC</c>, and again at <c>$FE</c> with <c>$AAAA</c> exclusive-ored.
///  </para>
/// </remarks>
public static class Apple2gsBatteryRam
{
    /// <summary>
    ///  The size of the battery RAM.
    /// </summary>
    public const int Size = 256;

    private const int SlotSettings = 0x20;
    private const int LastWord = 0xFA;
    private const int Checksum = 0xFC;
    private const int ChecksumCheck = 0xFE;
    private const ushort CheckMask = 0xAAAA;

    /// <summary>
    ///  Gets whether the settings' checksum is right, so that the firmware keeps them.
    /// </summary>
    /// <param name="ram">The battery RAM.</param>
    /// <returns>Whether it is.</returns>
    /// <exception cref="ArgumentException"><paramref name="ram"/> is not <see cref="Size"/> bytes.</exception>
    public static bool IsValid(ReadOnlySpan<byte> ram)
    {
        ushort sum = Sum(ram);
        return BinaryPrimitives.ReadUInt16LittleEndian(ram[Checksum..]) == sum
            && BinaryPrimitives.ReadUInt16LittleEndian(ram[ChecksumCheck..]) == (sum ^ CheckMask);
    }

    /// <summary>
    ///  Sets whether a slot is its card's or the built-in device's from the next power-up, as the Control Panel does.
    /// </summary>
    /// <param name="ram">The battery RAM, with the settings that the firmware wrote.</param>
    /// <param name="slot">The slot, 1 to 7.</param>
    /// <param name="card">Whether it is the card's.</param>
    /// <exception cref="ArgumentException"><paramref name="ram"/> is not <see cref="Size"/> bytes.</exception>
    /// <exception cref="ArgumentOutOfRangeException">There is no such slot.</exception>
    /// <exception cref="InvalidOperationException">The RAM has no settings yet.</exception>
    public static void SetSlot(Span<byte> ram, int slot, bool card)
    {
        ArgumentOutOfRangeException.ThrowIfLessThan(slot, 1);
        ArgumentOutOfRangeException.ThrowIfGreaterThan(slot, 7);
        if (!IsValid(ram)) { throw new InvalidOperationException("The battery RAM has no settings yet."); }
        ram[SlotSettings + slot] = card ? (byte)1 : (byte)0;
        WriteChecksum(ram);
    }

    /// <summary>
    ///  Writes the checksum of the settings, without which the firmware goes back to its own.
    /// </summary>
    /// <param name="ram">The battery RAM, whose checksum changes.</param>
    /// <exception cref="ArgumentException"><paramref name="ram"/> is not <see cref="Size"/> bytes.</exception>
    internal static void WriteChecksum(Span<byte> ram)
    {
        ushort sum = Sum(ram);
        BinaryPrimitives.WriteUInt16LittleEndian(ram[Checksum..], sum);
        BinaryPrimitives.WriteUInt16LittleEndian(ram[ChecksumCheck..], (ushort)(sum ^ CheckMask));
    }

    private static ushort Sum(ReadOnlySpan<byte> ram)
    {
        if (ram.Length != Size) { throw new ArgumentException($"The battery RAM is {Size} bytes.", nameof(ram)); }
        int sum = 0;
        for (int offset = LastWord; offset >= 0; offset--)
        {
            sum <<= 1;
            sum = (sum & 0xFFFF) + (sum >> 16) + BinaryPrimitives.ReadUInt16LittleEndian(ram[offset..]);
            sum &= 0xFFFF;
        }

        return (ushort)sum;
    }
}
