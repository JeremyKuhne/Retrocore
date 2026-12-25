// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;

namespace Retrocore.Tests;

/// <summary>
///  An 80286 with the tables of a small protected-mode system: two privilege levels, two tasks, a local table, and a
///  handler for each of the first 64 vectors that halts.
/// </summary>
internal sealed class I80286ProtectedMachine
{
    /// <summary>
    ///  The level 0 code segment. The selectors of level 3's segments ask for level 3.
    /// </summary>
    public const ushort KernelCode = 0x08;

    /// <summary>
    ///  The level 0 data and stack segment.
    /// </summary>
    public const ushort KernelData = 0x10;

    /// <summary>
    ///  The level 3 code segment.
    /// </summary>
    public const ushort UserCode = 0x1B;

    /// <summary>
    ///  The level 3 data and stack segment.
    /// </summary>
    public const ushort UserData = 0x23;

    /// <summary>
    ///  The running task's Task State Segment.
    /// </summary>
    public const ushort FirstTask = 0x28;

    /// <summary>
    ///  The local table.
    /// </summary>
    public const ushort LocalTable = 0x30;

    /// <summary>
    ///  Another task's Task State Segment. The task is at level 0, and begins at <see cref="TaskStart"/>.
    /// </summary>
    public const ushort SecondTask = 0x38;

    /// <summary>
    ///  A conforming code segment at level 0.
    /// </summary>
    public const ushort ConformingCode = 0x40;

    /// <summary>
    ///  The first selector left for a test.
    /// </summary>
    public const ushort Free = 0x50;

    /// <summary>
    ///  Where the global table is.
    /// </summary>
    public const uint GlobalBase = 0x1000;

    /// <summary>
    ///  Where the interrupt table is.
    /// </summary>
    public const uint InterruptBase = 0x2000;

    /// <summary>
    ///  Where the local table is.
    /// </summary>
    public const uint LocalBase = 0x3000;

    /// <summary>
    ///  Where the running task's state is.
    /// </summary>
    public const uint FirstTaskBase = 0x4000;

    /// <summary>
    ///  Where the second task's state is.
    /// </summary>
    public const uint SecondTaskBase = 0x5000;

    /// <summary>
    ///  Where the level 0 code segment is.
    /// </summary>
    public const uint KernelCodeBase = 0x1_0000;

    /// <summary>
    ///  Where the level 0 data segment is.
    /// </summary>
    public const uint KernelDataBase = 0x2_0000;

    /// <summary>
    ///  Where the level 3 code segment is.
    /// </summary>
    public const uint UserCodeBase = 0x3_0000;

    /// <summary>
    ///  Where the level 3 data segment is.
    /// </summary>
    public const uint UserDataBase = 0x4_0000;

    /// <summary>
    ///  Where the conforming code segment is.
    /// </summary>
    public const uint ConformingCodeBase = 0x5_0000;

    /// <summary>
    ///  The offset of the program under test in its code segment.
    /// </summary>
    public const ushort Start = 0x0100;

    /// <summary>
    ///  The offset in the level 0 code segment where the second task begins.
    /// </summary>
    public const ushort TaskStart = 0x0200;

    /// <summary>
    ///  Where SP begins, at either level.
    /// </summary>
    public const ushort StackTop = 0x1000;

    /// <summary>
    ///  The stack pointer the running task's state gives for level 0.
    /// </summary>
    public const ushort InnerStackTop = 0x0F00;

    private const ushort Handlers = 0x0800;
    private const int HandlerSpacing = 16;
    private const byte Halt = 0xF4;

