// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;
using M = Retrocore.Tests.I80286ProtectedMachine;

namespace Retrocore.Tests;

/// <summary>
///  The 80286's protected mode does what Intel's 80286 Programmer's Reference Manual (210498-005) says: descriptors and
///  their checks, gates, privilege levels, tasks, exceptions and the instructions that serve them. Tests that follow a
///  real 80286 instead say so.
/// </summary>
[TestClass]
public class I80286ProtectedModeTests
{
    private const byte Halt = 0xF4;

    private const int DoubleFault = 8;
    private const int InvalidTask = 10;
    private const int NotPresent = 11;
    private const int StackFault = 12;
    private const int GeneralProtection = 13;

    /// <summary>
    ///  RESET's code enters protected mode, loads every table and segment register, and marks the descriptors.
    /// </summary>
    [TestMethod]
    public void BootEntersProtectedMode()
    {
        M machine = new();
        machine.SetDescriptor(M.UserData, M.UserDataBase, 0xFFFF, 0xF2);
        machine.Run(3, Halt);

        // HLT is for level 0 only.
        machine.Vector.Should().Be(GeneralProtection);
        I80286Processor<I80286TestBus> cpu = machine.Cpu;
        cpu.IsProtected.Should().BeTrue();
        cpu.MachineStatus.Should().Be(I80286MachineStatus.ProtectionEnable);
        cpu.GlobalDescriptorTable.Should().Be(new I80286TableRegister(M.GlobalBase, 0xFF));
        cpu.InterruptDescriptorTable.Should().Be(new I80286TableRegister(M.InterruptBase, 0x1FF));
        cpu.LocalDescriptorTable.Should().Be(new I80286SegmentRegister(M.LocalTable, M.LocalBase, 0x3F, 0x82));
        cpu.TaskRegister.Should().Be(new I80286SegmentRegister(M.FirstTask, M.FirstTaskBase, 43, 0x83));
        cpu.GetSegment(I80286Segment.Data).Should().Be(new I80286SegmentRegister(M.UserData, M.UserDataBase, 0xFFFF, 0xF3));
        machine.Bus.Memory[M.GlobalBase + (M.UserData & ~7) + 5].Should().Be(0xF3, "loading a segment sets its accessed bit");
        machine.Bus.Memory[M.GlobalBase + M.FirstTask + 5].Should().Be(0x83, "LTR marks the task busy");
    }

    /// <summary>
    ///  A segment register takes only a segment the program may use, and otherwise the selector is the error code
    ///  (Programmer's Reference Manual, MOV).
    /// </summary>
    /// <param name="level">The program's level.</param>
    /// <param name="register">The register: 0 for ES, 2 for SS and 3 for DS.</param>
    /// <param name="selector">The selector.</param>
    /// <param name="access">The descriptor's access rights byte.</param>
    /// <param name="vector">The exception, or -1 when there is none.</param>
    [TestMethod]
    [DataRow(0, 3, 0x50, 0x92, -1)]
    [DataRow(0, 3, 0x53, 0x92, GeneralProtection, DisplayName = "RPL above DPL")]
    [DataRow(0, 3, 0x53, 0xF0, -1, DisplayName = "read-only data")]
    [DataRow(0, 0, 0x50, 0x9A, -1, DisplayName = "readable code")]
    [DataRow(0, 0, 0x50, 0x98, GeneralProtection, DisplayName = "code that can't be read")]
    [DataRow(0, 3, 0x53, 0x9E, -1, DisplayName = "conforming code from any level")]
    [DataRow(0, 3, 0x50, 0x12, NotPresent)]
    [DataRow(0, 3, 0x50, 0x82, GeneralProtection, DisplayName = "a local table")]
    [DataRow(0, 3, 0x100, 0x92, GeneralProtection, DisplayName = "beyond the global table")]
    [DataRow(0, 3, 0x44, 0x92, GeneralProtection, DisplayName = "beyond the local table")]
    [DataRow(0, 3, 0x00, 0x92, -1, DisplayName = "null")]
    [DataRow(0, 2, 0x50, 0x92, -1)]
    [DataRow(0, 2, 0x50, 0x90, GeneralProtection, DisplayName = "a stack that can't be written")]
    [DataRow(0, 2, 0x50, 0xB2, GeneralProtection, DisplayName = "a stack for another level")]
    [DataRow(0, 2, 0x51, 0x92, GeneralProtection, DisplayName = "a stack selector for another level")]
    [DataRow(0, 2, 0x50, 0x12, StackFault, DisplayName = "a stack not present")]
    [DataRow(0, 2, 0x00, 0x92, GeneralProtection, DisplayName = "a null stack")]
    [DataRow(3, 3, 0x50, 0x92, GeneralProtection, DisplayName = "a level 0 segment from level 3")]
    [DataRow(3, 3, 0x50, 0xF2, -1)]
    public void SegmentLoadsAreChecked(int level, int register, int selector, int access, int vector)
    {
        M machine = new();
        machine.SetDescriptor(M.Free, 0x6_0000, 0x1234, (byte)access);

        // MOV AX,selector / MOV register,AX / HLT, or from level 3 INT $20.
        machine.SetInterruptGate(0x20, M.KernelCode, 0x0A00, 0xE6);
        byte end = level == 0 ? Halt : (byte)0xCD;
        machine.Run(level, 0xB8, (byte)selector, (byte)(selector >> 8), 0x8E, (byte)(0xC0 | register << 3), end, 0x20);
        if (vector < 0)
        {
            I80286SegmentRegister loaded = machine.Cpu.GetSegment((I80286Segment)register);
            machine.Vector.Should().Be(level == 0 ? -1 : 0x20);
            loaded.Should().Be(
                selector == 0
                    ? new I80286SegmentRegister(0, 0, 0, 0)
                    : new I80286SegmentRegister((ushort)selector, 0x6_0000, 0x1234, (byte)(access | 1)));

            return;
        }

        machine.Vector.Should().Be(vector);
        machine.Stack(0).Should().Be((ushort)(selector & 0xFFFC), "the error code is the selector");
        machine.Stack(1).Should().Be(M.Start + 3, "the instruction can start again");
    }

    /// <summary>
    ///  A segment register that is null, or an access past a limit or of the wrong kind, faults when it is used, and
    ///  the stack segment has an exception of its own. A segment that expands down holds what is past its limit.
    /// </summary>
    /// <param name="access">The segment's access rights byte.</param>
    /// <param name="offset">The offset used, with the limit at <c>$1234</c>.</param>
    /// <param name="writes">Whether the program writes.</param>
    /// <param name="inStack">Whether the segment is in SS rather than DS.</param>
    /// <param name="vector">The exception, or -1 when there is none.</param>
    [TestMethod]
    [DataRow(0x92, 0x1233, true, false, -1)]
    [DataRow(0x92, 0x1234, true, false, GeneralProtection, DisplayName = "the word's second byte is past the limit")]
    [DataRow(0x90, 0x0000, false, false, -1, DisplayName = "read-only data")]
    [DataRow(0x90, 0x0000, true, false, GeneralProtection, DisplayName = "a write to read-only data")]
    [DataRow(0x9A, 0x0000, false, false, -1, DisplayName = "code read as data")]
    [DataRow(0x9A, 0x0000, true, false, GeneralProtection, DisplayName = "a write to code")]
    [DataRow(0x96, 0x1234, false, false, GeneralProtection, DisplayName = "expand down, at the limit")]
    [DataRow(0x96, 0x1235, false, false, -1, DisplayName = "expand down, past the limit")]
    [DataRow(0x96, 0xFFFE, true, false, -1, DisplayName = "expand down, the last word")]
    [DataRow(0x96, 0xFFFF, false, false, GeneralProtection, DisplayName = "expand down, a word that wraps")]
    [DataRow(0x92, 0x1234, false, true, StackFault, DisplayName = "the stack segment")]
    [DataRow(0x00, 0x0000, false, false, GeneralProtection, DisplayName = "a null DS")]
    public void AccessesAreChecked(int access, int offset, bool writes, bool inStack, int vector)
    {
        M machine = new();
        machine.SetDescriptor(M.Free, 0x6_0000, 0x1234, (byte)access);
        byte selector = access == 0 ? (byte)0 : (byte)M.Free;

        // MOV AX,selector / MOV segment,AX / NOP / MOV CX,[offset] or MOV [offset],CX, from DS or SS / HLT. An interrupt
        // finds a stack in either case.
        machine.Run(
            0,
            [0xB8, selector, 0, 0x8E, inStack ? (byte)0xD0 : (byte)0xD8, 0x90,
                inStack ? (byte)0x36 : (byte)0x3E, writes ? (byte)0x89 : (byte)0x8B, 0x0E, (byte)offset, (byte)(offset >> 8), Halt]);

        machine.Vector.Should().Be(vector);
        if (vector >= 0)
        {
            machine.Stack(0).Should().Be(0, "a limit has no selector for an error code");
            machine.Stack(1).Should().Be(M.Start + 6);
        }
    }

