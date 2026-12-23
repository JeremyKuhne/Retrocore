// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Macintosh;
using System.Buffers.Binary;

namespace Retrocore.Tests;

/// <summary>
///  Calls the Macintosh's Toolbox and Operating System from a program of one trap, which puts the parameters on the
///  stack, and draws in an image of its own.
/// </summary>
/// <param name="machine">The machine.</param>
/// <param name="checker">What runs it.</param>
internal sealed class MacDrawingCalls(MacintoshMachine machine, MacRomContractChecker checker)
{
    /// <summary>
    ///  The image's address.
    /// </summary>
    public const uint Image = 0x6_2000;

    /// <summary>
    ///  The bytes of a line of the image.
    /// </summary>
    public const int RowBytes = 32;

    /// <summary>
    ///  The lines of the image.
    /// </summary>
    public const int Lines = 64;

    private const uint Program = 0x6_0000;

    // Where the next parameter in memory goes.
    private uint _next = 0x6_3000;

    /// <summary>
    ///  Makes a call.
    /// </summary>
    /// <param name="trap">The trap word.</param>
    /// <param name="arguments">The parameters: an <see cref="int"/> is a word and a <see cref="uint"/> a long.</param>
    public void Call(int trap, params ReadOnlySpan<object> arguments) => Run(trap, 0, arguments);

    /// <summary>
    ///  Makes a call that returns a word.
    /// </summary>
    /// <param name="trap">The trap word.</param>
    /// <param name="arguments">The parameters.</param>
    /// <returns>The word.</returns>
    public short Word(int trap, params ReadOnlySpan<object> arguments) => (short)(Run(trap, 2, arguments) >> 16);

    /// <summary>
    ///  Makes a call that returns a truth value.
    /// </summary>
    /// <param name="trap">The trap word.</param>
    /// <param name="arguments">The parameters.</param>
    /// <returns>The value.</returns>
    public bool Is(int trap, params ReadOnlySpan<object> arguments) => Run(trap, 2, arguments) >> 24 != 0;

    /// <summary>
    ///  Makes a call that returns a long.
    /// </summary>
    /// <param name="trap">The trap word.</param>
    /// <param name="arguments">The parameters.</param>
    /// <returns>The long.</returns>
    public uint Long(int trap, params ReadOnlySpan<object> arguments) => Run(trap, 4, arguments);

    /// <summary>
    ///  Makes a call that takes its parameters in registers.
    /// </summary>
    /// <param name="trap">The trap word.</param>
    /// <param name="a0">What A0 has.</param>
    /// <param name="d0">What D0 has.</param>
    /// <param name="a1">What A1 has.</param>
    /// <param name="arguments">Parameters on the stack, for the few that take both.</param>
    /// <returns>A0 and D0 after the call.</returns>
    public (uint A0, uint D0) Registers(
        int trap,
        uint a0 = 0,
        uint d0 = 0,
        uint a1 = 0,
        params ReadOnlySpan<object> arguments)
    {
        machine.Processor.Registers = machine.Processor.Registers with { A0 = a0, D0 = d0, A1 = a1 };
        Run(trap, 0, arguments);
        return (machine.Processor.Registers.A0, machine.Processor.Registers.D0);
    }

