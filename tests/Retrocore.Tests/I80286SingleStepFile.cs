// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using Retrocore.Cpu.I80286;

namespace Retrocore.Tests;

/// <summary>
///  Reads a SingleStepTests 80286 file (<c>*.MOO.gz</c>), whose chunks are those of the 8086's files but whose clocks
///  have the 80286's bus status.
/// </summary>
internal static class I80286SingleStepFile
{
    private const int ClockLength = 15;

    /// <summary>
    ///  Reads the tests in a file, one at a time.
    /// </summary>
    /// <param name="bytes">The file's compressed bytes.</param>
    /// <returns>The tests.</returns>
    public static IEnumerable<I80286SingleStepTest> Read(byte[] bytes)
    {
        using MemoryStream contents = new();
        using (GZipStream unzip = new(new MemoryStream(bytes), CompressionMode.Decompress))
        {
            unzip.CopyTo(contents);
        }

        int number = 0;
        foreach ((string name, byte[] chunk) in I8086SingleStepFile.Chunks(contents.GetBuffer().AsSpan(0, (int)contents.Length)))
        {
            if (name == "TEST") { yield return Test(number++, chunk); }
        }
    }

    private static I80286SingleStepTest Test(int number, byte[] bytes)
    {
        string title = "";
        I80286SingleStepState? initial = null;
        I80286SingleStepState? final = null;
        List<I80286SingleStepClock> clocks = [];
        foreach ((string name, byte[] chunk) in I8086SingleStepFile.Chunks(bytes.AsSpan(4)))
        {
            switch (name)
            {
                case "NAME":
                    title = Encoding.ASCII.GetString(chunk.AsSpan(4));
                    break;
                case "INIT":
                    initial = State(chunk, registers: default);
                    break;
                case "FINA":
                    final = State(chunk, initial?.Registers ?? throw new InvalidDataException("A final state came first."));
                    break;
                case "CYCL":
                    clocks.Capacity = chunk.Length / ClockLength;
                    for (int offset = 4; offset < chunk.Length; offset += ClockLength)
                    {
                        clocks.Add(Clock(chunk.AsSpan(offset, ClockLength)));
                    }

                    break;
            }
        }

        return initial is null || final is null
            ? throw new InvalidDataException($"Test {number} has no state.")
            : new(number, title, initial, final, clocks);
    }

    // A state's registers follow a mask of those it gives; the final state gives only those that changed.
    private static I80286SingleStepState State(byte[] bytes, I80286Registers registers)
    {
        List<(uint Address, byte Value)> memory = [];
        foreach ((string name, byte[] chunk) in I8086SingleStepFile.Chunks(bytes))
        {
            switch (name)
            {
                case "REGS":
                    registers = Registers(chunk, registers);
                    break;
                case "RAM ":
                    for (int offset = 4; offset < chunk.Length; offset += 5)
                    {
                        memory.Add((BinaryPrimitives.ReadUInt32LittleEndian(chunk.AsSpan(offset)), chunk[offset + 4]));
                    }

                    break;
            }
        }

        return new(registers, memory);
    }

    private static I80286Registers Registers(byte[] chunk, I80286Registers registers)
    {
        int mask = BinaryPrimitives.ReadUInt16LittleEndian(chunk);
        int offset = 2;
        for (int index = 0; index < 14; index++)
        {
            if ((mask >> index & 1) == 0) { continue; }
            ushort value = BinaryPrimitives.ReadUInt16LittleEndian(chunk.AsSpan(offset));
            offset += 2;
            registers = index switch
            {
                0 => registers with { AX = value },
                1 => registers with { BX = value },
                2 => registers with { CX = value },
                3 => registers with { DX = value },
                4 => registers with { CS = value },
                5 => registers with { SS = value },
                6 => registers with { DS = value },
                7 => registers with { ES = value },
                8 => registers with { SP = value },
                9 => registers with { BP = value },
                10 => registers with { SI = value },
                11 => registers with { DI = value },
                12 => registers with { IP = value },
                _ => registers with { Flags = (I80286Flags)value }
            };
        }

        return registers;
    }

    // Byte 0 has LOCK, low when it is asserted, in bit 3, then come four bytes of address; byte 11 has COD/INTA, M/IO, S1
    // and S0 from bit 3 down, and byte 12 is 1 in Ts.
    private static I80286SingleStepClock Clock(ReadOnlySpan<byte> bytes) =>
        new(
            (bytes[0] & 0x08) == 0,
            BinaryPrimitives.ReadUInt32LittleEndian(bytes[1..]),
            (bytes[11] & 0x0F) switch
            {
                4 => I80286BusCycle.Halt,
                5 => I80286BusCycle.MemoryRead,
                6 => I80286BusCycle.MemoryWrite,
                9 => I80286BusCycle.IoRead,
                10 => I80286BusCycle.IoWrite,
                13 => I80286BusCycle.Fetch,
                _ => I80286BusCycle.None
            },
            bytes[12] == 1);
}
