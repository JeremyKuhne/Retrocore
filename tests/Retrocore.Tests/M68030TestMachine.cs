// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Assembler;
using Retrocore.Cpu.M68030;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  A 68030 and a 68882 with flat RAM and a program at <see cref="Program"/>, in supervisor mode with both caches off.
/// </summary>
internal sealed class M68030TestMachine
{
    /// <summary>
    ///  Where the program is.
    /// </summary>
    public const uint Program = 0x1000;

    /// <summary>
    ///  The interrupt stack's top.
    /// </summary>
    public const uint Stack = 0x8000;

    /// <summary>
    ///  Assembles a program and points the processor at it.
    /// </summary>
    /// <param name="lines">The program's lines.</param>
    public M68030TestMachine(params string[] lines)
    {
        Cpu = new(Bus, Coprocessor);
        Load(Program, lines);

        // Each vector has 16 bytes for its handler, past the vectors.
        for (uint vector = 0; vector < 256; vector++) { WriteLong(vector * 4, Handler(vector)); }

        Registers = new()
        {
            ProgramCounter = Program,
            StatusRegister = 0x2700,
            InterruptStackPointer = Stack,
            MasterStackPointer = 0x9000,
            UserStackPointer = 0xA000
        };
    }

    /// <summary>
    ///  Gets the memory and the record of bus cycles.
    /// </summary>
    public M68030TestBus Bus { get; } = new();

    /// <summary>
    ///  Gets the floating-point coprocessor.
    /// </summary>
    public M68882 Coprocessor { get; } = new();

    /// <summary>
    ///  Gets the processor.
    /// </summary>
    public M68030Processor<M68030TestBus> Cpu { get; }

    /// <summary>
    ///  Gets or sets the processor's registers.
    /// </summary>
    public M68030Registers Registers
    {
        get => Cpu.Registers;
        set => Cpu.Registers = value;
    }

    /// <summary>
    ///  Gets where a vector's handler is, unless a test moves it.
    /// </summary>
    /// <param name="vector">The vector's number.</param>
    /// <returns>The address.</returns>
    public static uint Handler(uint vector) => 0x10000 + (vector * 16);

    /// <summary>
    ///  Assembles code into memory.
    /// </summary>
    /// <param name="address">Where it goes.</param>
    /// <param name="lines">Its lines.</param>
    /// <returns>Its size in bytes.</returns>
    public int Load(uint address, params string[] lines)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(string.Join('\n', lines)),
            new AssemblyOptions(M68030Isa.Name, (int)address, 0x400));

        result.Diagnostics.Should().BeEmpty();
        ReadOnlyMemory<byte> code = result.Sections[0].Bytes;
        code.Span.CopyTo(Bus.Memory.AsSpan((int)address));
        return code.Length;
    }

    /// <summary>
    ///  Runs some instructions.
    /// </summary>
    /// <param name="count">How many.</param>
    /// <returns>The clocks they took.</returns>
    public int Step(int count = 1)
    {
        ulong start = Cpu.Clocks;
        for (int i = 0; i < count; i++) { Cpu.Step(); }

        return (int)(Cpu.Clocks - start);
    }

    /// <summary>
    ///  Reads a word of memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The word.</returns>
    public ushort ReadWord(uint address) => BinaryPrimitives.ReadUInt16BigEndian(Bus.Memory.AsSpan((int)address));

    /// <summary>
    ///  Reads a longword of memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The longword.</returns>
    public uint ReadLong(uint address) => BinaryPrimitives.ReadUInt32BigEndian(Bus.Memory.AsSpan((int)address));

    /// <summary>
    ///  Writes a longword of memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The longword.</param>
    public void WriteLong(uint address, uint value) =>
        BinaryPrimitives.WriteUInt32BigEndian(Bus.Memory.AsSpan((int)address), value);
}
