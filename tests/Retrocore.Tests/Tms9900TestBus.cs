// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Tms9900;

namespace Retrocore.Tests;

/// <summary>
///  64 KB of RAM and 4,096 CRU bits for a TMS 9900, recording every memory cycle, CRU access and external
///  instruction. Every memory cycle is acknowledged with no wait unless <see cref="Respond"/> says otherwise.
/// </summary>
internal sealed class Tms9900TestBus : ISignaledBus<ushort, ushort, Tms9900BusAccess>, ITms9900CruBus
{
    /// <summary>
    ///  Gets the memory, one byte per address, the even byte of each word first.
    /// </summary>
    public byte[] Memory { get; } = new byte[0x10000];

    /// <summary>
    ///  Gets the CRU input bits <c>TB</c> and <c>STCR</c> read.
    /// </summary>
    public bool[] CruInputs { get; } = new bool[0x1000];

    /// <summary>
    ///  Gets the memory cycles performed, in order.
    /// </summary>
    public List<(ushort Address, Tms9900BusAccess Access, ushort Value, BusOperation Operation)> Cycles { get; } = [];

    /// <summary>
    ///  Gets the CRU bits read, in order.
    /// </summary>
    public List<ushort> CruReads { get; } = [];

    /// <summary>
    ///  Gets the CRU bits written, in order.
    /// </summary>
    public List<(ushort Bit, bool Value)> CruWrites { get; } = [];

    /// <summary>
    ///  Gets the external instructions pulsed, in order.
    /// </summary>
    public List<Tms9900ExternalInstruction> Externals { get; } = [];

    /// <summary>
    ///  Gets or sets how the bus answers a memory cycle; null to acknowledge every cycle with no wait.
    /// </summary>
    public Func<ushort, BusOperation, BusResponse>? Respond { get; set; }

    /// <summary>
    ///  Gets or sets what each access is reported to as it comes: <c>R</c> or <c>W</c> and the address, <c>C</c> for a CRU
    ///  bit, or <c>X</c> for an external instruction.
    /// </summary>
    public Action<string>? Observe { get; set; }

    /// <inheritdoc/>
    public BusResponse Read(ushort address, Tms9900BusAccess access, out ushort value)
    {
        CheckEven(address);
        Observe?.Invoke($"R{address:X4}");
        value = Word(address);
        Cycles.Add((address, access, value, BusOperation.Read));
        return Respond?.Invoke(address, BusOperation.Read) ?? BusResponse.Acknowledged;
    }

    /// <inheritdoc/>
    public BusResponse Write(ushort address, Tms9900BusAccess access, ushort value)
    {
        CheckEven(address);
        Observe?.Invoke($"W{address:X4}");
        Memory[address] = (byte)(value >> 8);
        Memory[address + 1] = (byte)value;
        Cycles.Add((address, access, value, BusOperation.Write));
        return Respond?.Invoke(address, BusOperation.Write) ?? BusResponse.Acknowledged;
    }

    /// <inheritdoc/>
    public bool ReadCru(ushort bitAddress)
    {
        bitAddress.Should().BeLessThan(0x1000);
        Observe?.Invoke("C");
        CruReads.Add(bitAddress);
        return CruInputs[bitAddress];
    }

    /// <inheritdoc/>
    public void WriteCru(ushort bitAddress, bool value)
    {
        bitAddress.Should().BeLessThan(0x1000);
        Observe?.Invoke("C");
        CruWrites.Add((bitAddress, value));
    }

    /// <inheritdoc/>
    public void External(Tms9900ExternalInstruction instruction)
    {
        Observe?.Invoke("X");
        Externals.Add(instruction);
    }

    /// <summary>
    ///  Gets the word at an even address.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The word, its even byte most significant.</returns>
    public ushort Word(int address) => (ushort)((Memory[address] << 8) | Memory[address + 1]);

    /// <summary>
    ///  Writes words into memory.
    /// </summary>
    /// <param name="address">The address of the first word, even.</param>
    /// <param name="words">The words.</param>
    public void Load(int address, params ReadOnlySpan<ushort> words)
    {
        CheckEven(address);
        foreach (ushort word in words)
        {
            Memory[address] = (byte)(word >> 8);
            Memory[address + 1] = (byte)word;
            address += 2;
        }
    }

    /// <summary>
    ///  Forgets the recorded cycles, CRU accesses and external instructions.
    /// </summary>
    public void Clear()
    {
        Cycles.Clear();
        CruReads.Clear();
        CruWrites.Clear();
        Externals.Clear();
    }

    private static void CheckEven(int address)
    {
        if ((address & 1) != 0)
        {
            throw new ArgumentException($"The address >{address:X4} is odd; the TMS 9900 has no A15.", nameof(address));
        }
    }
}