    /// <summary>
    ///  A far CALL and RETF within the level, straight and through a gate, whose offset the instruction's is not.
    /// </summary>
    /// <param name="selector">The code segment, or the gate to <c>KernelCode:$0300</c>.</param>
    /// <param name="offset">The instruction's offset.</param>
    [TestMethod]
    [DataRow((int)M.KernelCode, 0x0300)]
    [DataRow((int)M.Free, 0x7777)]
    public void CallAndReturnWithinALevel(int selector, int offset)
    {
        M machine = new();
        machine.SetGate(M.Free, M.KernelCode, 0x0300, 0x84);
        machine.Bus.Memory[M.KernelCodeBase + 0x0300] = 0xCB;
        machine.Begin(0, I80286Flags.None, 0x9A, (byte)offset, (byte)(offset >> 8), (byte)selector, 0x00, Halt);
        machine.Step();
        (machine.Cpu.Registers.CS, machine.Cpu.Registers.IP).Should().Be((M.KernelCode, (ushort)0x0300));
        machine.Stack(0).Should().Be(M.Start + 5);
        machine.Stack(1).Should().Be(M.KernelCode);
        machine.RunToHalt();
        machine.Cpu.Registers.IP.Should().Be(M.Start + 6);
        machine.Cpu.Registers.SP.Should().Be(M.StackTop);
    }

    /// <summary>
    ///  CALL checks a code segment's descriptor and a gate's, with the selector as the error code.
    /// </summary>
    /// <param name="selector">The CALL's selector.</param>
    /// <param name="access">The access rights byte of the descriptor at <c>$50</c>.</param>
    /// <param name="target">The gate's selector, or 0 when the descriptor is no gate.</param>
    /// <param name="level">The program's level.</param>
    /// <param name="vector">The exception.</param>
    /// <param name="error">The error code.</param>
    [TestMethod]
    [DataRow(0x00, 0x9A, 0, 0, GeneralProtection, 0x00, DisplayName = "null")]
    [DataRow(0x100, 0x9A, 0, 0, GeneralProtection, 0x100, DisplayName = "beyond the table")]
    [DataRow(0x50, 0x92, 0, 0, GeneralProtection, 0x50, DisplayName = "data")]
    [DataRow(0x50, 0x1A, 0, 0, NotPresent, 0x50, DisplayName = "code not present")]
    [DataRow(0x50, 0xFA, 0, 0, GeneralProtection, 0x50, DisplayName = "code of an outer level")]
    [DataRow(0x50, 0x9A, 0, 3, GeneralProtection, 0x50, DisplayName = "code of an inner level")]
    [DataRow(0x50, 0x82, 0, 0, GeneralProtection, 0x50, DisplayName = "a local table")]
    [DataRow(0x53, 0x84, M.KernelCode, 3, GeneralProtection, 0x50, DisplayName = "a gate of an inner level")]
    [DataRow(0x53, 0x64, M.KernelCode, 3, NotPresent, 0x50, DisplayName = "a gate not present")]
    [DataRow(0x50, 0x84, 0, 0, GeneralProtection, 0x00, DisplayName = "a gate to null")]
    [DataRow(0x50, 0x84, M.KernelData, 0, GeneralProtection, M.KernelData, DisplayName = "a gate to data")]
    [DataRow(0x50, 0x84, M.UserCode, 0, GeneralProtection, 0x18, DisplayName = "a gate to an outer level")]
    [DataRow(0x50, 0x86, M.KernelCode, 0, GeneralProtection, 0x50, DisplayName = "an interrupt gate")]
    public void CallsAreChecked(int selector, int access, int target, int level, int vector, int error)
    {
        M machine = new();
        if ((access & 0x10) != 0 || target == 0 && access != 0x84)
        {
            machine.SetDescriptor(M.Free, 0x6_0000, 0xFFFF, (byte)access);
        }
        else
        {
            machine.SetGate(M.Free, (ushort)target, 0x0300, (byte)access);
        }

        machine.Run(level, 0x9A, 0x00, 0x00, (byte)selector, (byte)(selector >> 8));
        machine.Vector.Should().Be(vector);
        machine.Stack(0).Should().Be((ushort)error);
        machine.Stack(1).Should().Be(M.Start);
    }

    /// <summary>
    ///  A call gate to an inner level switches to the stack the task's state gives, copies the parameters to it, and
    ///  RETF gives both stacks' parameters up.
    /// </summary>
    [TestMethod]
    public void CallGateChangesLevels()
    {
        M machine = new();
        machine.SetGate(M.Free, M.KernelCode, 0x0300, 0xE4, words: 2);
        machine.SetInterruptGate(0x20, M.KernelCode, 0x0A00, 0xE6);

        // The routine: MOV AX,KernelData / MOV DS,AX / RETF 4
        byte[] routine = [0xB8, (byte)M.KernelData, 0x00, 0x8E, 0xD8, 0xCA, 0x04, 0x00];
        routine.CopyTo(machine.Bus.Memory, M.KernelCodeBase + 0x0300);

        // PUSH $1111 / PUSH $2222 / CALL gate / INT $20
        machine.Begin(
            3,
            I80286Flags.None,
            0x68, 0x11, 0x11, 0x68, 0x22, 0x22, 0x9A, 0x00, 0x00, (byte)(M.Free | 3), 0x00, 0xCD, 0x20);

        for (int count = 0; count < 3; count++) { machine.Step(); }
        I80286Processor<I80286TestBus> cpu = machine.Cpu;
        cpu.PrivilegeLevel.Should().Be(0);
        (cpu.Registers.CS, cpu.Registers.IP).Should().Be((M.KernelCode, (ushort)0x0300));
        (cpu.Registers.SS, cpu.Registers.SP).Should().Be((M.KernelData, (ushort)(M.InnerStackTop - 12)));
        Enumerable.Range(0, 6).Select(machine.Stack).Should().Equal(
            M.Start + 11,
            M.UserCode,
            0x2222,
            0x1111,
            M.StackTop - 4,
            M.UserData);

        for (int count = 0; count < 3; count++) { cpu.StepInstruction(); }
        cpu.PrivilegeLevel.Should().Be(3);
        (cpu.Registers.CS, cpu.Registers.IP).Should().Be((M.UserCode, (ushort)(M.Start + 11)));
        (cpu.Registers.SS, cpu.Registers.SP).Should().Be((M.UserData, M.StackTop));
        cpu.GetSegment(I80286Segment.Data).IsValid.Should().BeFalse("level 3 may not use level 0's data");
        cpu.Registers.DS.Should().Be(0);
        cpu.Registers.ES.Should().Be(M.UserData);
        machine.RunToHalt();
        machine.Cpu.Registers.IP.Should().Be(0x0A01);
    }

    /// <summary>
    ///  JMP can't change levels through a gate, and a conforming segment runs at its caller's level.
    /// </summary>
    [TestMethod]
    public void JumpsKeepTheirLevel()
    {
        M machine = new();
        machine.SetGate(M.Free, M.KernelCode, 0x0300, 0xE4);
        machine.Run(3, 0xEA, 0x00, 0x00, (byte)(M.Free | 3), 0x00);
        machine.Vector.Should().Be(GeneralProtection);
        machine.Stack(0).Should().Be(M.KernelCode);

        machine = new();
        machine.Begin(3, I80286Flags.None, 0xEA, 0x00, 0x03, (byte)M.ConformingCode, 0x00);
        machine.Cpu.StepInstruction();
        machine.Cpu.Registers.CS.Should().Be(M.ConformingCode | 3);
        machine.Cpu.PrivilegeLevel.Should().Be(3);
    }

    /// <summary>
    ///  An inner stack that can't be used is an invalid task, with its selector as the error code, and one without room
    ///  is a stack fault, with zero.
    /// </summary>
    /// <param name="pointer">The task's SP for level 0.</param>
    /// <param name="selector">Its SS for level 0.</param>
    /// <param name="vector">The exception, whose handler is a task.</param>
    /// <param name="error">The error code.</param>
    [TestMethod]
    [DataRow(0x0F00, (int)M.UserData, InvalidTask, 0x20)]
    [DataRow(0x0F00, 0, InvalidTask, 0)]
    [DataRow(0x0F00, 0x1F8, InvalidTask, 0x1F8)]
    [DataRow(0x0006, (int)M.Free, StackFault, 0)]
    public void InnerStackIsChecked(int pointer, int selector, int vector, int error)
    {
        M machine = new();
        const ushort Gate = 0x58;
        machine.SetGate(Gate, M.KernelCode, 0x0300, 0xE4);

        // A stack that expands down has nothing at its limit and below it.
        machine.SetDescriptor(M.Free, 0x6_0000, 0, 0x96);
        machine.Bus.SetWord(M.FirstTaskBase + 2, (ushort)pointer);
        machine.Bus.SetWord(M.FirstTaskBase + 4, (ushort)selector);
        machine.SetInterruptGate(vector, M.SecondTask, 0, 0x85);
        machine.Run(3, 0x9A, 0x00, 0x00, (byte)(Gate | 3), 0x00);
        machine.Cpu.TaskRegister.Selector.Should().Be(M.SecondTask, "the exception has a task of its own");
        machine.Cpu.Registers.IP.Should().Be(M.TaskStart + 1);
        machine.Stack(0).Should().Be((ushort)error);
        machine.Bus.GetWord(M.FirstTaskBase + 14).Should().Be(M.Start);
    }

