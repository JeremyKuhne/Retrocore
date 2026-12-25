// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;
using M = Retrocore.Tests.I80286ProtectedMachine;

namespace Retrocore.Tests;

/// <summary>
///  The 80286's protected mode does what Intel's 80286 Programmer's Reference Manual (210498-005) says: descriptors and
///  their checks, gates, privilege levels, tasks, exceptions and the instructions that serve them.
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
}
