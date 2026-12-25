// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

namespace Retrocore.Cpu.I80286;

/// <summary>
///  A descriptor as the processor reads it from its table: a segment, a control segment, or a gate, whose words mean
///  something else (80286 Programmer's Reference Manual, figures 7-9, 7-10 and 9-4).
/// </summary>
/// <param name="Selector">The selector it was found with.</param>
/// <param name="Address">Its physical address.</param>
/// <param name="Base">The segment's physical address.</param>
/// <param name="Limit">The segment's limit.</param>
/// <param name="Access">The access rights byte.</param>
internal readonly record struct I80286Descriptor(ushort Selector, uint Address, uint Base, ushort Limit, byte Access)
{
    /// <summary>
    ///  The type of a Task State Segment that can be switched to.
    /// </summary>
    public const int AvailableTask = 1;

    /// <summary>
    ///  The type of a Local Descriptor Table.
    /// </summary>
    public const int LocalTable = 2;

    /// <summary>
    ///  The type of the Task State Segment of a task that is running, or that waits for one it called.
    /// </summary>
    public const int BusyTask = 3;

    /// <summary>
    ///  The type of a call gate.
    /// </summary>
    public const int CallGate = 4;

    /// <summary>
    ///  The type of a task gate.
    /// </summary>
    public const int TaskGate = 5;

    /// <summary>
    ///  The type of an interrupt gate, which clears IF.
    /// </summary>
    public const int InterruptGate = 6;

    /// <summary>
    ///  The type of a trap gate, which leaves IF alone.
    /// </summary>
    public const int TrapGate = 7;

    /// <summary>
    ///  Gets the type, which is above <see cref="TrapGate"/> for a code or data segment.
    /// </summary>
    public int Type => Access & 0x1F;

    /// <summary>
    ///  Gets DPL, the descriptor's privilege level.
    /// </summary>
    public int Level => Access >> 5 & 3;

    /// <summary>
    ///  Gets the privilege level the selector asks for.
    /// </summary>
    public int RequestedLevel => Selector & 3;

    /// <summary>
    ///  Gets whether what it describes is in memory.
    /// </summary>
    public bool IsPresent => (Access & 0x80) != 0;

    /// <summary>
    ///  Gets whether it is a code or data segment.
    /// </summary>
    public bool IsSegment => (Access & 0x10) != 0;

    /// <summary>
    ///  Gets whether it is a code segment.
    /// </summary>
    public bool IsCode => (Access & 0x18) == 0x18;

    /// <summary>
    ///  Gets whether it is a code segment that runs at its caller's level.
    /// </summary>
    public bool IsConforming => (Access & 0x1C) == 0x1C;

    /// <summary>
    ///  Gets whether it is a segment a program can read.
    /// </summary>
    public bool IsReadable => (Access & 0x18) == 0x10 || (Access & 0x1A) == 0x1A;

    /// <summary>
    ///  Gets whether it is a data segment a program can write.
    /// </summary>
    public bool IsWritable => (Access & 0x1A) == 0x12;

    /// <summary>
    ///  Gets the offset a gate leads to.
    /// </summary>
    public ushort GateOffset => Limit;

    /// <summary>
    ///  Gets the selector a gate leads to.
    /// </summary>
    public ushort GateSelector => (ushort)Base;

    /// <summary>
    ///  Gets the words a call gate copies from stack to stack.
    /// </summary>
    public int WordCount => (int)(Base >> 16) & 0x1F;

    /// <summary>
    ///  Gets whether a program at a level may use it with its selector.
    /// </summary>
    /// <param name="level">The program's level.</param>
    /// <returns><see langword="true"/> if it may.</returns>
    public bool Allows(int level) => Level >= level && Level >= RequestedLevel;

    /// <summary>
    ///  Gets the segment register that holds it, once it has been marked accessed.
    /// </summary>
    /// <param name="selector">The register's selector.</param>
    /// <returns>The segment register.</returns>
    public I80286SegmentRegister Load(int selector) => new((ushort)selector, Base, Limit, (byte)(Access | 1));
}