    /// <summary>
    ///  An interrupt gate clears IF and a trap gate doesn't; both clear TF and NT, and IRET puts them back.
    /// </summary>
    /// <param name="access">The gate's access rights byte.</param>
    /// <param name="level">The program's level.</param>
    [TestMethod]
    [DataRow(0xE6, 0)]
    [DataRow(0xE7, 0)]
    [DataRow(0xE6, 3)]
    [DataRow(0xE7, 3)]
    public void InterruptGatesSaveTheFlags(int access, int level)
    {
        const I80286Flags Flags = I80286Flags.InterruptEnable | I80286Flags.Carry | I80286Flags.NestedTask;
        M machine = new();
        machine.SetInterruptGate(0x20, M.KernelCode, 0x0300, (byte)access);
        machine.Bus.Memory[M.KernelCodeBase + 0x0300] = 0xCF;
        machine.Begin(level, Flags, 0xCD, 0x20, 0x90);
        I80286Processor<I80286TestBus> cpu = machine.Cpu;
        I80286Registers before = cpu.Registers;
        machine.Step();
        cpu.PrivilegeLevel.Should().Be(0);
        cpu.Registers.Flags.Should().Be(access == 0xE6 ? I80286Flags.Carry : Flags & ~I80286Flags.NestedTask);
        machine.Stack(0).Should().Be(M.Start + 2);
        machine.Stack(1).Should().Be(before.CS);
        ((I80286Flags)machine.Stack(2) & Flags).Should().Be(Flags);
        if (level == 3)
        {
            machine.Stack(3).Should().Be(M.StackTop);
            machine.Stack(4).Should().Be(M.UserData);
        }

        cpu.StepInstruction();
        cpu.Registers.Should().Be(before with { IP = M.Start + 2 });
        cpu.PrivilegeLevel.Should().Be(level);
    }

    /// <summary>
    ///  INT needs a gate that allows its level, and an interrupt from outside doesn't. EXT in the error code tells them
    ///  apart.
    /// </summary>
    /// <param name="access">The gate's access rights byte.</param>
    /// <param name="fromOutside">Whether INTR asks for the vector, rather than INT.</param>
    /// <param name="vector">The vector whose handler runs.</param>
    /// <param name="error">The error code, or -1 for none.</param>
    [TestMethod]
    [DataRow(0x86, false, GeneralProtection, 0x102)]
    [DataRow(0x86, true, 0x20, -1)]
    [DataRow(0x66, false, NotPresent, 0x102)]
    [DataRow(0x66, true, NotPresent, 0x103)]
    [DataRow(0xE4, true, GeneralProtection, 0x103)]
    public void InterruptGatesAreChecked(int access, bool fromOutside, int vector, int error)
    {
        M machine = new();
        ushort handler = machine.Bus.GetWord(M.InterruptBase + 0x20 * 8);
        machine.SetInterruptGate(0x20, M.KernelCode, handler, (byte)access);
        machine.Begin(3, I80286Flags.InterruptEnable, fromOutside ? [0x90, 0xEB, 0xFD] : [0xCD, 0x20]);
        machine.Cpu.Signals = fromOutside ? I80286Signals.InterruptRequest : I80286Signals.None;
        while (machine.Cpu.PrivilegeLevel == 3) { machine.Cpu.StepInstruction(); }
        machine.Cpu.Signals = I80286Signals.None;
        machine.RunToHalt();
        machine.Vector.Should().Be(vector);
        if (error >= 0) { machine.Stack(0).Should().Be((ushort)error); }
        machine.Stack(error >= 0 ? 2 : 1).Should().Be(M.UserCode);
    }

    /// <summary>
    ///  A fault on the way into a fault's handler is a double fault, one more shuts the processor down, and NMI starts it
    ///  again.
    /// </summary>
    [TestMethod]
    public void FaultsInFaultsShutTheProcessorDown()
    {
        M machine = new();
        machine.SetInterruptGate(GeneralProtection, M.KernelCode, 0, 0x06);

        // MOV AX,$0100 / MOV DS,AX, a selector beyond the table
        byte[] program = [0xB8, 0x00, 0x01, 0x8E, 0xD8];
        machine.Run(0, program);
        machine.Vector.Should().Be(DoubleFault);
        machine.Stack(0).Should().Be(0);
        machine.Stack(1).Should().Be(M.Start + 3);

        machine = new();
        machine.SetInterruptGate(GeneralProtection, M.KernelCode, 0, 0x06);
        machine.SetInterruptGate(DoubleFault, M.KernelCode, 0, 0x06);
        machine.Begin(0, I80286Flags.None, program);
        I80286Processor<I80286TestBus> cpu = machine.Cpu;
        for (int clock = 0; clock < 500 && cpu.BusCycle != I80286BusCycle.Shutdown; clock++) { cpu.StepCycle(); }
        cpu.BusCycle.Should().Be(I80286BusCycle.Shutdown);
        cpu.IsShutDown.Should().BeTrue();
        cpu.Run(50).Stop.Should().Be(StepStop.Waiting);
        cpu.Signals = I80286Signals.InterruptRequest;
        cpu.Run(50).Stop.Should().Be(StepStop.Waiting);
        cpu.Signals = I80286Signals.NonMaskableInterrupt;
        cpu.StepInstruction();
        cpu.IsShutDown.Should().BeFalse();
        machine.RunToHalt();
        machine.Vector.Should().Be(2);
    }

    /// <summary>
    ///  JMP to a task saves this one's state and loads the other's; CALL also links them, and IRET goes back.
    /// </summary>
    /// <param name="calls">Whether the program uses CALL.</param>
    /// <param name="throughGate">Whether it goes through a task gate.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(false, true)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    public void TasksSwitch(bool calls, bool throughGate)
    {
        M machine = new();
        machine.SetGate(M.Free, M.SecondTask, 0, 0x85);
        machine.Bus.Memory[M.KernelCodeBase + M.TaskStart] = 0xCF;
        machine.Bus.SetWord(M.SecondTaskBase + 18, 0xAAAA);
        machine.Bus.SetWord(M.SecondTaskBase + 30, 0x5151);
        byte selector = (byte)(throughGate ? M.Free : M.SecondTask);

        // MOV CX,$1234 / CALL or JMP selector / HLT
        byte[] program = [0xB9, 0x34, 0x12, calls ? (byte)0x9A : (byte)0xEA, 0x00, 0x00, selector, 0x00, Halt];
        machine.Begin(0, I80286Flags.Carry, program);
        I80286Processor<I80286TestBus> cpu = machine.Cpu;
        cpu.StepInstruction();
        I80286Registers before = cpu.Registers;
        machine.Step();
        cpu.TaskRegister.Should().Be(new I80286SegmentRegister(M.SecondTask, M.SecondTaskBase, 43, 0x83));
        cpu.MachineStatus.Should().Be(I80286MachineStatus.ProtectionEnable | I80286MachineStatus.TaskSwitched);
        cpu.LocalDescriptorTable.Base.Should().Be(M.LocalBase);
        cpu.Registers.Should().Be(new I80286Registers
        {
            AX = 0xAAAA,
            SI = 0x5151,
            SP = 0x0800,
            CS = M.KernelCode,
            SS = M.KernelData,
            DS = M.KernelData,
            IP = M.TaskStart,
            Flags = calls ? I80286Flags.NestedTask : I80286Flags.None
        });

        Word(14).Should().Be(M.Start + 8);
        (Word(16) & 1).Should().Be(1, "the flags are saved");
        Word(20).Should().Be(0x1234);
        Word(26).Should().Be(M.StackTop);
        Enumerable.Range(0, 4).Select(index => Word(34 + 2 * (uint)index)).Should().Equal(
            before.ES,
            before.CS,
            before.SS,
            before.DS);

        Access(M.FirstTask).Should().Be(calls ? (byte)0x83 : (byte)0x81);
        Access(M.SecondTask).Should().Be(0x83);
        machine.Bus.GetWord(M.SecondTaskBase).Should().Be(calls ? M.FirstTask : (ushort)0, "CALL links the tasks");
        if (!calls) { return; }

        machine.Step();
        cpu.TaskRegister.Selector.Should().Be(M.FirstTask);
        cpu.Registers.Should().Be(before with { IP = M.Start + 8 });
        Access(M.FirstTask).Should().Be(0x83);
        Access(M.SecondTask).Should().Be(0x81);
        (machine.Bus.GetWord(M.SecondTaskBase + 16) & (int)I80286Flags.NestedTask).Should().Be(0);
        machine.Bus.GetWord(M.SecondTaskBase + 14).Should().Be(M.TaskStart + 1, "a task goes on where it stopped");

        ushort Word(uint offset) => machine.Bus.GetWord(M.FirstTaskBase + offset);
        byte Access(ushort task) => machine.Bus.Memory[M.GlobalBase + task + 5];
    }

