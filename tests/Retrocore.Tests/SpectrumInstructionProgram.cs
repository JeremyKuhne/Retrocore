// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;

namespace Retrocore.Tests;

/// <summary>
///  A Spectrum program that runs nearly every instruction of the Z80 in the RAM that the ULA shares, on data there too,
///  and reads and writes ports whose addresses are and aren't the ULA's or in that RAM. Run round and round, each comes
///  at many places in the picture, so that a trace of it shows every way the ULA stops the Z80's clock and what it
///  leaves on the data bus.
/// </summary>
/// <remarks>
///  <para>
///   It leaves out <c>HALT</c>, <c>EI</c>, <c>RST</c> and <c>JP (HL)</c>, and prefixes that do nothing. Each
///   instruction comes from a table in the RAM above, as the value for BC and four bytes, and is run in one place with
///   the other registers set again.
///  </para>
/// </remarks>
internal static class SpectrumInstructionProgram
{
    private const ushort Wait = 0xF000;
    private const ushort Entry = 0x6000;

    private const ushort Slot = 0x6060;
    private const ushort AfterSlot = Slot + 4;
    private const ushort Pointer = 0x7E00;
    private const ushort Stack = 0x7F00;
    private const ushort Data = 0x5010;
    private const ushort Table = 0x8000;
    private const ushort Counter = 0x4103;

    // Ports: the ULA's and another, each in the shared RAM and out of it, and a last one that no Spectrum device has.
    private static readonly ushort[] s_ports = [0x40FE, 0x40FF, 0x01FE, 0x01FF, 0xC1FF];

    /// <summary>
    ///  Makes the program as a <c>.sna</c> snapshot of a 48K Spectrum about to run it.
    /// </summary>
    /// <param name="interruptPage">
    ///  The Z80's I register, which is on the address bus's upper half while it refreshes the RAM.
    /// </param>
    /// <param name="ports">Whether to use ports besides the one write of the ULA's before each instruction.</param>
    /// <returns>The file: 27 bytes of registers, then the 48K of RAM.</returns>
    public static byte[] CreateSnapshot(byte interruptPage, bool ports = true)
    {
        byte[] file = new byte[27 + 0xC000];
        Span<byte> ram = file.AsSpan(27);
        for (int address = 0x4000; address < 0x5B00; address++)
        {
            ram[address - 0x4000] = (byte)((address * 37) + ((address >> 8) * 11));
        }

        Program(interruptPage).CopyTo(ram[(Entry - 0x4000)..]);
        CreateTable(ports).CopyTo(ram[(Table - 0x4000)..]);
        BinaryPrimitives.WriteUInt16LittleEndian(ram[(Stack - 0x4000)..], Wait);

        // Where the first frame starts is MAME's own affair, so let it pass, out of the shared RAM.
        ReadOnlySpan<byte> wait =
        [
            0xF3,                               // DI
            0x01, 0x8C, 0x0A,                   // LD BC,2700
            0x0B,                               // DEC BC
            0x78,                               // LD A,B
            0xB1,                               // OR C
            0x20, 0xFB,                         // JR NZ,-5
            0xC3, Low(Entry), High(Entry)       // JP Entry
        ];

        wait.CopyTo(ram[(Wait - 0x4000)..]);

        SetRegisters(file);
        return file;
    }

    /// <summary>
    ///  Makes a 128's <c>.sna</c> snapshot of a 48K machine's, with the pages that has not empty.
    /// </summary>
    /// <param name="file">The 48K machine's.</param>
    /// <param name="bank">The bank register.</param>
    /// <returns>The file.</returns>
    public static byte[] To128(byte[] file, byte bank)
    {
        ushort stack = BinaryPrimitives.ReadUInt16LittleEndian(file.AsSpan(23));
        byte[] result = [.. file, .. file.AsSpan(27 + stack - 0x4000, 2), bank, 0, .. new byte[5 * 0x4000]];
        BinaryPrimitives.WriteUInt16LittleEndian(result.AsSpan(23), (ushort)(stack + 2));
        return result;
    }

    /// <summary>
    ///  Leaves out of a trace the clocks at the bytes after an instruction. After a prefixed one MAME counts part of
    ///  the next one's time as its own; the clocks after them show that the times are right together.
    /// </summary>
    /// <param name="row">The row.</param>
    /// <returns>The row, without its clock if it is one of those.</returns>
    public static ColecoTraceRow WithoutSlotClocks(ColecoTraceRow row) =>
        row.PC is > Slot and < AfterSlot ? row with { Clocks = 0 } : row;

