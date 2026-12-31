// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Tests;

/// <summary>
///  Programs that run in place of the CPC 464's ROM, from its reset, to compare the machine with MAME's: 32K, whose
///  first half is at <c>$0000</c> and second at <c>$C000</c>.
/// </summary>
internal static class CpcTestPrograms
{
    private const ushort InterruptVector = 0x0038;
    private const ushort Start = 0x0100;
    private const ushort Registers = 0x00E0;
    private const ushort Actions = 0x0400;
    private const ushort LowerData = 0x2000;
    private const int RomSize = 0x8000;
    private const int Upper = 0x4000;

    // DI; JP Start.
    private static readonly byte[] s_reset = [0xF3, 0xC3, Low(Start), High(Start)];

    // The firmware's 6845 registers for 50 Hz.
    private static readonly byte[] s_crtcRegisters = [63, 40, 46, 0x8E, 38, 0, 25, 30, 0, 7, 0, 0, 0x30, 0, 0x30, 0];

    // Chooses mode 1, both ROMs and BASIC's: LD BC,$7F81; OUT (C),C; LD BC,$DF00; OUT (C),C. Then sets the 6845's
    // registers from the table: LD HL,Registers; LD C,0; loop: LD B,$BC; OUT (C),C; LD B,$BD; LD A,(HL); INC HL;
    // OUT (C),A; INC C; LD A,C; CP 16; JR NZ,loop.
    private static readonly byte[] s_setUp =
    [
        0x01, 0x81, 0x7F,
        0xED, 0x49,
        0x01, 0x00, 0xDF,
        0xED, 0x49,
        0x21, Low(Registers), High(Registers),
        0x0E, 0x00,
        0x06, 0xBC,
        0xED, 0x49,
        0x06, 0xBD,
        0x7E,
        0x23,
        0xED, 0x79,
        0x0C,
        0x79,
        0xFE, 0x10,
        0x20, 0xF0
    ];

    // Waits for the vertical sync, bit 0 of port $F5xx, to be off and then on: LD B,$F5; off: IN A,(C); RRA; JR C,off;
    // on: IN A,(C); RRA; JR NC,on.
    private static readonly byte[] s_waitForSync =
        [0x06, 0xF5, 0xED, 0x78, 0x1F, 0x38, 0xFB, 0xED, 0x78, 0x1F, 0x30, 0xFB];

    /// <summary>
    ///  Makes a program that runs nearly every instruction in turn, over and over, as
    ///  <see cref="SpectrumInstructionProgram"/> does, from RAM and with interrupts off, so its
    ///  times don't depend on what its port writes reach.
    /// </summary>
    /// <returns>The ROM.</returns>
    public static byte[] CreateInstructions()
    {
        const int Header = 27;
        const int Ram = 0x4000;
        const int Screen = 0x1B00;
        const int Program = 0x6000;
        const int Table = 0x8000;
        const int Entry = 6;
        ReadOnlySpan<byte> memory = SpectrumInstructionProgram.CreateSnapshot(0x3F, ports: false).AsSpan(Header);
        ReadOnlySpan<byte> table = memory[(Table - Ram)..];
        int length = 0;
        while (table.Slice(length, 2) is not [0, 0]) { length += Entry; }
        List<byte> entries = [.. table[..length]];
        foreach (byte opcode in (ReadOnlySpan<byte>)[0x40, 0x48, 0x50, 0x70, 0x78, 0x41, 0x49, 0x71, 0x79])
        {
            entries.AddRange([0xFF, 0xF8, 0xED, opcode, 0, 0]);
        }

        // IN A,(n) and OUT (n),A, whose port's high byte is A, which is B's.
        entries.AddRange([0x01, 0xFF, 0xDB, 0xFF, 0, 0, 0x01, 0xFF, 0xD3, 0xFF, 0, 0]);
        foreach (byte opcode in (ReadOnlySpan<byte>)[0xA2, 0xA3, 0xAA, 0xAB, 0xB2, 0xB3, 0xBA, 0xBB])
        {
            // The repeated ones repeat once, but for OTIR and OTDR: MAME's take a microsecond more for it than the
            // Z80's T-states and one access a microsecond come to.
            byte count = (byte)(opcode is 0xB3 or 0xBB ? 1 : 2);
            entries.AddRange([0xFF, count, 0xED, opcode, 0, 0]);
        }

        entries.AddRange(new byte[Entry]);

        byte[] rom = Create();
        memory[..Screen].CopyTo(rom.AsSpan(LowerData));
        memory.Slice(Program - Ram, 0x100).CopyTo(rom.AsSpan(LowerData + Screen));
        entries.CopyTo(rom, Upper);
        List<byte> code = [.. s_setUp];
        AddCopy(code, LowerData, Ram, Screen);
        AddCopy(code, LowerData + Screen, Program, 0x100);
        AddCopy(code, 0xC000, Table, (ushort)entries.Count);
        code.AddRange([0xC3, Low(Program), High(Program)]);
        code.CopyTo(rom, Start);
        return rom;
    }