    /// <summary>
    ///  PUSHA writes its words upward, so those below the stack segment's limit are in memory when one past it faults,
    ///  and SP hasn't moved (SPK286's technical reference, section 10, from an Intel N80286-12).
    /// </summary>
    [TestMethod]
    public void PushAllStopsAtTheLimit()
    {
        const uint StackBase = 0x6_0000;
        M machine = new();
        machine.SetDescriptor(M.Free, StackBase, 0xFF, 0x93);

        // The stack is no place for the handler's words, so the handler is a task.
        machine.SetInterruptGate(StackFault, M.SecondTask, 0, 0x85);

        // MOV AX,Free / MOV SS,AX / MOV SP,$0108 / MOV DI,$1111 / MOV SI,$2222 / MOV BP,$3333 /
        // MOV BX,$4444 / PUSHA
        machine.Run(
            0,
            0xB8, (byte)M.Free, 0x00,
            0x8E, 0xD0,
            0xBC, 0x08, 0x01,
            0xBF, 0x11, 0x11,
            0xBE, 0x22, 0x22,
            0xBD, 0x33, 0x33,
            0xBB, 0x44, 0x44,
            0x60);

        machine.Cpu.TaskRegister.Selector.Should().Be(M.SecondTask);
        machine.Stack(0).Should().Be(0);
        machine.Bus.GetWord(M.FirstTaskBase + 26).Should().Be(0x0108);
        Enumerable.Range(0, 5).Select(index => machine.Bus.GetWord(StackBase + 0xF8 + 2 * (uint)index)).Should().Equal(
            0x1111, 0x2222, 0x3333, 0x0108, 0);
    }

    /// <summary>
    ///  A task that is busy or not present faults in the old task, and one whose state is bad in the new one.
    /// </summary>
    /// <param name="offset">
    ///  Where in the second task's state a word is bad, or 0 for its descriptor's access rights byte, or -1 for its limit.
    /// </param>
    /// <param name="value">The value there.</param>
    /// <param name="vector">The exception.</param>
    /// <param name="error">The error code.</param>
    [TestMethod]
    [DataRow(0, 0x83, GeneralProtection, (int)M.SecondTask, DisplayName = "busy")]
    [DataRow(0, 0x01, NotPresent, (int)M.SecondTask, DisplayName = "not present")]
    [DataRow(36, 0x00, InvalidTask, 0, DisplayName = "null CS")]
    [DataRow(36, (int)M.KernelData, InvalidTask, (int)M.KernelData, DisplayName = "CS with data")]
    [DataRow(38, (int)M.UserData, InvalidTask, 0x20, DisplayName = "SS of another level")]
    [DataRow(40, (int)M.FirstTask, InvalidTask, (int)M.FirstTask, DisplayName = "DS with a system segment")]
    [DataRow(42, (int)M.KernelData, InvalidTask, (int)M.KernelData, DisplayName = "LDTR with data")]
    [DataRow(-1, 42, InvalidTask, (int)M.SecondTask, DisplayName = "a state too short")]
    public void TaskSwitchesAreChecked(int offset, int value, int vector, int error)
    {
        M machine = new();
        if (offset == 0)
        {
            machine.SetDescriptor(M.SecondTask, M.SecondTaskBase, 43, (byte)value);
        }
        else if (offset < 0)
        {
            machine.SetDescriptor(M.SecondTask, M.SecondTaskBase, (ushort)value, 0x81);
        }
        else
        {
            machine.Bus.SetWord(M.SecondTaskBase + (uint)offset, (ushort)value);
        }

        // A bad stack is no place for the handler's words, so that task's handler is a task.
        const ushort HandlerTask = 0x58;
        const uint HandlerBase = 0x7000;
        machine.Bus.Memory.AsSpan((int)M.SecondTaskBase, 44).CopyTo(machine.Bus.Memory.AsSpan((int)HandlerBase));
        machine.Bus.SetWord(HandlerBase + 36, M.KernelCode);
        machine.Bus.SetWord(HandlerBase + 38, M.KernelData);
        machine.Bus.SetWord(HandlerBase + 40, M.KernelData);
        machine.Bus.SetWord(HandlerBase + 42, 0);
        machine.SetDescriptor(HandlerTask, HandlerBase, 43, 0x81);
        machine.SetInterruptGate(InvalidTask, HandlerTask, 0, 0x85);

        machine.Run(0, 0xEA, 0x00, 0x00, (byte)M.SecondTask, 0x00);
        machine.Stack(0).Should().Be((ushort)error);
        if (vector == InvalidTask)
        {
            machine.Cpu.TaskRegister.Selector.Should().Be(HandlerTask);
            machine.Bus.GetWord(HandlerBase).Should().Be(M.SecondTask, "the fault is the new task's");
            if (offset > 0) { machine.Bus.GetWord(M.SecondTaskBase + 14).Should().Be(M.TaskStart); }
        }
        else
        {
            machine.Vector.Should().Be(vector);
            machine.Cpu.TaskRegister.Selector.Should().Be(M.FirstTask);
        }
    }

    /// <summary>
    ///  IRET with NT set needs a busy task to go back to.
    /// </summary>
    [TestMethod]
    public void NestedReturnNeedsABusyTask()
    {
        M machine = new();
        machine.Bus.SetWord(M.FirstTaskBase, M.SecondTask);
        machine.SetInterruptGate(InvalidTask, M.KernelCode, 0x0300, 0x86);
        machine.Bus.Memory[M.KernelCodeBase + 0x0300] = Halt;

        // PUSH $4002 / POPF / IRET
        machine.Run(0, 0x68, 0x02, 0x40, 0x9D, 0xCF);
        machine.Cpu.Registers.IP.Should().Be(0x0301);
        machine.Stack(0).Should().Be(M.SecondTask);
    }

    /// <summary>
    ///  RETF and IRET can't go to an inner level, and check the outer one's stack.
    /// </summary>
    /// <param name="level">The program's level.</param>
    /// <param name="code">The code selector on the stack.</param>
    /// <param name="stack">The stack selector on the stack.</param>
    /// <param name="error">The error code.</param>
    [TestMethod]
    [DataRow(3, (int)M.KernelCode, (int)M.UserData, (int)M.KernelCode)]
    [DataRow(0, 0, (int)M.UserData, 0)]
    [DataRow(0, 0x18, (int)M.UserData, 0x18, DisplayName = "RPL 0 for level 3 code")]
    [DataRow(0, (int)M.UserCode, (int)M.KernelData, (int)M.KernelData)]
    [DataRow(0, (int)M.UserCode, 0, 0)]
    public void ReturnsAreChecked(int level, int code, int stack, int error)
    {
        foreach (bool interrupts in (bool[])[false, true])
        {
            M machine = new();
            byte[] flags = interrupts ? [0x68, 0x02, 0x00] : [];
            machine.Run(
                level,
                [0x68, (byte)stack, 0x00, 0x68, 0x00, 0x08, .. flags, 0x68, (byte)code, 0x00, 0x68, 0x00, 0x03,
                    interrupts ? (byte)0xCF : (byte)0xCB]);

            machine.Vector.Should().Be(GeneralProtection);
            machine.Stack(0).Should().Be((ushort)error);
            machine.Stack(1).Should().Be((ushort)(M.Start + 12 + flags.Length));
        }
    }