    /// <summary>
    ///  Makes a <c>.sna</c> snapshot of a program that, from each frame's interrupt on, changes the border's colour and
    ///  an attribute every 61 T-states or, where the ULA stops the Z80's clock, a little more.
    /// </summary>
    /// <returns>The file.</returns>
    public static byte[] CreatePictureSnapshot()
    {
        byte[] file = new byte[27 + 0xC000];
        Span<byte> ram = file.AsSpan(27);
        for (int i = 0; i < 0x1800; i++) { ram[i] = (byte)((i * 37) + ((i >> 8) * 11)); }
        for (int i = 0x1800; i < 0x1B00; i++) { ram[i] = (byte)i; }

        // The interrupt table, all $FD, and the handler at $FDFD.
        ram.Slice(0xBE00, 0x101).Fill(0xFD);
        ReadOnlySpan<byte> handler = [0xFB, 0xC9];
        handler.CopyTo(ram[0xBDFD..]);
        ReadOnlySpan<byte> program =
        [
            0x3E, 0xFE,         // LD A,$FE
            0xED, 0x47,         // LD I,A
            0xED, 0x5E,         // IM 2
            0xFB,               // EI
            0x76,               // HALT
            0x01, 0xE8, 0x03,   // LD BC,1000
            0x26, 0x59,         // LD H,$59
            0xED, 0x57,         // LD A,I, for an odd number of T-states
            0x79,               // LD A,C
            0xD3, 0xFE,         // OUT ($FE),A
            0x69,               // LD L,C
            0x71,               // LD (HL),C
            0x0B,               // DEC BC
            0x78,               // LD A,B
            0xB1,               // OR C
            0x20, 0xF4,         // JR NZ,-12
            0x18, 0xEC          // JR -20
        ];

        program.CopyTo(ram[(Wait - 0x4000)..]);
        BinaryPrimitives.WriteUInt16LittleEndian(ram[(Stack - 0x4000)..], Wait);
        SetRegisters(file);
        return file;
    }

