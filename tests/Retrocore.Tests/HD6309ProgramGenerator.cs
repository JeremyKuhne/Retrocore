// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6809;

namespace Retrocore.Tests;

/// <summary>
///  Lays out programs of cases: each loads every register, then runs one instruction. Pointers are in
///  $0200-$03FF and point into $0400-$0DFF, which holds the operands.
/// </summary>
/// <param name="random">The source of the operands.</param>
/// <param name="native">Whether the program runs in native mode.</param>
internal sealed class HD6309ProgramGenerator(Random random, bool native)
{
    /// <summary>
    ///  The first instruction's address.
    /// </summary>
    internal const int Start = 0x0E00;

    /// <summary>
    ///  Where a program must end.
    /// </summary>
    internal const int Limit = 0x7E00;

    private const int Rounds = 12;
    private const int SetupLength = 33;

    private readonly List<byte> _code = [];
    private readonly Queue<Action<HD6309Operands>> _pending = new();
    private int _round;
    private int _address;

    /// <summary>
    ///  Gets the memory the program starts with.
    /// </summary>
    internal byte[] Image { get; private set; } = [];

    /// <summary>
    ///  Gets the address the program ends at.
    /// </summary>
    internal int Stop { get; private set; }

    /// <summary>
    ///  Gets whether the program runs in native mode.
    /// </summary>
    internal bool Native => native;

    /// <summary>
    ///  Gets how many cases the programs so far had.
    /// </summary>
    internal int Cases { get; private set; }

    /// <summary>
    ///  Fills an image with as many cases as fit.
    /// </summary>
    /// <returns>False once every round has run.</returns>
    internal bool BuildProgram()
    {
        if (_pending.Count == 0 && !NextRound()) { return false; }

        Image = new byte[0x10000];
        random.NextBytes(Image.AsSpan(0x0400, 0x0A00));
        for (int address = 0x0200; address < 0x0400; address++) { Image[address] = (byte)random.Next(0x05, 0x0D); }

        // The CoCo's ROM sends SWI3, SWI2 and SWI to $0100, $0103 and $0106.
        Image.AsSpan(0x0100, 0x0C).Fill(0x3B);

        // Its IRQ goes to $010C, which starts the program: the PIAs' interrupts go off and the first case follows.
        ((ReadOnlySpan<byte>)
        [
            0x86, 0x34, 0xB7, 0xFF, 0x01, 0xB7, 0xFF, 0x03, 0xB7, 0xFF, 0x21, 0xB7, 0xFF, 0x23,
            0x7E, Start >> 8, Start & 0xFF
        ]).CopyTo(Image.AsSpan(0x010C));

        Image[0xFFF2] = Image[0xFFF4] = Image[0xFFFA] = 0x01;
        Image[0xFFF5] = 0x03;
        Image[0xFFFB] = 0x06;

        // The trap's handler is in ROM on the CoCo; here it stops a case being kept.
        _address = Start;
        Append(0x11, 0x3D, native ? (byte)1 : (byte)0);

        M6809TestBus bus = new();
        Image.CopyTo(bus.Memory, 0);
        M6809Processor<M6809TestBus> cpu = HD6309OracleTests.NewProcessor(bus);
        Flush(bus);
        cpu.StepInstruction();
        while (_pending.Count > 0 && _address < Limit - 0x80)
        {
            Action<HD6309Operands> next = _pending.Peek();
            M6809Snapshot state = cpu.CaptureState();
            byte[] memory = [.. bus.Memory];
            int address = _address;
            while (true)
            {
                HD6309Operands registers = new(random);
                _address += SetupLength;
                next(registers);
                byte[] body = [.. _code];
                _code.Clear();
                _address = address;
                AppendSetup(registers);
                Append(body);
                Flush(bus);
                while (cpu.Registers.PC != _address && (cpu.Registers.MD & 0xC0) == 0)
                {
                    cpu.StepInstruction(100_000);
                }

                if ((cpu.Registers.MD & 0xC0) == 0) { break; }

                // A division by zero: draw again.
                cpu.RestoreState(state);
                memory.CopyTo(bus.Memory, 0);
                _address = address;
            }

            Cases++;
            _pending.Dequeue();
        }

        Stop = _address;
        Append(0x20, 0xFE);
        Flush(bus);
        return true;

        void Flush(M6809TestBus target)
        {
            int start = _address - _code.Count;
            for (int index = 0; index < _code.Count; index++)
            {
                Image[start + index] = target.Memory[start + index] = _code[index];
            }

            _code.Clear();
        }
    }

    private void Append(params ReadOnlySpan<byte> bytes)
    {
        _code.AddRange(bytes);
        _address += bytes.Length;
    }