    /// <summary>
    ///  Level 3 may not run the instructions that control the machine, nor with IOPL 0 those for ports and IF.
    /// </summary>
    /// <param name="program">The instruction.</param>
    /// <param name="needsPortLevel">Whether IOPL 3 allows it.</param>
    [TestMethod]
    [DataRow(new byte[] { 0xF4 }, false, DisplayName = "HLT")]
    [DataRow(new byte[] { 0x0F, 0x06 }, false, DisplayName = "CLTS")]
    [DataRow(new byte[] { 0x0F, 0x01, 0xF0 }, false, DisplayName = "LMSW AX")]
    [DataRow(new byte[] { 0x0F, 0x01, 0x16, 0x00, 0x00 }, false, DisplayName = "LGDT")]
    [DataRow(new byte[] { 0x0F, 0x01, 0x1E, 0x00, 0x00 }, false, DisplayName = "LIDT")]
    [DataRow(new byte[] { 0x0F, 0x00, 0xD0 }, false, DisplayName = "LLDT AX")]
    [DataRow(new byte[] { 0x0F, 0x00, 0xD8 }, false, DisplayName = "LTR AX")]
    [DataRow(new byte[] { 0xFA }, true, DisplayName = "CLI")]
    [DataRow(new byte[] { 0xFB }, true, DisplayName = "STI")]
    [DataRow(new byte[] { 0xE4, 0x60 }, true, DisplayName = "IN")]
    [DataRow(new byte[] { 0xEE }, true, DisplayName = "OUT")]
    [DataRow(new byte[] { 0x6E }, true, DisplayName = "OUTSB")]
    [DataRow(new byte[] { 0xF0, 0x86, 0x07 }, true, DisplayName = "LOCK XCHG")]
    public void PrivilegedInstructionsFault(byte[] program, bool needsPortLevel)
    {
        M machine = new();
        machine.Run(3, program);
        machine.Vector.Should().Be(GeneralProtection);
        machine.Stack(0).Should().Be(0);
        machine.Stack(1).Should().Be(M.Start);

        machine = new();
        machine.Begin(3, I80286Flags.IoPrivilege, program);
        machine.Cpu.StepInstruction();
        if (needsPortLevel)
        {
            machine.Cpu.PrivilegeLevel.Should().Be(3);
            machine.Cpu.Registers.IP.Should().Be((ushort)(M.Start + program.Length));
        }
        else
        {
            machine.RunToHalt();
            machine.Vector.Should().Be(GeneralProtection);
        }
    }

    /// <summary>
    ///  POPF changes IOPL at level 0 only, and IF only as far as IOPL allows, without a fault.
    /// </summary>
    /// <param name="level">The program's level.</param>
    /// <param name="flags">The flags before.</param>
    /// <param name="popped">The word popped.</param>
    /// <param name="expected">The flags after.</param>
    [TestMethod]
    [DataRow(0, 0x0000, 0x7201, 0x7201)]
    [DataRow(3, 0x0000, 0x7201, 0x4001)]
    [DataRow(3, 0x3000, 0x4201, 0x7201)]
    public void PopFlagsRespectsPrivilege(int level, int flags, int popped, int expected)
    {
        M machine = new();
        machine.Begin(level, (I80286Flags)flags, 0x68, (byte)popped, (byte)(popped >> 8), 0x9D);
        machine.Cpu.StepInstruction();
        machine.Cpu.StepInstruction();
        ((int)machine.Cpu.Registers.Flags & 0x7FFF).Should().Be(expected);
    }

    /// <summary>
    ///  LAR, LSL, VERR and VERW say in ZF whether a selector can be used, and never fault for one that can't.
    /// </summary>
    /// <param name="selector">The selector.</param>
    /// <param name="access">The access rights byte of the descriptor at <c>$50</c>.</param>
    /// <param name="expected">ZF after LAR, LSL, VERR and VERW.</param>
    [TestMethod]
    [DataRow(0x53, 0xF2, "1111")]
    [DataRow(0x53, 0xF0, "1110", DisplayName = "read-only data")]
    [DataRow(0x53, 0xFA, "1110", DisplayName = "readable code")]
    [DataRow(0x53, 0xF8, "1100", DisplayName = "code that can't be read")]
    [DataRow(0x53, 0x92, "0000", DisplayName = "level 0 data")]
    [DataRow(0x50, 0x9E, "1110", DisplayName = "conforming code")]
    [DataRow(0x53, 0xE1, "1100", DisplayName = "a task")]
    [DataRow(0x53, 0xE4, "1000", DisplayName = "a call gate")]
    [DataRow(0x00, 0xF2, "0000", DisplayName = "null")]
    [DataRow(0x100, 0xF2, "0000", DisplayName = "beyond the table")]
    public void SelectorsCanBeTested(int selector, int access, string expected)
    {
        M machine = new();
        machine.SetDescriptor(M.Free, 0x6_0000, 0x1234, (byte)access);

        // LAR BX,AX / LSL CX,AX / VERR AX / VERW AX
        machine.Begin(3, I80286Flags.None, 0x0F, 0x02, 0xD8, 0x0F, 0x03, 0xC8, 0x0F, 0x00, 0xE0, 0x0F, 0x00, 0xE8);
        I80286Processor<I80286TestBus> cpu = machine.Cpu;
        cpu.Registers = cpu.Registers with { AX = (ushort)selector, BX = 0x5555, CX = 0x5555 };
        string zeros = "";
        for (int count = 0; count < 4; count++)
        {
            cpu.StepInstruction();
            zeros += (cpu.Registers.Flags & I80286Flags.Zero) != 0 ? "1" : "0";
        }

        zeros.Should().Be(expected);
        cpu.Registers.BX.Should().Be(expected[0] == '1' ? (ushort)(access << 8) : (ushort)0x5555);
        cpu.Registers.CX.Should().Be(expected[1] == '1' ? (ushort)0x1234 : (ushort)0x5555);
        cpu.PrivilegeLevel.Should().Be(3);
    }

    /// <summary>
    ///  ARPL raises a selector's RPL to that of another, and says in ZF whether it did.
    /// </summary>
    /// <param name="selector">The selector to adjust.</param>
    /// <param name="other">The other.</param>
    /// <param name="expected">The selector after.</param>
    [TestMethod]
    [DataRow(0x10, 0x1B, 0x13)]
    [DataRow(0x13, 0x08, 0x13)]
    [DataRow(0x12, 0x0A, 0x12)]
    public void RequestedLevelIsAdjusted(int selector, int other, int expected)
    {
        // ARPL AX,CX
        M machine = new();
        machine.Begin(3, I80286Flags.None, 0x63, 0xC8);
        I80286Processor<I80286TestBus> cpu = machine.Cpu;
        cpu.Registers = cpu.Registers with { AX = (ushort)selector, CX = (ushort)other };
        cpu.StepInstruction();
        cpu.Registers.AX.Should().Be((ushort)expected);
        ((cpu.Registers.Flags & I80286Flags.Zero) != 0).Should().Be(selector != expected);
    }

    /// <summary>
    ///  ARPL writes only a selector it changes, so one in a read-only segment faults only then.
    /// </summary>
    /// <param name="selector">The selector to adjust.</param>
    /// <param name="faults">Whether that needs a write.</param>
    [TestMethod]
    [DataRow(0x13, false)]
    [DataRow(0x10, true)]
    public void AdjustingLeavesReadOnlySelectorsAlone(int selector, bool faults)
    {
        const uint DataBase = 0x6_0000;
        M machine = new();
        machine.SetDescriptor(M.Free, DataBase, 0xFF, 0x91);
        machine.Bus.SetWord(DataBase, (ushort)selector);

        // MOV AX,Free / MOV DS,AX / MOV CX,3 / ARPL [0],CX / HLT
        machine.Run(0, 0xB8, (byte)M.Free, 0x00, 0x8E, 0xD8, 0xB9, 0x03, 0x00, 0x63, 0x0E, 0x00, 0x00, Halt);
        machine.Vector.Should().Be(faults ? GeneralProtection : -1);
        machine.Bus.GetWord(DataBase).Should().Be((ushort)selector);
        if (faults) { machine.Stack(0).Should().Be(0); }
    }

    /// <summary>
    ///  SGDT, SIDT, SLDT, STR and SMSW give what the loads set, and LMSW can't leave protected mode.
    /// </summary>
    [TestMethod]
    public void SystemRegistersAreStored()
    {
        M machine = new();

        // SGDT [0] / SIDT [6] / SLDT [12] / STR [14] / SMSW [16] / MOV AX,$000A / LMSW AX / SMSW [18] / CLTS /
        // SMSW [20] / HLT
        machine.Run(
            0,
            0x0F, 0x01, 0x06, 0, 0,
            0x0F, 0x01, 0x0E, 6, 0,
            0x0F, 0x00, 0x06, 12, 0,
            0x0F, 0x00, 0x0E, 14, 0,
            0x0F, 0x01, 0x26, 16, 0,
            0xB8, 0x0A, 0x00,
            0x0F, 0x01, 0xF0,
            0x0F, 0x01, 0x26, 18, 0,
            0x0F, 0x06,
            0x0F, 0x01, 0x26, 20, 0,
            Halt);

        Enumerable.Range(0, 11).Select(index => machine.Bus.GetWord(M.KernelDataBase + 2 * (uint)index)).Should().Equal(
            0x00FF, 0x1000, 0xFF00,
            0x01FF, 0x2000, 0xFF00,
            M.LocalTable, M.FirstTask,
            0xFFF1, 0xFFFB, 0xFFF3);
    }

    /// <summary>
    ///  The single step comes after each instruction, into a handler that runs without it.
    /// </summary>
    [TestMethod]
    public void TrapFlagWorksAcrossLevels()
    {
        M machine = new();
        machine.Begin(3, I80286Flags.Trap, 0x40, 0x40);
        machine.RunToHalt();
        machine.Vector.Should().Be(1);
        (machine.Cpu.Registers.Flags & I80286Flags.Trap).Should().Be(I80286Flags.None);
        machine.Stack(0).Should().Be(M.Start + 1);
        (machine.Stack(2) & (int)I80286Flags.Trap).Should().NotBe(0);
    }

