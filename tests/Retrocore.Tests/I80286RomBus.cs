// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Cpu.I80286;

namespace Retrocore.Tests;

/// <summary>
///  The bus test286.asm's ROM runs on: 640K of RAM, the ROM at the top of each megabyte, and the ports it reports to.
/// </summary>
/// <param name="rom">The ROM's 64K.</param>
internal sealed class I80286RomBus(byte[] rom) : ISignaledBus<uint, ushort, I80286BusAccess>
{
    private const uint RamSize = 0xA_0000;
    private const uint CodePort = 0x190;
    private const uint TextPort = 0x191;

    private readonly byte[] _ram = new byte[RamSize];

    /// <summary>
    ///  Gets the last code of a test that began.
    /// </summary>
    public byte Code { get; private set; }

    /// <summary>
    ///  Gets what the ROM has printed.
    /// </summary>
    public StringBuilder Output { get; } = new();

    /// <inheritdoc/>
    public BusResponse Read(uint address, I80286BusAccess access, out ushort value)
    {
        value = access.IsPort
            ? (ushort)0xFFFF
            : access.IsWord ? (ushort)(ReadByte(address) | ReadByte(address + 1) << 8) : ReadByte(address);

        return BusResponse.AcknowledgedAfter(0);
    }

    /// <inheritdoc/>
    public BusResponse Write(uint address, I80286BusAccess access, ushort value)
    {
        if (!access.IsPort)
        {
            WriteByte(address, (byte)value);
            if (access.IsWord) { WriteByte(address + 1, (byte)(value >> 8)); }
        }
        else if (address == CodePort)
        {
            Code = (byte)value;
        }
        else if (address == TextPort)
        {
            Output.Append((char)(byte)value);
        }

        return BusResponse.AcknowledgedAfter(0);
    }

    private byte ReadByte(uint address) =>
        address < RamSize ? _ram[address] : (address & 0x0F_0000) == 0x0F_0000 ? rom[address & 0xFFFF] : (byte)0xFF;

    private void WriteByte(uint address, byte value)
    {
        if (address < RamSize) { _ram[address] = value; }
    }
}