    private void AppendWord(int value) => Append((byte)(value >> 8), (byte)value);

    private void AppendSetup(HD6309Operands r)
    {
        Append(0x10, 0x86);
        AppendWord(r.V);
        Append(0x1F, 0x67);
        Append(0x86, (byte)r.DP, 0x1F, 0x8B);
        Append(0x8E);
        AppendWord(r.X);
        Append(0x10, 0x8E);
        AppendWord(r.Y);
        Append(0xCE);
        AppendWord(r.U);
        Append(0x10, 0xCE);
        AppendWord(r.S);
        Append(0xCD);
        AppendWord(r.D);
        AppendWord(r.W);
        Append(0x1A, 0xAF, 0x1C, (byte)(r.CC | 0x50));
    }

    private bool NextRound()
    {
        if (_round++ == Rounds) { return false; }

        foreach (byte opcode in (byte[])
        [
            0x12, 0x14, 0x1D, 0x3A, 0x3D, 0x3F,
            0x40, 0x43, 0x44, 0x46, 0x47, 0x48, 0x49, 0x4A, 0x4C, 0x4D, 0x4F,
            0x50, 0x53, 0x54, 0x56, 0x57, 0x58, 0x59, 0x5A, 0x5C, 0x5D, 0x5F
        ])
        {
            Add(_ => Append(opcode));
        }

        foreach (byte opcode in (byte[])
        [
            0x38, 0x39, 0x3A, 0x3B, 0x3F, 0x40, 0x43, 0x44, 0x46, 0x47, 0x48, 0x49, 0x4A, 0x4C, 0x4D, 0x4F,
            0x53, 0x54, 0x56, 0x59, 0x5A, 0x5C, 0x5D, 0x5F
        ])
        {
            Add(_ => Append(0x10, opcode));
        }

        foreach (byte opcode in (byte[])
        [
            0x3F, 0x43, 0x4A, 0x4C, 0x4D, 0x4F, 0x53, 0x5A, 0x5C, 0x5D, 0x5F
        ])
        {
            Add(_ => Append(0x11, opcode));
        }

        // Real chips adjust an A of $80-$99 with C set otherwise than the 6809 does, and than MAME.
        Add(r =>
        {
            if (r.D >> 8 is >= 0x80 and <= 0x99) { r.CC &= 0xFE; }
            Append(0x19);
        });

        for (int branch = 0; branch < 16; branch++)
        {
            byte opcode = (byte)(0x20 + branch);
            Add(_ => Append(opcode, 0));
            if (branch != 0) { Add(_ => Append(0x10, opcode, 0, 0)); }
        }

        Add(_ => Append(0x16, 0, 0));
        Add(_ => Append(0x17, 0, 0));
        Add(_ => Append(0x8D, 0));
        foreach (byte opcode in (byte[])[0x1A, 0x1C]) { Add(_ => Append(opcode, RandomByte())); }
        foreach (byte opcode in (byte[])[0x34, 0x36]) { Add(_ => Append(opcode, RandomByte())); }
        foreach (byte opcode in (byte[])[0x35, 0x37]) { Add(_ => Append(opcode, (byte)(RandomByte() & 0x7F))); }
        for (int repeat = 0; repeat < 4; repeat++)
        {
            Add(_ => Append(0x1F, RegisterPair(exchange: false)));
            Add(_ => Append(0x1E, RegisterPair(exchange: true)));
            for (int operation = 0; operation < 8; operation++)
            {
                byte opcode = (byte)(0x30 + operation);
                Add(_ => Append(0x10, opcode, ArithmeticPair()));
            }
        }

        for (int operation = 0; operation < 8; operation++)
        {
            byte opcode = (byte)(0x30 + operation);
            Add(r =>
            {
                r.DP = random.Next(0x04, 0x0D);

                // %11 in the postbyte's top bits is no register.
                Append(0x11, opcode, (byte)((random.Next(3) << 6) | random.Next(0x40)), RandomByte());
            });
        }

        for (int operation = 0; operation < 4; operation++)
        {
            byte opcode = (byte)(0x38 + operation);
            Add(r =>
            {
                r.W = random.Next(0, 6);
                r.D = random.Next(0x0500, 0x0C00);
                Append(0x11, opcode, (byte)((random.Next(5) << 4) | random.Next(5)));
            });
        }

        Add(_ => Append(0x11, 0x3C, RandomByte()));

        // RTS and RTI, returning to the next case.
        Add(_ =>
        {
            Append(0x8E);
            AppendWord(_address + 5);
            Append(0x34, 0x10, 0x39);
        });

        Add(_ =>
        {
            int next = _address + 2 + 1 + 2 + 2 + (native ? 2 : 0) + 2 + 2 + 2 + 1;
            Append(0x8E);
            AppendWord(next);
            Append(0x34, 0x10, 0x34, 0x78);
            if (native) { Append(0x10, 0x38); }
            Append(0x34, 0x06, 0x86, (byte)(RandomByte() | 0x80), 0x34, 0x02, 0x3B);
        });

        Add(_ =>
        {
            Append(0x8E);
            AppendWord(_address + 9);
            Append(0x34, 0x10, 0x86, (byte)(RandomByte() & 0x7F), 0x34, 0x02, 0x3B);
        });

        AddMemoryInstructions();
        AddJumps();
        return true;
    }