    /// <summary>
    ///  A fault while a read is still on its way leaves the handler's gate alone: here the outer SS is past the stack's
    ///  limit, and the outer SP isn't.
    /// </summary>
    /// <param name="interrupts">Whether the instruction is IRET rather than RETF.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void FaultsLeaveReadsBehind(bool interrupts)
    {
        // MOV AX,$50 / MOV SS,AX / MOV SP,below the limit / RETF or IRET
        ushort pointer = (ushort)(0x1000 - (interrupts ? 8 : 6));
        M machine = new();
        machine.SetDescriptor(M.Free, 0x6_0000, 0x0FFF, 0x92);
        ushort[] frame = interrupts
            ? [0x0300, M.UserCode, 0x0002, 0x0800, M.UserData]
            : [0x0300, M.UserCode, 0x0800, M.UserData];

        for (int index = 0; index < frame.Length; index++)
        {
            machine.Bus.SetWord(0x6_0000u + pointer + 2 * (uint)index, frame[index]);
        }

        machine.Run(
            0,
            0xB8, (byte)M.Free, 0x00, 0x8E, 0xD0, 0xBC, (byte)pointer, (byte)(pointer >> 8), interrupts ? (byte)0xCF : (byte)0xCB);

        machine.Vector.Should().Be(StackFault);
        machine.Stack(0).Should().Be(0);
        machine.Stack(1).Should().Be(M.Start + 8);
    }

    /// <summary>
    ///  A return to an outer level checks that level's stack pointer before the code segment, and a fault puts SP back.
    /// </summary>
    [TestMethod]
    public void OuterStackIsCheckedFirst()
    {
        // MOV AX,$50 / MOV SS,AX / MOV SP,$0FFC / RETF to code that isn't present, and a task for #SS.
        M machine = new();
        machine.SetDescriptor(M.Free, 0x6_0000, 0x0FFF, 0x92);
        machine.SetDescriptor(M.UserCode, M.UserCodeBase, 0xFFFF, 0x7B);
        machine.Bus.SetWord(0x6_0FFC, 0x0300);
        machine.Bus.SetWord(0x6_0FFE, M.UserCode);
        machine.SetInterruptGate(StackFault, M.SecondTask, 0, 0x85);
        machine.Run(0, 0xB8, (byte)M.Free, 0x00, 0x8E, 0xD0, 0xBC, 0xFC, 0x0F, 0xCB);
        machine.Cpu.TaskRegister.Selector.Should().Be(M.SecondTask);
        machine.Bus.GetWord(M.FirstTaskBase + 14).Should().Be(M.Start + 8);
        machine.Bus.GetWord(M.FirstTaskBase + 26).Should().Be(0x0FFC);
    }

    /// <summary>
    ///  A return to an outer level whose segments aren't present, or whose stack isn't, faults with their selectors.
    /// </summary>
    /// <param name="selector">The segment that isn't present.</param>
    /// <param name="access">Its access rights byte.</param>
    /// <param name="vector">The exception.</param>
    [TestMethod]
    [DataRow((int)M.UserCode, 0x7B, NotPresent)]
    [DataRow((int)M.UserData, 0x73, StackFault)]
    public void OuterSegmentsMustBePresent(int selector, int access, int vector)
    {
        // PUSH $23 / PUSH $0800 / PUSH $1B / PUSH $0300 / RETF
        M machine = new();
        machine.SetDescriptor((ushort)selector, M.UserCodeBase, 0xFFFF, (byte)access);
        machine.Run(
            0,
            0x68, (byte)M.UserData, 0x00, 0x68, 0x00, 0x08, 0x68, (byte)M.UserCode, 0x00, 0x68, 0x00, 0x03, 0xCB);

        machine.Vector.Should().Be(vector);
        machine.Stack(0).Should().Be((ushort)(selector & 0xFFFC));
        machine.Stack(4).Should().Be(0x0300, "the frame is still there");
    }

    /// <summary>
    ///  An offset past the code segment's limit is a general protection fault with error code 0, before anything is
    ///  pushed.
    /// </summary>
    /// <param name="program">The transfer to $2000.</param>
    [TestMethod]
    [DataRow(new byte[] { 0xEA, 0x00, 0x20, 0x50, 0x00 }, DisplayName = "JMP far")]
    [DataRow(new byte[] { 0x9A, 0x00, 0x20, 0x50, 0x00 }, DisplayName = "CALL far")]
    [DataRow(new byte[] { 0x9A, 0x00, 0x00, 0x58, 0x00 }, DisplayName = "CALL gate")]
    [DataRow(new byte[] { 0xCD, 0x20 }, DisplayName = "INT")]
    public void TargetsMustBeInTheirSegment(byte[] program)
    {
        M machine = new();
        machine.SetDescriptor(M.Free, M.KernelCodeBase, 0x1FFF, 0x9B);
        machine.SetGate(0x58, M.Free, 0x2000, 0x84);
        machine.SetInterruptGate(0x20, M.Free, 0x2000, 0x86);
        machine.Run(0, program);
        machine.Vector.Should().Be(GeneralProtection);
        machine.Stack(0).Should().Be(0);
        machine.Stack(1).Should().Be(M.Start);
        machine.Cpu.Registers.SP.Should().Be(M.StackTop - 8);
    }

    /// <summary>
    ///  An interrupt's vector must be in the table and its gate lead to code, or the error code names what is wrong, with
    ///  EXT for an interrupt from outside.
    /// </summary>
    /// <param name="vector">The vector.</param>
    /// <param name="target">The selector in its gate.</param>
    /// <param name="exception">The exception.</param>
    /// <param name="error">The error code for INT.</param>
    [TestMethod]
    [DataRow(0x40, 0, GeneralProtection, 0x202, DisplayName = "past the table")]
    [DataRow(0x20, 0, GeneralProtection, 0, DisplayName = "null")]
    [DataRow(0x20, (int)M.KernelData, GeneralProtection, (int)M.KernelData, DisplayName = "data")]
    [DataRow(0x20, 0x18, GeneralProtection, 0x18, DisplayName = "an outer level's code")]
    [DataRow(0x20, (int)M.Free, NotPresent, (int)M.Free, DisplayName = "code not present")]
    public void InterruptTargetsAreChecked(int vector, int target, int exception, int error)
    {
        foreach (bool fromOutside in (bool[])[false, true])
        {
            M machine = new();
            machine.SetDescriptor(M.Free, M.KernelCodeBase, 0xFFFF, 0x1B);
            if (vector == 0x20) { machine.SetInterruptGate(vector, (ushort)target, 0x0300, 0x86); }
            machine.Bus.InterruptVector = (byte)vector;
            machine.Begin(0, I80286Flags.InterruptEnable, fromOutside ? [0x90, 0xEB, 0xFD] : [0xCD, (byte)vector]);
            machine.Cpu.Signals = fromOutside ? I80286Signals.InterruptRequest : I80286Signals.None;
            machine.RunToHalt();
            machine.Vector.Should().Be(exception);
            machine.Stack(0).Should().Be((ushort)(error | (fromOutside ? 1 : 0)));
        }
    }

    /// <summary>
    ///  LLDT takes a local table's selector from the global table, or null, and LTR an available task's.
    /// </summary>
    /// <param name="operation">LLDT's or LTR's ModR/M byte, on AX.</param>
    /// <param name="selector">The selector.</param>
    /// <param name="access">The access rights byte of the descriptor at <c>$50</c>.</param>
    /// <param name="vector">The exception, or -1.</param>
    [TestMethod]
    [DataRow(0xD0, 0x50, 0x82, -1)]
    [DataRow(0xD0, 0x00, 0x82, -1, DisplayName = "LLDT null")]
    [DataRow(0xD0, 0x50, 0x81, GeneralProtection, DisplayName = "LLDT of a task")]
    [DataRow(0xD0, 0x50, 0x02, NotPresent, DisplayName = "LLDT not present")]
    [DataRow(0xD0, 0x0C, 0x82, GeneralProtection, DisplayName = "LLDT from the local table")]
    [DataRow(0xD8, 0x50, 0x81, -1)]
    [DataRow(0xD8, 0x00, 0x81, GeneralProtection, DisplayName = "LTR null")]
    [DataRow(0xD8, 0x50, 0x83, GeneralProtection, DisplayName = "LTR busy")]
    [DataRow(0xD8, 0x50, 0x01, NotPresent, DisplayName = "LTR not present")]
    [DataRow(0xD8, 0x0C, 0x81, GeneralProtection, DisplayName = "LTR from the local table")]
    public void SystemSegmentLoadsAreChecked(int operation, int selector, int access, int vector)
    {
        M machine = new();
        machine.SetDescriptor(M.Free, 0x6_0000, 0x0040, (byte)access);
        machine.WriteDescriptor(M.LocalBase + 8, 0x6_0000, 0x0040, (byte)access);
        machine.Run(0, 0xB8, (byte)selector, 0x00, 0x0F, 0x00, (byte)operation, Halt);
        machine.Vector.Should().Be(vector);
        if (vector >= 0)
        {
            machine.Stack(0).Should().Be((ushort)selector);
            return;
        }

        I80286Processor<I80286TestBus> cpu = machine.Cpu;
        (operation == 0xD0 ? cpu.LocalDescriptorTable : cpu.TaskRegister).Selector.Should().Be((ushort)selector);
    }

