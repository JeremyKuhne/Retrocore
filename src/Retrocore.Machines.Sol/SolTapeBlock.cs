// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Machines.Sol;

/// <summary>
///  One SOLOS CUTS cassette block: its header metadata, payload bytes, and baud rate
///  (<em>SOLOS/CUTER User's Manual</em>, 1977; <em>Sol Systems Manual</em>, 730000, 4th printing, Feb 1978,
///  <c>TapeHeader</c> layout).
/// </summary>
public sealed class SolTapeBlock
{
    /// <summary>
    ///  Maximum length of a SOLOS header name in characters.
    /// </summary>
    public const int MaxNameLength = 5;

    /// <summary>
    ///  Creates a SOLOS tape block.
    /// </summary>
    /// <param name="name">Up to 5 visible ASCII characters (excluding <c>'/'</c>).</param>
    /// <param name="type">The SOLOS file type byte (<c>0x00</c> for executable <c>.ENT</c> blocks).</param>
    /// <param name="loadAddress">The default 16-bit load address.</param>
    /// <param name="startAddress">The 16-bit execution address used by <c>XEQ</c>.</param>
    /// <param name="data">The block payload bytes (0 to 65,535 bytes).</param>
    /// <param name="baudRate">The CUTS baud rate (<c>1200</c> or <c>300</c>).</param>
    /// <exception cref="ArgumentException">
    ///  <paramref name="name"/>, <paramref name="data"/>, or <paramref name="baudRate"/> is invalid.
    /// </exception>
    public SolTapeBlock(
        string name,
        byte type,
        ushort loadAddress,
        ushort startAddress,
        ReadOnlyMemory<byte> data,
        int baudRate = 1200)
    {
        ArgumentNullException.ThrowIfNull(name);
        if (name.Length > MaxNameLength)
        {
            throw new ArgumentException($"SOLOS tape block name '{name}' exceeds 5 characters.", nameof(name));
        }

        foreach (char ch in name)
        {
            if (ch is < (char)0x21 or > (char)0x7E or '/')
            {
                throw new ArgumentException(
                    $"SOLOS tape block name '{name}' contains invalid character '{ch}'.",
                    nameof(name));
            }
        }

        if (data.Length > ushort.MaxValue)
        {
            throw new ArgumentException(
                $"SOLOS tape block data length {data.Length} exceeds 65,535 bytes.",
                nameof(data));
        }

        if (baudRate is not (1200 or 300))
        {
            throw new ArgumentException($"CUTS baud rate must be 1200 or 300, not {baudRate}.", nameof(baudRate));
        }

        Name = name;
        Type = type;
        LoadAddress = loadAddress;
        StartAddress = startAddress;
        Data = data;
        BaudRate = baudRate;
    }

    /// <summary>
    ///  Gets the header name (up to 5 ASCII characters, zero-padded in the 16-byte SOLOS header).
    /// </summary>
    public string Name { get; }

    /// <summary>
    ///  Gets the SOLOS file type byte (bit 7 set indicates non-executable data).
    /// </summary>
    public byte Type { get; }

    /// <summary>
    ///  Gets the default 16-bit load address.
    /// </summary>
    public ushort LoadAddress { get; }

    /// <summary>
    ///  Gets the 16-bit execution address used by SOLOS <c>XEQ</c>.
    /// </summary>
    public ushort StartAddress { get; }

    /// <summary>
    ///  Gets the payload bytes.
    /// </summary>
    public ReadOnlyMemory<byte> Data { get; }

    /// <summary>
    ///  Gets the CUTS baud rate (<c>1200</c> or <c>300</c>).
    /// </summary>
    public int BaudRate { get; }
}