    /// <summary>
    ///  Makes a program that halts for each interrupt and then, after a wait of up to 120 lines with interrupts off,
    ///  writes a port: a mode byte that clears the interrupt's counter or doesn't, or the 6845's R4 or R7, which move
    ///  the vertical sync.
    /// </summary>
    /// <returns>The ROM.</returns>
    public static byte[] CreateInterrupts()
    {
        const int Count = 1800;
        byte[] rom = Create();

        // LD E,(HL); INC HL; LD D,(HL); INC HL; LD B,(HL); INC HL; LD C,(HL); INC HL; wait: DEC DE; LD A,D; OR E;
        // JR NZ,wait; OUT (C),C; EI; RET.
        ReadOnlySpan<byte> handler =
        [
            0x5E, 0x23, 0x56, 0x23, 0x46, 0x23, 0x4E, 0x23, 0x1B, 0x7A, 0xB3, 0x20, 0xFB, 0xED, 0x49, 0xFB, 0xC9
        ];

        handler.CopyTo(rom.AsSpan(InterruptVector));

        // LD SP,$8000; LD HL,Actions; IM 1. The wait for a vertical sync, then LD BC,$7F99; OUT (C),C; EI; wait: HALT;
        // JR wait.
        byte[] code =
        [
            .. s_setUp, 0x31, 0x00, 0x80, 0x21, Low(Actions), High(Actions), 0xED, 0x56, .. s_waitForSync,
            0x01, 0x99, 0x7F, 0xED, 0x49, 0xFB, 0x76, 0x18, 0xFD
        ];

        code.CopyTo(rom, Start);

        // With this seed no write of R7 is the number of the row that is being drawn, but for its first line. On a CRTC 0
        // that starts a vertical sync at once, and in MAME not.
        Random random = new(469);
        for (int action = 0; action < Count; action++)
        {
            // A wait's turn is 7 microseconds. The write comes away from a line's start and end, where MAME's shorter
            // interrupt response would put it in the line before, and every other action only gets back in step.
            int turns = 1;
            (byte port, byte value) = ((byte)0xFF, (byte)0xFF);
            if ((action & 1) == 0)
            {
                do { turns = random.Next(1, 120 * 64 / 7); } while (turns * 7 % 64 is < 16 or > 30);
                (port, value) = (action >> 1 & 7) switch
                {
                    0 => ((byte)0xBC, (byte)4),
                    1 => ((byte)0xBD, (byte)random.Next(34, 39)),
                    2 => ((byte)0xBC, (byte)7),
                    3 => ((byte)0xBD, (byte)random.Next(27, 34)),
                    4 => ((byte)0x7F, (byte)0x89),
                    5 => (port, value),
                    _ => ((byte)0x7F, (byte)0x99)
                };
            }

            byte[] entry = [Low(turns), High(turns), port, value];
            entry.CopyTo(rom, Actions + (action * entry.Length));
        }

        return rom;
    }