    /// <summary>
    ///  Runs a program's instructions, which leave the stack as it was.
    /// </summary>
    /// <param name="words">The instructions.</param>
    public void Code(params ReadOnlySpan<int> words)
    {
        for (int index = 0; index < words.Length; index++)
        {
            BinaryPrimitives.WriteUInt16BigEndian(machine.Bus.Ram[((int)Program + index * 2)..], (ushort)words[index]);
        }

        uint end = Program + 2 * (uint)words.Length;
        BinaryPrimitives.WriteUInt16BigEndian(machine.Bus.Ram[(int)end..], 0x60FE);
        uint stack = machine.Processor.Registers.SupervisorStackPointer;
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = Program };
        checker.RunTo(end);
        machine.Processor.Registers.SupervisorStackPointer.Should().Be(stack);
    }

    /// <summary>
    ///  Puts words in memory for a parameter.
    /// </summary>
    /// <param name="words">The words.</param>
    /// <returns>Their address.</returns>
    public uint Words(params ReadOnlySpan<int> words)
    {
        uint address = Room(words.Length * 2);
        for (int index = 0; index < words.Length; index++)
        {
            BinaryPrimitives.WriteUInt16BigEndian(machine.Bus.Ram[((int)address + index * 2)..], (ushort)words[index]);
        }

        return address;
    }

    /// <summary>
    ///  Puts bytes in memory for a parameter.
    /// </summary>
    /// <param name="bytes">The bytes.</param>
    /// <returns>Their address.</returns>
    public uint Bytes(params ReadOnlySpan<byte> bytes)
    {
        uint address = Room(bytes.Length);
        bytes.CopyTo(machine.Bus.Ram[(int)address..]);
        return address;
    }

    /// <summary>
    ///  Puts a string with its length in memory for a parameter.
    /// </summary>
    /// <param name="text">The string.</param>
    /// <returns>Its address.</returns>
    public uint Text(string text) => Bytes([(byte)text.Length, .. System.Text.Encoding.ASCII.GetBytes(text)]);

    /// <summary>
    ///  Reads a word from memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The word.</returns>
    public short At(uint address) => BinaryPrimitives.ReadInt16BigEndian(machine.Bus.Ram[(int)address..]);

    /// <summary>
    ///  Reads a long from memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The long.</returns>
    public uint LongAt(uint address) => BinaryPrimitives.ReadUInt32BigEndian(machine.Bus.Ram[(int)address..]);

    /// <summary>
    ///  Changes a long in memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The long.</param>
    public void SetLong(uint address, uint value) =>
        BinaryPrimitives.WriteUInt32BigEndian(machine.Bus.Ram[(int)address..], value);

    /// <summary>
    ///  Reads bytes from memory.
    /// </summary>
    /// <param name="address">Their address.</param>
    /// <param name="count">How many.</param>
    /// <returns>The bytes.</returns>
    public byte[] BytesAt(uint address, int count) => machine.Bus.Ram.Slice((int)address, count).ToArray();

    /// <summary>
    ///  Whitens the image.
    /// </summary>
    public void Clear() => machine.Bus.Ram.Slice((int)Image, RowBytes * Lines).Clear();

    /// <summary>
    ///  Copies the image.
    /// </summary>
    /// <returns>Its bytes.</returns>
    public byte[] Copy() => machine.Bus.Ram.Slice((int)Image, RowBytes * Lines).ToArray();

    /// <summary>
    ///  How many black points there are in the image.
    /// </summary>
    /// <returns>The number.</returns>
    public int Count() => Copy().Sum(value => System.Numerics.BitOperations.PopCount(value));

    /// <summary>
    ///  Whether a point of the image is black.
    /// </summary>
    /// <param name="line">The line.</param>
    /// <param name="column">The column.</param>
    /// <returns><see langword="true"/> if it is black.</returns>
    public bool IsBlack(int line, int column) =>
        (machine.Bus.Ram[(int)Image + line * RowBytes + column / 8] & (0x80 >> (column % 8))) != 0;

    private uint Room(int bytes)
    {
        uint address = _next;
        _next += (uint)(bytes + 1) & ~1u;
        return address;
    }

    private uint Run(int trap, int resultBytes, ReadOnlySpan<object> arguments)
    {
        int at = (int)Program;
        Span<byte> ram = machine.Bus.Ram;
        uint stack = machine.Processor.Registers.SupervisorStackPointer;

        // Room for the result: SUBQ.W #n,A7.
        if (resultBytes != 0) { Add(ram, 0x514F | (resultBytes << 9)); }
        foreach (object argument in arguments)
        {
            // MOVE.W #n,-(A7) and MOVE.L #n,-(A7).
            if (argument is uint value)
            {
                Add(ram, 0x2F3C);
                Add(ram, (int)(value >> 16));
                Add(ram, (int)value);
            }
            else
            {
                Add(ram, 0x3F3C);
                Add(ram, (int)argument);
            }
        }

        Add(ram, trap);
        Add(ram, 0x60FE);
        machine.Processor.Registers = machine.Processor.Registers with { ProgramCounter = Program };
        checker.RunTo((uint)at - 2);

        // The routine has taken its parameters off the stack.
        uint after = machine.Processor.Registers.SupervisorStackPointer;
        after.Should().Be(stack - (uint)resultBytes, $"trap ${trap:X4} takes its parameters");
        uint result = LongAt(after);
        machine.Processor.Registers = machine.Processor.Registers with { SupervisorStackPointer = stack };
        return result;

        void Add(Span<byte> memory, int word)
        {
            BinaryPrimitives.WriteUInt16BigEndian(memory[at..], (ushort)word);
            at += 2;
        }
    }
}