    private static void SetRegisters(byte[] file)
    {
        // I, HL', DE', BC', AF', HL, DE, BC, IY, IX, IFF2, R, AF, SP, the interrupt mode and the border.
        file[0] = 0x3F;
        for (int i = 0; i < 9; i++)
        {
            BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(1 + (i * 2)), (ushort)((i + 1) * 0x1111));
        }

        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(21), 0xAAAA);
        BinaryPrimitives.WriteUInt16LittleEndian(file.AsSpan(23), Stack);
        file[25] = 1;
        file[26] = 2;
    }

    private static byte[] Program(byte interruptPage)
    {
        List<byte> code =
        [
            0x3E, interruptPage,                // LD A,n
            0xED, 0x47,                         // LD I,A
            0xED, 0x4F,                         // LD R,A
            0x21, Low(Table), High(Table),      // LD HL,Table
            0x22, Low(Pointer), High(Pointer)   // LD (Pointer),HL
        ];

        int next = Entry + code.Count;
        code.AddRange(
        [
            0xED, 0x7B, Low(Pointer), High(Pointer),    // LD SP,(Pointer)
            0xC1,                                       // POP BC
            0xE1,                                       // POP HL
            0x22, Low(Slot), High(Slot),                // LD (Slot),HL
            0xE1,                                       // POP HL
            0x22, Low(Slot + 2), High(Slot + 2),        // LD (Slot+2),HL
            0xED, 0x73, Low(Pointer), High(Pointer),    // LD (Pointer),SP
            0x78,                                       // LD A,B
            0xB1,                                       // OR C
            0xCA, Low(Entry), High(Entry),              // JP Z,Entry
            0x31, Low(Stack), High(Stack),              // LD SP,Stack
            0x21, Low(AfterSlot), High(AfterSlot),      // LD HL,AfterSlot
            0x22, Low(Stack), High(Stack),              // LD (Stack),HL
            0x21, Low(Data), High(Data),                // LD HL,Data
            0x11, Low(Data + 0x101), High(Data + 0x101),
            0xDD, 0x21, Low(Data + 0x20), High(Data + 0x20),
            0xFD, 0x21, Low(Data + 0x40), High(Data + 0x40),
            0xAF,                                       // XOR A
            0xD3, 0xFE,                                 // OUT ($FE),A, so that the tape input is low
            0x78                                        // LD A,B
        ]);

        while (code.Count < AfterSlot - Entry) { code.Add(0x00); }
        code.AddRange([0xC3, Low(next), High(next)]);
        return [.. code];
    }

    private static byte[] CreateTable(bool ports)
    {
        List<byte> table = [];
        AddUnprefixed(table, ports);
        for (int opcode = 0; opcode < 0x100; opcode++) { Add(table, Counter, 0xCB, (byte)opcode); }
        AddExtended(table, ports);
        AddUnprefixed(table, ports, 0xDD);
        AddUnprefixed(table, ports, 0xFD);
        for (int opcode = 0; opcode < 0x100; opcode++) { Add(table, Counter, 0xDD, 0xCB, 3, (byte)opcode); }

        // BC of 0 ends it.
        table.AddRange([0, 0, 0, 0, 0, 0]);
        return [.. table];
    }

    private static void AddUnprefixed(List<byte> table, bool ports, params byte[] prefix)
    {
        for (int value = 0; value < 0x100; value++)
        {
            byte opcode = (byte)value;
            bool indexed = prefix.Length > 0;
            switch (opcode)
            {
                // A prefix does nothing to an instruction without HL, H, L or (HL), and MAME times those otherwise than
                // it does the same instructions with no prefix.
                case byte without when indexed && !UsesIndex(without):
                    break;

                // HALT, EI, JP (HL), the prefixes and RST.
                case 0x76 or 0xFB or 0xE9 or 0xCB or 0xDD or 0xED or 0xFD:
                case byte restart when (restart & 0xC7) == 0xC7:
                    break;

                case 0xD3 or 0xDB:
                    foreach (ushort port in ports ? s_ports : []) { Add(table, port, [.. prefix, opcode, Low(port)]); }
                    break;

                case 0x01 or 0x11 or 0x21 or 0x31 or 0x22 or 0x2A or 0x32 or 0x3A:
                    Add(table, Counter, [.. prefix, opcode, Low(Data + 5), High(Data + 5)]);
                    break;

                // JP and CALL.
                case 0xC3 or 0xCD:
                case byte jump when (jump & 0xC7) is 0xC2 or 0xC4:
                    Add(table, Counter, [.. prefix, opcode, Low(AfterSlot), High(AfterSlot)]);
                    break;

                case 0x36 when indexed:
                    Add(table, Counter, [.. prefix, opcode, 3, 0x99]);
                    break;

                case byte immediate when (immediate & 0xC7) is 0x06 or 0xC6:
                    Add(table, Counter, [.. prefix, opcode, 0x37]);
                    break;

                // (IX+d) and (IY+d).
                case 0x34 or 0x35 or (>= 0x70 and < 0x78) when indexed:
                case byte read when indexed && read is >= 0x40 and < 0xC0 && (read & 7) == 6:
                    Add(table, Counter, [.. prefix, opcode, 2]);
                    break;

                default:
                    Add(table, Counter, [.. prefix, opcode]);
                    break;
            }
        }
    }

    private static bool UsesIndex(byte opcode) => opcode switch
    {
        0x09 or 0x19 or 0x29 or 0x39 or 0xE1 or 0xE3 or 0xE5 or 0xF9 => true,
        >= 0x21 and <= 0x26 or >= 0x2A and <= 0x2E or >= 0x34 and <= 0x36 => true,
        >= 0x40 and < 0x80 => (opcode & 7) is 4 or 5 or 6 || (opcode & 0x38) is 0x20 or 0x28 or 0x30,
        >= 0x80 and < 0xC0 => (opcode & 7) is 4 or 5 or 6,
        _ => false
    };

    private static void AddExtended(List<byte> table, bool ports)
    {
        for (int value = 0x40; value < 0x80; value++)
        {
            byte opcode = (byte)value;
            switch (opcode & 7)
            {
                case 0 or 1:
                    foreach (ushort port in ports ? s_ports : []) { Add(table, port, 0xED, opcode); }
                    break;

                case 3:
                    Add(table, Counter, 0xED, opcode, Low(Data + 5), High(Data + 5));
                    break;

                // LD I,A would lose the I that the test is for.
                default:
                    if (opcode != 0x47) { Add(table, Counter, 0xED, opcode); }
                    break;
            }
        }

        foreach (byte opcode in (ReadOnlySpan<byte>)[0xA0, 0xA1, 0xA8, 0xA9, 0xB0, 0xB1, 0xB8, 0xB9])
        {
            Add(table, 4, 0xED, opcode);
        }

        if (!ports) { return; }
        foreach (byte opcode in (ReadOnlySpan<byte>)[0xA2, 0xA3, 0xAA, 0xAB, 0xB2, 0xB3, 0xBA, 0xBB])
        {
            foreach (ushort port in (ReadOnlySpan<ushort>)[0x42FE, 0x42FF, 0x02FE, 0x02FF])
            {
                Add(table, port, 0xED, opcode);
            }
        }
    }

    private static void Add(List<byte> table, ushort bc, params ReadOnlySpan<byte> instruction)
    {
        table.AddRange([Low(bc), High(bc)]);
        for (int i = 0; i < 4; i++) { table.Add(i < instruction.Length ? instruction[i] : (byte)0); }
    }

    private static byte Low(int value) => (byte)value;

    private static byte High(int value) => (byte)(value >> 8);
}