    private void AddMemoryInstructions()
    {
        foreach (byte low in (byte[])[0x0, 0x3, 0x4, 0x6, 0x7, 0x8, 0x9, 0xA, 0xC, 0xF])
        {
            AddModes([], [], low, 0x60 + low, 0x70 + low, writes: true);
        }

        AddModes([], [], 0x0D, 0x6D, 0x7D, writes: false);
        foreach (byte low in (byte[])[0x1, 0x2, 0x5, 0xB])
        {
            AddModes([], middle: null, low, 0x60 + low, 0x70 + low, writes: low != 0xB);
        }

        for (int register = 0; register < 4; register++)
        {
            byte opcode = (byte)(0x30 + register);
            AddIndexed([opcode], [], writes: false);
        }

        for (int low = 0; low < 16; low++)
        {
            // Page 0; $8D and $9D-$BD are calls, and $CD is LDQ's immediate.
            bool store = low == 7 || low == 15;
            int size = low is 0x3 or 0xC or 0xE ? 2 : 1;
            if (!store && low != 0xD) { AddImmediate([(byte)(0x80 + low)], size); }
            if (!store) { AddImmediate([(byte)(0xC0 + low)], low == 0xD ? 4 : size); }
            if (low != 0xD) { AddModes([], [], 0x90 + low, 0xA0 + low, 0xB0 + low, store); }
            AddModes([], [], 0xD0 + low, 0xE0 + low, 0xF0 + low, store || low == 0xD);

            // Page $10.
            if (!store && low != 0xD) { AddImmediate([0x10, (byte)(0x80 + low)], 2); }
            if (low != 0xD) { AddModes([0x10], [], 0x90 + low, 0xA0 + low, 0xB0 + low, store); }
            if (low == 0xE) { AddImmediate([0x10, 0xCE], 2); }
            if (low >= 0xC) { AddModes([0x10], [], 0xD0 + low, 0xE0 + low, 0xF0 + low, low is 0xD or 0xF); }

            // Page $11.
            if (low is 0x0 or 0x1 or 0x6 or 0x7 or 0xB)
            {
                if (!store)
                {
                    AddImmediate([0x11, (byte)(0x80 + low)], 1);
                    AddImmediate([0x11, (byte)(0xC0 + low)], 1);
                }

                AddModes([0x11], [], 0x90 + low, 0xA0 + low, 0xB0 + low, store);
                AddModes([0x11], [], 0xD0 + low, 0xE0 + low, 0xF0 + low, store);
            }
            else if (low is 0x3 or >= 0xC)
            {
                AddImmediate([0x11, (byte)(0x80 + low)], low == 0xD ? 1 : 2);
                AddModes([0x11], [], 0x90 + low, 0xA0 + low, 0xB0 + low, writes: false);
            }
        }
    }

    private void AddJumps()
    {
        foreach (byte opcode in (byte[])[0x0E, 0x9D])
        {
            Add(r =>
            {
                r.DP = (_address + 2) >> 8;
                Append(opcode, (byte)(_address + 2));
            });
        }

        foreach (byte opcode in (byte[])[0x7E, 0xBD])
        {
            Add(_ =>
            {
                Append(opcode);
                AppendWord(_address + 2);
            });
        }

        foreach (byte opcode in (byte[])[0x6E, 0xAD])
        {
            Add(r =>
            {
                r.X = _address + 2;
                Append(opcode, 0x84);
            });

            Add(_ => Append(opcode, 0x8C, 0));
            Add(_ => Append(opcode, 0x8D, 0, 0));
            Add(r =>
            {
                r.Y = _address + 2 - r.W;
                Append(opcode, 0xAE);
            });
        }
    }

    private void Add(Action<HD6309Operands> build) => _pending.Enqueue(build);

    private void AddImmediate(byte[] opcode, int size) => Add(_ =>
    {
        Append(opcode);
        for (int index = 0; index < size; index++) { Append(RandomByte()); }
    });