    /// <summary>
    ///  Makes a program that, from the interrupt 54 lines after each vertical sync starts, changes the border's colour
    ///  and one of four pens' in each of 240 lines, and the mode in every eighth, each always at the same place in the
    ///  line.
    /// </summary>
    /// <param name="wait">The microseconds to wait after the interrupt.</param>
    /// <returns>The ROM.</returns>
    public static byte[] CreatePicture(int wait)
    {
        byte[] rom = Create();
        for (int i = 0; i < 0x4000; i++) { rom[Upper + i] = (byte)((i * 37) + ((i >> 8) * 11)); }
        rom[InterruptVector] = 0xFB;
        rom[InterruptVector + 1] = 0xC9;
        List<byte> code = [.. s_setUp];
        AddCopy(code, 0xC000, 0xC000, 0x4000);

        // Gives each pen the colour of its number: LD B,$7F; LD A,15; loop: OUT (C),A; OR $40; OUT (C),A; AND $0F;
        // DEC A; JP P,loop. Then LD SP,$8000; IM 1.
        code.AddRange([0x06, 0x7F, 0x3E, 0x0F]);
        ushort pens = (ushort)(Start + code.Count);
        code.AddRange([0xED, 0x79, 0xF6, 0x40, 0xED, 0x79, 0xE6, 0x0F, 0x3D, 0xF2, Low(pens), High(pens)]);
        code.AddRange([0x31, 0x00, 0x80, 0xED, 0x56]);
        ushort frame = (ushort)(Start + code.Count);

        // The wait for a vertical sync, and LD BC,$7F99; OUT (C),C; EI; HALT for the interrupt 54 lines on, which has
        // none before it that is still waiting.
        code.Add(0xF3);
        code.AddRange(s_waitForSync);
        code.AddRange([0x01, 0x99, 0x7F, 0xED, 0x49, 0xFB, 0x76]);
        code.AddRange(Enumerable.Repeat((byte)0x00, wait));

        // 240 lines of 64 microseconds: LD DE,240; LD B,$7F; loop: LD A,E; AND 3; OUT (C),A; LD A,E; OR $40; AND $5F;
        // OUT (C),A; LD A,$10; OUT (C),A; LD A,D; RLCA; XOR E; AND $1F; OR $40; OUT (C),A; LD A,E; RRCA; RRCA; RRCA;
        // AND 3; OR $88; OUT (C),A; 12 times NOP; DEC DE; LD A,D; OR E; JP NZ,loop; JP frame.
        code.AddRange([0xF3, 0x11, 0xF0, 0x00, 0x06, 0x7F]);
        ushort loop = (ushort)(Start + code.Count);
        code.AddRange(
        [
            0x7B, 0xE6, 0x03, 0xED, 0x79, 0x7B, 0xF6, 0x40, 0xE6, 0x5F, 0xED, 0x79, 0x3E, 0x10, 0xED, 0x79,
            0x7A, 0x07, 0xAB, 0xE6, 0x1F, 0xF6, 0x40, 0xED, 0x79,
            0x7B, 0x0F, 0x0F, 0x0F, 0xE6, 0x03, 0xF6, 0x88, 0xED, 0x79,
            .. new byte[12], 0x1B, 0x7A, 0xB3, 0xC2, Low(loop), High(loop), 0xC3, Low(frame), High(frame)
        ]);

        code.CopyTo(rom, Start);
        return rom;
    }

    private static byte[] Create()
    {
        byte[] rom = new byte[RomSize];
        s_reset.CopyTo(rom, 0);
        s_crtcRegisters.CopyTo(rom, Registers);
        return rom;
    }

    // LD HL,source; LD DE,destination; LD BC,length; LDIR.
    private static void AddCopy(List<byte> code, ushort source, ushort destination, ushort length) => code.AddRange(
    [
        0x21, Low(source), High(source), 0x11, Low(destination), High(destination), 0x01, Low(length), High(length),
        0xED, 0xB0
    ]);

    private static byte Low(int value) => (byte)value;

    private static byte High(int value) => (byte)(value >> 8);
}
