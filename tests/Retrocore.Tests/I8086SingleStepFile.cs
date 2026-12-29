// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.IO.Compression;
using System.Text;
using Retrocore.Cpu.I8086;

namespace Retrocore.Tests;

/// <summary>
///  Reads a SingleStepTests 8086, 8088 or V30 file (<c>*.MOO.gz</c>), a compressed tree of chunks, each a four-letter name,
///  a length and its content.
/// </summary>
internal static class I8086SingleStepFile
{
    private const int ClockLength = 15;

    /// <summary>
    ///  Reads every test in a file.
    /// </summary>
    /// <param name="bytes">The file's compressed bytes.</param>
    /// <returns>The tests.</returns>
    public static List<I8086SingleStepTest> Read(byte[] bytes)
    {
        using MemoryStream contents = new();
        using (GZipStream unzip = new(new MemoryStream(bytes), CompressionMode.Decompress))
        {
            unzip.CopyTo(contents);
        }

        List<I8086SingleStepTest> tests = [];
        foreach ((string name, byte[] chunk) in Chunks(contents.ToArray()))
        {
            if (name == "TEST") { tests.Add(Test(chunk)); }
        }

        return tests;
    }

    private static I8086SingleStepTest Test(byte[] bytes)
    {
        int number = BinaryPrimitives.ReadInt32LittleEndian(bytes);
        string title = "";
        I8086SingleStepState? initial = null;
        I8086SingleStepState? final = null;
        List<I8086SingleStepClock> clocks = [];
        ushort flagMask = 0xFFFF;
        uint? savedFlags = null;
        foreach ((string name, byte[] chunk) in Chunks(bytes.AsSpan(4)))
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
                    flagMask = FlagMask(chunk);
                    break;
                case "EXCP":
                    savedFlags = BinaryPrimitives.ReadUInt32LittleEndian(chunk.AsSpan(1));
                    break;
                case "CYCL":
                    for (int offset = 4; offset < chunk.Length; offset += ClockLength)
                    {
                        clocks.Add(Clock(chunk.AsSpan(offset, ClockLength)));
                    }

                    break;
            }
        }

        return initial is null || final is null
            ? throw new InvalidDataException($"Test {number} has no state.")
            : new($"#{number} {title}", initial, final, clocks) { FlagMask = flagMask, SavedFlags = savedFlags };
    }

    // A final state may have a mask for its registers, of which only the flags' is used.
    private static ushort FlagMask(byte[] bytes)
    {
        foreach ((string name, byte[] chunk) in Chunks(bytes))
        {
            if (name == "RMSK") { return BinaryPrimitives.ReadUInt16LittleEndian(chunk.AsSpan(chunk.Length - 2)); }
        }

        return 0xFFFF;
    }

    // A state's registers follow a mask of those it gives; the final state gives only those that changed.
    private static I8086SingleStepState State(byte[] bytes, I8086Registers registers)
    {
        List<(uint Address, byte Value)> memory = [];
        byte[] queue = [];
        foreach ((string name, byte[] chunk) in Chunks(bytes))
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
                case "QUEU":
                    queue = chunk[4..];
                    break;
            }
        }

        return new(registers, memory, queue);
    }

    private static I8086Registers Registers(byte[] chunk, I8086Registers registers)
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
                _ => registers with { Flags = (I8086Flags)value }
            };
        }

        return registers;
    }

    // Byte 0 has the pins (READY in bit 2, LOCK, low when it is asserted, in 3, INTR in 4, NMI in 5, TEST's inactive level in 6), then come four bytes of
    // latched address, the segment status, memory and I/O status, BHE, the data bus, the bus status, the T-state, and the
    // queue's operation and byte.
    private static I8086SingleStepClock Clock(ReadOnlySpan<byte> bytes)
    {
        byte pins = bytes[0];
        I8086Signals signals = I8086Signals.None;
        if ((pins & 0x04) == 0) { signals |= I8086Signals.NotReady; }
        if ((pins & 0x10) != 0) { signals |= I8086Signals.InterruptRequest; }
        if ((pins & 0x20) != 0) { signals |= I8086Signals.NonMaskableInterrupt; }
        if ((pins & 0x40) != 0) { signals |= I8086Signals.Busy; }
        I8086BusState state = bytes[12] switch
        {
            0 => I8086BusState.Idle,
            1 => I8086BusState.T1,
            2 => I8086BusState.T2,
            3 => I8086BusState.T3,
            4 => I8086BusState.T4,
            5 => I8086BusState.Wait,
            _ => throw new InvalidDataException($"There is no T-state {bytes[12]}.")
        };

        return new(
            signals,
            (pins & 0x08) == 0,
            BinaryPrimitives.ReadUInt32LittleEndian(bytes[1..]),
            bytes[5] switch
            {
                0 => I8086Segment.Extra,
                1 => I8086Segment.Stack,
                2 => I8086Segment.Code,
                3 => I8086Segment.Data,
                _ => throw new InvalidDataException($"There is no segment status {bytes[5]}.")
            },
            (I8086BusCycle)bytes[11],
            state,
            (I8086QueueOperation)bytes[13],
            bytes[14]);
    }

    /// <summary>
    ///  Splits a file, or a chunk's content, into its chunks.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>The chunks.</returns>
    internal static List<(string Name, byte[] Content)> Chunks(ReadOnlySpan<byte> bytes)
    {
        List<(string Name, byte[] Content)> chunks = [];
        while (bytes.Length >= 8)
        {
            int length = BinaryPrimitives.ReadInt32LittleEndian(bytes[4..]);
            chunks.Add((Encoding.ASCII.GetString(bytes[..4]), bytes.Slice(8, length).ToArray()));
            bytes = bytes[(8 + length)..];
        }

        return chunks;
    }
}