    // A null middle is a random immediate byte, as OIM has.
    private void AddModes(byte[] prefix, byte[]? middle, int direct, int indexed, int extended, bool writes)
    {
        Add(r =>
        {
            r.DP = random.Next(0x04, 0x0D);
            Append([.. prefix, (byte)direct, .. middle ?? [RandomByte()]]);
            Append(RandomByte());
        });

        Add(_ =>
        {
            Append([.. prefix, (byte)extended, .. middle ?? [RandomByte()]]);
            AppendWord(Target(indirect: false));
        });

        AddIndexed([.. prefix, (byte)indexed], middle, writes);
    }

    private void AddIndexed(byte[] opcode, byte[]? middle, bool writes)
    {
        for (int repeat = 0; repeat < 4; repeat++)
        {
            Add(r =>
            {
                Append([.. opcode, .. middle ?? [RandomByte()]]);
                AppendIndexed(r, writes);
            });
        }
    }

    private int Target(bool indirect) => indirect ? random.Next(0x0210, 0x03F0) : random.Next(0x0410, 0x0DF0);

    private void AppendIndexed(HD6309Operands r, bool writes)
    {
        int register = random.Next(4);
        byte registerBits = (byte)(register << 5);
        if (random.Next(8) == 0)
        {
            int offset5 = random.Next(-16, 16);
            r.SetIndex(register, Target(indirect: false) - offset5);
            Append((byte)(registerBits | (offset5 & 0x1F)));
            return;
        }

        bool indirect = random.Next(3) == 0;
        byte postbyte = (byte)(0x80 | registerBits | (indirect ? 0x10 : 0));
        int target = Target(indirect);
        int mode = random.Next(16);
        if (indirect && mode is 0 or 2) { mode = 15; }
        switch (mode)
        {
            case 0 or 1 or 4:
                r.SetIndex(register, target);
                Append((byte)(postbyte | mode));
                return;
            case 2 or 3:
                r.SetIndex(register, target + mode - 1);
                Append((byte)(postbyte | mode));
                return;
            case 5 or 6 or 7 or 10 or 11 or 14:
                r.SetIndex(register, target - mode switch
                {
                    5 => (sbyte)r.D,
                    6 => (sbyte)(r.D >> 8),
                    7 => (sbyte)(r.W >> 8),
                    10 => (sbyte)r.W,
                    11 => r.D,
                    _ => r.W
                });

                Append((byte)(postbyte | mode));
                return;
            case 12 when !writes && !indirect:
                Append((byte)(postbyte | 12), RandomByte());
                return;
            case 8 or 12:
                byte offset8 = RandomByte();
                r.SetIndex(register, target - (sbyte)offset8);
                Append((byte)(postbyte | 8), offset8);
                return;
            case 9:
                int offset16 = random.Next(0x10000);
                r.SetIndex(register, target - offset16);
                Append((byte)(postbyte | 9));
                AppendWord(offset16);
                return;
            case 13:
                Append((byte)(postbyte | 13));
                AppendWord(target - (_address + 2));
                return;
        }

        // [address] and W's modes.
        switch (indirect ? random.Next(5) : random.Next(4))
        {
            case 0:
                r.W = target;
                Append(indirect ? (byte)0x90 : (byte)0x8F);
                return;
            case 1:
                int offset = random.Next(0x10000);
                r.W = target - offset;
                Append(indirect ? (byte)0xB0 : (byte)0xAF);
                AppendWord(offset);
                return;
            case 2:
                r.W = target;
                Append(indirect ? (byte)0xD0 : (byte)0xCF);
                return;
            case 3:
                r.W = target + 2;
                Append(indirect ? (byte)0xF0 : (byte)0xEF);
                return;
            default:
                Append(0x9F);
                AppendWord(target);
                return;
        }
    }

    // PC is never written; it would leave the program.
    private byte RegisterPair(bool exchange)
    {
        int source;
        do { source = random.Next(16); } while (exchange && source == 5);

        int destination;
        do { destination = random.Next(16); } while (destination == 5);

        return (byte)((source << 4) | destination);
    }

    // MAME stops with an error at a register arithmetic instruction of 8 bits, and takes CC and DP as 0 in one of 16.
    private byte ArithmeticPair()
    {
        byte pair;
        do { pair = RegisterPair(exchange: false); } while ((pair & 0x0F) >= 8 || pair >> 4 is 10 or 11);
        return pair;
    }

    // Values at the edges as often as others.
    private byte RandomByte() => random.Next(4) switch
    {
        0 => (byte)(random.Next(4) switch { 0 => 0x00, 1 => 0x7F, 2 => 0x80, _ => 0xFF }),
        _ => (byte)random.Next(0x100)
    };
}