    /// <summary>
    ///  A new task's segments that aren't present fault in the new task: #SS for its stack, #TS for its local table and
    ///  #NP for the others.
    /// </summary>
    /// <param name="offset">Where in the task's state the selector is.</param>
    /// <param name="access">The access rights byte of the segment it gives.</param>
    /// <param name="vector">The exception.</param>
    [TestMethod]
    [DataRow(34, 0x12, NotPresent, DisplayName = "ES")]
    [DataRow(36, 0x1A, NotPresent, DisplayName = "CS")]
    [DataRow(38, 0x12, StackFault, DisplayName = "SS")]
    [DataRow(40, 0x12, NotPresent, DisplayName = "DS")]
    [DataRow(42, 0x02, InvalidTask, DisplayName = "LDTR")]
    public void NewTasksSegmentsMustBePresent(int offset, int access, int vector)
    {
        // The handlers go back to the first task, whose stack is good.
        M machine = new();
        machine.SetDescriptor(M.Free, 0x6_0000, 0xFFFF, (byte)access);
        machine.Bus.SetWord(M.SecondTaskBase + (uint)offset, M.Free);
        machine.SetInterruptGate(vector, M.FirstTask, 0, 0x85);
        machine.Begin(0, I80286Flags.None, 0xEA, 0x00, 0x00, (byte)M.SecondTask, 0x00, Halt);
        machine.RunToHalt();
        machine.Cpu.TaskRegister.Selector.Should().Be(M.FirstTask);
        machine.Bus.GetWord(M.FirstTaskBase).Should().Be(M.SecondTask);
        machine.Stack(0).Should().Be(M.Free);
        machine.Cpu.Registers.IP.Should().Be(M.Start + 6);
    }

    /// <summary>
    ///  A task begins at the level its CS asks for and traps after an instruction when its state has TF. After JMP it has
    ///  its state's NT, though the manual's table 8-2 has it cleared (SPK286's technical reference, section 10, from an
    ///  Intel N80286-12).
    /// </summary>
    [TestMethod]
    public void TasksBeginAsTheirStateSays()
    {
        M machine = new();
        machine.Bus.SetWord(M.SecondTaskBase + 2, 0x0E00);
        machine.Bus.SetWord(M.SecondTaskBase + 4, M.KernelData);
        machine.Bus.SetWord(M.SecondTaskBase + 16, (ushort)(I80286Flags.NestedTask | I80286Flags.Trap));
        machine.Bus.SetWord(M.SecondTaskBase + 36, M.UserCode);
        machine.Bus.SetWord(M.SecondTaskBase + 38, M.UserData);
        machine.Bus.SetWord(M.SecondTaskBase + 40, M.UserData);
        machine.Bus.Memory[M.UserCodeBase + M.TaskStart] = 0x40;
        machine.Bus.Memory[M.UserCodeBase + M.TaskStart + 1] = 0x40;
        machine.Begin(0, I80286Flags.None, 0xEA, 0x00, 0x00, (byte)M.SecondTask, 0x00);
        machine.Cpu.StepInstruction();
        machine.Cpu.PrivilegeLevel.Should().Be(3);
        machine.Cpu.Registers.Flags.Should().Be(I80286Flags.NestedTask | I80286Flags.Trap);
        machine.RunToHalt();
        machine.Vector.Should().Be(1);
        machine.Stack(0).Should().Be(M.TaskStart + 1);
        machine.Stack(1).Should().Be(M.UserCode);
    }

    /// <summary>
    ///  A switch marks the new task busy before it finds that there is no task to leave.
    /// </summary>
    [TestMethod]
    public void SwitchNeedsACurrentTask()
    {
        // JMP to the second task from one whose state is too short to save.
        M machine = new();
        machine.SetDescriptor(M.FirstTask, M.FirstTaskBase, 40, 0x81);
        machine.Run(0, 0xEA, 0x00, 0x00, (byte)M.SecondTask, 0x00);
        machine.Vector.Should().Be(InvalidTask);
        machine.Stack(0).Should().Be(M.SecondTask);
        machine.Bus.Memory[M.GlobalBase + M.SecondTask + 5].Should().Be(0x83);
    }

    /// <summary>
    ///  NMI ends a shutdown only when its handler can be entered; otherwise only RESET does.
    /// </summary>
    [TestMethod]
    public void FailedNmiStaysShutDown()
    {
        M machine = new();
        machine.SetInterruptGate(GeneralProtection, M.KernelCode, 0, 0x06);
        machine.SetInterruptGate(DoubleFault, M.KernelCode, 0, 0x06);
        machine.SetInterruptGate(2, M.KernelCode, 0, 0x06);
        machine.Run(0, 0xB8, 0x00, 0x01, 0x8E, 0xD8);
        I80286Processor<I80286TestBus> cpu = machine.Cpu;
        cpu.IsShutDown.Should().BeTrue();
        cpu.Signals = I80286Signals.NonMaskableInterrupt;
        cpu.Run(200);
        cpu.IsShutDown.Should().BeTrue();
        cpu.Signals = I80286Signals.None;
        cpu.StepCycle();
        cpu.Signals = I80286Signals.NonMaskableInterrupt;
        cpu.Run(200);
        cpu.IsShutDown.Should().BeTrue();
        cpu.Signals = I80286Signals.Reset;
        cpu.StepCycle();
        cpu.IsShutDown.Should().BeFalse();
    }

    /// <summary>
    ///  A snapshot taken in any clock of a task switch carries on from there in another processor.
    /// </summary>
    [TestMethod]
    public void SnapshotResumesInATaskSwitch()
    {
        M machine = new();
        machine.Begin(0, I80286Flags.None, 0x9A, 0x00, 0x00, (byte)M.SecondTask, 0x00);
        while (!machine.Cpu.IsHalted)
        {
            I80286TestBus bus = new();
            machine.Bus.Memory.CopyTo(bus.Memory, 0);
            I80286Processor<I80286TestBus> other = new(bus);
            other.RestoreState(machine.Cpu.CaptureState());
            while (!other.IsHalted) { other.StepCycle(); }
            other.ClockCount.Should().BeInRange(machine.Cpu.ClockCount + 1, machine.Cpu.ClockCount + 200);
            other.Registers.IP.Should().Be(M.TaskStart + 1);
            other.Registers.Flags.Should().Be(I80286Flags.NestedTask);
            other.LocalDescriptorTable.Base.Should().Be(M.LocalBase);
            bus.GetWord(M.SecondTaskBase).Should().Be(M.FirstTask);
            bus.GetWord(M.FirstTaskBase + 14).Should().Be(M.Start + 5);
            machine.Cpu.StepCycle();
        }
    }

    /// <summary>
    ///  A Task State Segment has its descriptor in the global table only.
    /// </summary>
    [TestMethod]
    public void LocalTasksFault()
    {
        // JMP $000C:0
        M machine = new();
        machine.WriteDescriptor(M.LocalBase + 8, M.SecondTaskBase, 43, 0x81);
        machine.Run(0, 0xEA, 0x00, 0x00, 0x0C, 0x00);
        machine.Vector.Should().Be(GeneralProtection);
        machine.Stack(0).Should().Be(0x000C);
        machine.Cpu.TaskRegister.Selector.Should().Be(M.FirstTask);
    }

    /// <summary>
    ///  EXT is set when the gate for a missing 80287's exception is bad too.
    /// </summary>
    [TestMethod]
    public void MissingCoprocessorIsExternal()
    {
        // MOV AX,5 / LMSW AX / FNOP
        M machine = new();
        machine.SetInterruptGate(7, M.KernelCode, 0, 0x06);
        machine.Run(0, 0xB8, 0x05, 0x00, 0x0F, 0x01, 0xF0, 0xD9, 0xD0);
        machine.Vector.Should().Be(NotPresent);
        machine.Stack(0).Should().Be(7 * 8 + 3);
    }

