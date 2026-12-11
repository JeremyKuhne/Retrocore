// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Text;
using Retrocore.Cpu.M68000;

namespace Retrocore.Tests;

/// <summary>
///  Reads a SingleStepTests m68000 file (<c>v1/*.json.bin</c>), the binary form its <c>decode.py</c> reads: tests
///  of one instruction each, with the registers, prefetch and memory before and after and every bus transaction.
/// </summary>
internal static class M68000SingleStepFile
{
    private const uint FileMagic = 0x1A3F5D71;
    private const uint TestMagic = 0xABC12367;
    private const uint NameMagic = 0x89ABCDEF;
    private const uint StateMagic = 0x01234567;
    private const uint TransactionMagic = 0x456789AB;

    /// <summary>
    ///  Reads every test in a file.
    /// </summary>
    /// <param name="bytes">The file's bytes.</param>
    /// <returns>The tests.</returns>
    public static List<M68000SingleStepTest> Read(ReadOnlySpan<byte> bytes)
    {
        int position = 0;
        Expect(bytes, ref position, FileMagic);
        int count = (int)UInt(bytes, ref position);
        List<M68000SingleStepTest> tests = [with(capacity: count)];
        for (int index = 0; index < count; index++)
        {
            UInt(bytes, ref position);
            Expect(bytes, ref position, TestMagic);
            UInt(bytes, ref position);
            Expect(bytes, ref position, NameMagic);
            int length = (int)UInt(bytes, ref position);
            string name = Encoding.UTF8.GetString(bytes.Slice(position, length));
            position += length;
            M68000SingleStepState initial = State(bytes, ref position);
            M68000SingleStepState final = State(bytes, ref position);
            UInt(bytes, ref position);
            Expect(bytes, ref position, TransactionMagic);
            int clocks = (int)UInt(bytes, ref position);
            int transactionCount = (int)UInt(bytes, ref position);
            List<M68000Transaction> transactions = [with(capacity: transactionCount)];
            for (int transaction = 0; transaction < transactionCount; transaction++)
            {
                byte kind = bytes[position++];
                int cycles = (int)UInt(bytes, ref position);
                if (kind == 0)
                {
                    transactions.Add(new(M68000TransactionKind.Idle, cycles, 0, 0, 0, M68000DataStrobes.None));
                    continue;
                }

                uint functionCode = UInt(bytes, ref position);
                uint address = UInt(bytes, ref position);
                uint data = UInt(bytes, ref position);
                uint upper = UInt(bytes, ref position);
                uint lower = UInt(bytes, ref position);
                M68000DataStrobes strobes = (upper != 0 ? M68000DataStrobes.Upper : 0) | (lower != 0 ? M68000DataStrobes.Lower : 0);
                transactions.Add(new((M68000TransactionKind)kind, cycles, (int)functionCode, address, (ushort)data, strobes));
            }

            tests.Add(new(name, initial, final, transactions, clocks));
        }

        return tests;
    }

    private static M68000SingleStepState State(ReadOnlySpan<byte> bytes, ref int position)
    {
        UInt(bytes, ref position);
        Expect(bytes, ref position, StateMagic);
        uint[] values = new uint[19];
        for (int index = 0; index < values.Length; index++) { values[index] = UInt(bytes, ref position); }
        ushort ir = (ushort)UInt(bytes, ref position);
        ushort irc = (ushort)UInt(bytes, ref position);
        int count = (int)UInt(bytes, ref position);
        List<(uint Address, ushort Value)> memory = [with(capacity: count)];
        for (int index = 0; index < count; index++)
        {
            uint address = UInt(bytes, ref position);
            ushort value = BinaryPrimitives.ReadUInt16LittleEndian(bytes[position..]);
            position += 2;
            memory.Add((address, value));
        }

        M68000Registers registers = new()
        {
            D0 = values[0],
            D1 = values[1],
            D2 = values[2],
            D3 = values[3],
            D4 = values[4],
            D5 = values[5],
            D6 = values[6],
            D7 = values[7],
            A0 = values[8],
            A1 = values[9],
            A2 = values[10],
            A3 = values[11],
            A4 = values[12],
            A5 = values[13],
            A6 = values[14],
            UserStackPointer = values[15],
            SupervisorStackPointer = values[16],
            StatusRegister = (ushort)values[17],
            ProgramCounter = values[18]
        };

        return new(registers, ir, irc, memory);
    }

    private static uint UInt(ReadOnlySpan<byte> bytes, ref int position)
    {
        uint value = BinaryPrimitives.ReadUInt32LittleEndian(bytes[position..]);
        position += 4;
        return value;
    }

    private static void Expect(ReadOnlySpan<byte> bytes, ref int position, uint magic)
    {
        uint value = UInt(bytes, ref position);
        if (value != magic)
        {
            throw new InvalidDataException($"Expected ${magic:X8} at {position - 4}, found ${value:X8}.");
        }
    }
}