    /// <summary>
    ///  Initializes a machine about to start.
    /// </summary>
    public I80286ProtectedMachine()
    {
        Cpu = new(Bus);
        SetDescriptor(KernelCode, KernelCodeBase, 0xFFFF, 0x9B);
        SetDescriptor(KernelData, KernelDataBase, 0xFFFF, 0x93);
        SetDescriptor(UserCode, UserCodeBase, 0xFFFF, 0xFB);
        SetDescriptor(UserData, UserDataBase, 0xFFFF, 0xF3);
        SetDescriptor(FirstTask, FirstTaskBase, 43, 0x81);
        SetDescriptor(LocalTable, LocalBase, 0x3F, 0x82);
        SetDescriptor(SecondTask, SecondTaskBase, 43, 0x81);
        SetDescriptor(ConformingCode, ConformingCodeBase, 0xFFFF, 0x9F);
        Bus.SetWord(FirstTaskBase + 2, InnerStackTop);
        Bus.SetWord(FirstTaskBase + 4, KernelData);

        // IP, flags, SP, CS, SS, DS and the local table.
        Bus.SetWord(SecondTaskBase + 14, TaskStart);
        Bus.SetWord(SecondTaskBase + 16, 2);
        Bus.SetWord(SecondTaskBase + 26, 0x0800);
        Bus.SetWord(SecondTaskBase + 36, KernelCode);
        Bus.SetWord(SecondTaskBase + 38, KernelData);
        Bus.SetWord(SecondTaskBase + 40, KernelData);
        Bus.SetWord(SecondTaskBase + 42, LocalTable);
        Bus.Memory[KernelCodeBase + TaskStart] = Halt;

        for (int vector = 0; vector < 64; vector++)
        {
            ushort offset = (ushort)(Handlers + HandlerSpacing * vector);
            SetGate(InterruptBase + 8 * (uint)vector, KernelCode, offset, 0x86);
            Bus.Memory[KernelCodeBase + offset] = Halt;
        }
    }

    /// <summary>
    ///  Gets the bus.
    /// </summary>
    public I80286TestBus Bus { get; } = new();

    /// <summary>
    ///  Gets the processor.
    /// </summary>
    public I80286Processor<I80286TestBus> Cpu { get; }

    /// <summary>
    ///  Gets the vector whose handler the processor has halted in, or -1.
    /// </summary>
    public int Vector
    {
        get
        {
            I80286Registers registers = Cpu.Registers;
            int distance = registers.IP - 1 - Handlers;
            return Cpu.IsHalted && (registers.CS & ~3) == KernelCode && distance >= 0 && distance % HandlerSpacing == 0
                ? distance / HandlerSpacing
                : -1;
        }
    }

    /// <summary>
    ///  Writes a segment's descriptor in the global table.
    /// </summary>
    /// <param name="selector">Its selector.</param>
    /// <param name="address">The segment's address.</param>
    /// <param name="limit">Its limit.</param>
    /// <param name="access">Its access rights byte.</param>
    public void SetDescriptor(ushort selector, uint address, ushort limit, byte access) =>
        WriteDescriptor(GlobalBase + (uint)(selector & ~7), address, limit, access);

    /// <summary>
    ///  Writes a segment's descriptor at an address.
    /// </summary>
    /// <param name="place">The descriptor's address.</param>
    /// <param name="address">The segment's address.</param>
    /// <param name="limit">Its limit.</param>
    /// <param name="access">Its access rights byte.</param>
    public void WriteDescriptor(uint place, uint address, ushort limit, byte access)
    {
        Bus.SetWord(place, limit);
        Bus.SetWord(place + 2, (ushort)address);
        Bus.SetWord(place + 4, (ushort)(access << 8 | (byte)(address >> 16)));
        Bus.SetWord(place + 6, 0);
    }

    /// <summary>
    ///  Writes a gate in the global table.
    /// </summary>
    /// <param name="selector">Its selector.</param>
    /// <param name="target">The selector it leads to.</param>
    /// <param name="offset">The offset it leads to.</param>
    /// <param name="access">Its access rights byte.</param>
    /// <param name="words">The words it copies from stack to stack.</param>
    public void SetGate(ushort selector, ushort target, ushort offset, byte access, int words = 0) =>
        SetGate(GlobalBase + (uint)(selector & ~7), target, offset, access, words);

    /// <summary>
    ///  Writes an interrupt's gate.
    /// </summary>
    /// <param name="vector">The interrupt's vector.</param>
    /// <param name="target">The selector it leads to.</param>
    /// <param name="offset">The offset it leads to.</param>
    /// <param name="access">Its access rights byte.</param>
    public void SetInterruptGate(int vector, ushort target, ushort offset, byte access) =>
        SetGate(InterruptBase + 8 * (uint)vector, target, offset, access);

    private void SetGate(uint place, ushort target, ushort offset, byte access, int words = 0)
    {
        Bus.SetWord(place, offset);
        Bus.SetWord(place + 2, target);
        Bus.SetWord(place + 4, (ushort)(access << 8 | words));
        Bus.SetWord(place + 6, 0);
    }