    /// <summary>
    ///  The clocks add up to those of the manual's appendix B, where a transfer takes one more for each byte of the
    ///  instruction it goes to: one, since that is a NOP.
    /// </summary>
    /// <param name="name">The case.</param>
    /// <param name="clocks">The manual's clocks.</param>
    /// <param name="level">The program's level.</param>
    /// <param name="before">How many instructions prepare for the one measured.</param>
    /// <param name="program">The program.</param>
    [TestMethod]
    [DynamicData(nameof(ClockCases))]
    public void ClocksAreTheManuals(string name, int clocks, int level, int before, byte[] program)
    {
        M machine = new();
        machine.Bus.Memory.AsSpan((int)M.KernelCodeBase + 0x0200, 0x0E00).Fill(0x90);
        machine.Bus.Memory.AsSpan((int)M.UserCodeBase + 0x0300, 16).Fill(0x90);

        // Gates with no, one and two parameters, one to a task, and far pointers to them all at $0400.
        machine.SetGate(0x50, M.KernelCode, 0x0300, 0xE4);
        machine.SetGate(0x58, M.KernelCode, 0x0300, 0xE4, words: 1);
        machine.SetGate(0x60, M.KernelCode, 0x0300, 0xE4, words: 2);
        machine.SetGate(0x68, M.SecondTask, 0, 0xE5);
        foreach (uint data in (uint[])[M.KernelDataBase, M.UserDataBase])
        {
            for (uint selector = 0; selector <= 0x68; selector += 8)
            {
                machine.Bus.SetWord(data + 0x0400 + selector, 0x0300);
                machine.Bus.SetWord(data + 0x0402 + selector, (ushort)selector);
            }
        }

        machine.SetInterruptGate(0x20, M.KernelCode, 0x0900, 0xE6);
        machine.SetInterruptGate(0x21, M.SecondTask, 0, 0xE5);
        if (name == "IRET to a task") { machine.Bus.Memory[M.KernelCodeBase + M.TaskStart] = 0xCF; }

        // NOPs let the queue fill first and measure the end.
        machine.Begin(level, I80286Flags.None, [0x90, 0x90, 0x90, 0x90, 0x90, 0x90, .. program, 0x90, 0x90, 0x90, 0x90]);
        for (int count = 0; count < 6 + before; count++) { machine.Cpu.StepInstruction(); }
        const int NoOperationClocks = 3;
        bool transfers = program[^1] is 0xCB or 0xCC or 0xCE or 0xCF || program[^2] == 0xCD || program[0] is 0x9A or 0xEA or 0xFF;
        ulong measured = machine.Cpu.StepInstruction().Cycles + machine.Cpu.StepInstruction().Cycles;
        measured.Should().Be((ulong)(clocks + (transfers ? 1 : 0) + NoOperationClocks));
    }

    private static IEnumerable<object[]> ClockCases()
    {
        yield return Case("MOV ES,AX", 17, 0x8E, 0xC0);
        yield return Case("MOV ES,[m]", 19, 0x8E, 0x06, 0x12, 0x04);
        yield return After("POP ES", 20, 0, 1, 0x50, 0x07);
        yield return Case("LES AX,[m]", 21, 0xC4, 0x06, 0x10, 0x04);
        yield return Case("JMP far", 23, 0xEA, 0x00, 0x03, 0x08, 0x00);
        yield return Case("JMP far [m]", 26, 0xFF, 0x2E, 0x08, 0x04);
        yield return Case("JMP gate", 38, 0xEA, 0x00, 0x00, 0x50, 0x00);
        yield return Case("JMP gate [m]", 41, 0xFF, 0x2E, 0x50, 0x04);
        yield return Case("JMP task", 175, 0xEA, 0x00, 0x00, 0x38, 0x00);
        yield return Case("JMP task [m]", 178, 0xFF, 0x2E, 0x38, 0x04);
        yield return Case("JMP task gate", 180, 0xEA, 0x00, 0x00, 0x68, 0x00);
        yield return Case("JMP task gate [m]", 183, 0xFF, 0x2E, 0x68, 0x04);
        yield return Case("CALL far", 26, 0x9A, 0x00, 0x03, 0x08, 0x00);
        yield return Case("CALL far [m]", 29, 0xFF, 0x1E, 0x08, 0x04);
        yield return Case("CALL gate", 41, 0x9A, 0x00, 0x00, 0x50, 0x00);
        yield return Case("CALL gate [m]", 44, 0xFF, 0x1E, 0x50, 0x04);
        yield return After("CALL inner gate", 82, 3, 0, 0x9A, 0x00, 0x00, 0x50, 0x00);
        yield return After("CALL inner gate [m]", 83, 3, 0, 0xFF, 0x1E, 0x50, 0x04);
        yield return After("CALL inner gate, 1 parameter", 90, 3, 0, 0x9A, 0x00, 0x00, 0x58, 0x00);
        yield return After("CALL inner gate [m], 1 parameter", 94, 3, 0, 0xFF, 0x1E, 0x58, 0x04);
        yield return After("CALL inner gate, 2 parameters", 94, 3, 0, 0x9A, 0x00, 0x00, 0x60, 0x00);
        yield return After("CALL inner gate [m], 2 parameters", 98, 3, 0, 0xFF, 0x1E, 0x60, 0x04);
        yield return Case("CALL task", 177, 0x9A, 0x00, 0x00, 0x38, 0x00);
        yield return Case("CALL task [m]", 180, 0xFF, 0x1E, 0x38, 0x04);
        yield return Case("CALL task gate", 182, 0x9A, 0x00, 0x00, 0x68, 0x00);
        yield return Case("CALL task gate [m]", 185, 0xFF, 0x1E, 0x68, 0x04);
        yield return Case("INT", 40, 0xCD, 0x20);
        yield return Case("INT3", 40, 0xCC);
        yield return After("INTO", 41, 0, 2, 0x68, 0x02, 0x08, 0x9D, 0xCE);
        yield return After("INT inner", 78, 3, 0, 0xCD, 0x20);
        yield return Case("INT task", 167, 0xCD, 0x21);
        yield return After("RETF", 25, 0, 2, 0x68, 0x08, 0x00, 0x68, 0x00, 0x03, 0xCB);
        yield return After("RETF outer", 55, 0, 4, 0x68, 0x23, 0x00, 0x68, 0x00, 0x08, 0x68, 0x1B, 0x00, 0x68, 0x00, 0x03, 0xCB);
        yield return After("IRET", 31, 0, 3, 0x68, 0x02, 0x00, 0x68, 0x08, 0x00, 0x68, 0x00, 0x03, 0xCF);
        yield return After("IRET outer", 55, 0, 5, 0x68, 0x23, 0x00, 0x68, 0x00, 0x08, 0x68, 0x02, 0x00, 0x68, 0x1B, 0x00, 0x68, 0x00, 0x03, 0xCF);
        yield return After("IRET to a task", 169, 0, 1, 0x9A, 0x00, 0x00, 0x38, 0x00);
        yield return After("LAR", 14, 0, 1, 0xB8, 0x10, 0x00, 0x0F, 0x02, 0xC8);
        yield return Case("LSL [m]", 16, 0x0F, 0x03, 0x0E, 0x12, 0x04);
        yield return After("VERR", 14, 0, 1, 0xB8, 0x10, 0x00, 0x0F, 0x00, 0xE0);
        yield return Case("VERW [m]", 16, 0x0F, 0x00, 0x2E, 0x12, 0x04);
        yield return After("LLDT", 17, 0, 1, 0xB8, 0x30, 0x00, 0x0F, 0x00, 0xD0);
        yield return Case("LLDT [m]", 19, 0x0F, 0x00, 0x16, 0x32, 0x04);
        yield return After("LTR", 17, 0, 1, 0xB8, 0x38, 0x00, 0x0F, 0x00, 0xD8);
        yield return Case("LTR [m]", 19, 0x0F, 0x00, 0x1E, 0x3A, 0x04);
        yield return Case("SLDT", 2, 0x0F, 0x00, 0xC0);
        yield return Case("STR [m]", 3, 0x0F, 0x00, 0x0E, 0x00, 0x05);
        yield return Case("ARPL", 10, 0x63, 0xC8);
        yield return Case("ARPL [m]", 11, 0x63, 0x0E, 0x00, 0x05);
        yield return Case("SGDT", 11, 0x0F, 0x01, 0x06, 0x00, 0x05);
        yield return Case("SIDT", 12, 0x0F, 0x01, 0x0E, 0x00, 0x05);
        yield return Case("LGDT", 11, 0x0F, 0x01, 0x16, 0x00, 0x05);
        yield return Case("LIDT", 12, 0x0F, 0x01, 0x1E, 0x00, 0x05);
        yield return Case("SMSW", 2, 0x0F, 0x01, 0xE0);
        yield return Case("SMSW [m]", 3, 0x0F, 0x01, 0x26, 0x00, 0x05);
        yield return Case("LMSW", 3, 0x0F, 0x01, 0xF0);
        yield return Case("LMSW [m]", 6, 0x0F, 0x01, 0x36, 0x00, 0x05);
        yield return Case("CLTS", 2, 0x0F, 0x06);

        static object[] Case(string name, int clocks, params byte[] program) => After(name, clocks, 0, 0, program);

        static object[] After(string name, int clocks, int level, int before, params byte[] program) =>
            [name, clocks, level, before, program];
    }
}