    /// <summary>
    ///  Runs the code that enters protected mode from RESET, up to the first instruction of a program.
    /// </summary>
    /// <param name="level">The program's privilege level, 0 or 3.</param>
    /// <param name="flags">The flags it starts with.</param>
    /// <param name="program">The program.</param>
    public void Begin(int level, I80286Flags flags, params byte[] program)
    {
        bool isUser = level == 3;
        program.CopyTo(Bus.Memory, (int)(isUser ? UserCodeBase : KernelCodeBase) + Start);

        // LGDT [$0600] / LIDT [$0608] / MOV AX,1 / LMSW AX / JMP KernelCode:0
        byte[] boot =
        [
            0x0F, 0x01, 0x16, 0x00, 0x06,
            0x0F, 0x01, 0x1E, 0x08, 0x06,
            0xB8, 0x01, 0x00,
            0x0F, 0x01, 0xF0,
            0xEA, 0x00, 0x00, (byte)KernelCode, 0x00
        ];

        // The first bytes the processor fetches: JMP 0:$7C00.
        byte[] reset = [0xEA, 0x00, 0x7C, 0x00, 0x00];
        reset.CopyTo(Bus.Memory, 0x1F_FFF0);
        boot.CopyTo(Bus.Memory, 0x7C00);
        Bus.SetWord(0x0600, 0xFF);
        Bus.SetWord(0x0602, (ushort)GlobalBase);
        Bus.SetWord(0x0604, 0);
        Bus.SetWord(0x0608, 64 * 8 - 1);
        Bus.SetWord(0x060A, (ushort)InterruptBase);
        Bus.SetWord(0x060C, 0);

        // MOV AX,KernelData / MOV SS,AX / MOV SP,StackTop / MOV AX,LocalTable / LLDT AX / MOV AX,FirstTask / LTR AX /
        // MOV AX,data / MOV DS,AX / MOV ES,AX, then the stack for IRET, with SS and SP when it goes to level 3.
        byte data = (byte)(isUser ? UserData : KernelData);
        List<byte> entry =
        [
            0xB8, (byte)KernelData, 0x00, 0x8E, 0xD0, 0xBC, StackTop & 0xFF, StackTop >> 8,
            0xB8, (byte)LocalTable, 0x00, 0x0F, 0x00, 0xD0,
            0xB8, (byte)FirstTask, 0x00, 0x0F, 0x00, 0xD8,
            0xB8, data, 0x00, 0x8E, 0xD8, 0x8E, 0xC0
        ];

        if (isUser)
        {
            Push(entry, UserData);
            Push(entry, StackTop);
        }

        Push(entry, (ushort)flags);
        Push(entry, isUser ? UserCode : KernelCode);
        Push(entry, Start);
        entry.Add(0xCF);
        entry.CopyTo(Bus.Memory, (int)KernelCodeBase);

        Cpu.Reset();
        ushort code = isUser ? UserCode : KernelCode;
        for (int count = 0; count < 100 && (Cpu.Registers.CS, Cpu.Registers.IP) != (code, Start); count++)
        {
            Cpu.StepInstruction();
        }

        Cpu.Registers.CS.Should().Be(code);
        Cpu.Registers.IP.Should().Be(Start);
        Cpu.PrivilegeLevel.Should().Be(level);
        Bus.Cycles.Clear();
    }

    /// <summary>
    ///  Starts a program and runs it until the processor halts or shuts down.
    /// </summary>
    /// <param name="level">The program's privilege level, 0 or 3.</param>
    /// <param name="program">The program.</param>
    public void Run(int level, params byte[] program)
    {
        Begin(level, I80286Flags.None, program);
        RunToHalt();
    }

    /// <summary>
    ///  Runs an instruction or an interrupt's entry, and puts its last writes, which the bus unit may still hold, in
    ///  memory.
    /// </summary>
    public void Step()
    {
        Cpu.StepInstruction();
        I80286Snapshot boundary = Cpu.CaptureState();
        Cpu.Run(12);
        Cpu.RestoreState(boundary);
    }

    /// <summary>
    ///  Runs until the processor halts or shuts down.
    /// </summary>
    public void RunToHalt()
    {
        for (int count = 0; count < 1000 && !Cpu.IsHalted && !Cpu.IsShutDown; count++) { Cpu.StepInstruction(); }
        Cpu.Run(12);
        (Cpu.IsHalted || Cpu.IsShutDown).Should().BeTrue("the program ends");
    }

    /// <summary>
    ///  Reads a word on the current stack.
    /// </summary>
    /// <param name="index">How many words are above it.</param>
    /// <returns>The word.</returns>
    public ushort Stack(int index) =>
        Bus.GetWord(Cpu.GetSegment(I80286Segment.Stack).Base + (ushort)(Cpu.Registers.SP + 2 * index));

    private static void Push(List<byte> program, ushort value) => program.AddRange([0x68, (byte)value, (byte)(value >> 8)]);
}
