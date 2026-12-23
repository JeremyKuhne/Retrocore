// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Macintosh;
using System.Buffers.Binary;
using System.Text;

namespace Retrocore.Tests;

/// <summary>
///  Calls the Macintosh's File Manager from a program of one trap, with a parameter block and a name.
/// </summary>
/// <param name="machine">The machine.</param>
/// <param name="checker">What runs it.</param>
internal sealed class MacFileCalls(MacintoshMachine machine, MacRomContractChecker checker)
{
    /// <summary>
    ///  The parameter block's address.
    /// </summary>
    public const uint Block = 0x6_0100;

    /// <summary>
    ///  The address of the name that the parameter block has.
    /// </summary>
    public const uint Name = 0x6_0200;

    /// <summary>
    ///  Of a trap word, set for the hierarchical file system's form of a call.
    /// </summary>
    public const int Hierarchical = 0x0200;

    private const uint Program = 0x6_0000;

    /// <summary>
    ///  Writes bytes to memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="bytes">The bytes.</param>
    public void Bytes(uint address, params ReadOnlySpan<byte> bytes) => bytes.CopyTo(machine.Bus.Ram[(int)address..]);

    /// <summary>
    ///  Sets the name that the parameter block has.
    /// </summary>
    /// <param name="text">The name.</param>
    public void SetName(string text) => SetText(Name, text);

    /// <summary>
    ///  Writes a string with its length to memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="text">The string.</param>
    public void SetText(uint address, string text)
    {
        machine.Bus.Ram[(int)address] = (byte)text.Length;
        Encoding.ASCII.GetBytes(text, machine.Bus.Ram[((int)address + 1)..]);
    }

    /// <summary>
    ///  Writes a long to memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The long.</param>
    public void SetLong(uint address, uint value) =>
        BinaryPrimitives.WriteUInt32BigEndian(machine.Bus.Ram[(int)address..], value);

    /// <summary>
    ///  Writes a word to memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <param name="value">The word.</param>
    public void SetWord(uint address, int value) =>
        BinaryPrimitives.WriteUInt16BigEndian(machine.Bus.Ram[(int)address..], (ushort)value);

    /// <summary>
    ///  Reads a long from memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The long.</returns>
    public uint Long(uint address) => BinaryPrimitives.ReadUInt32BigEndian(machine.Bus.Ram[(int)address..]);

    /// <summary>
    ///  Reads a word from memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The word.</returns>
    public ushort Word(uint address) => BinaryPrimitives.ReadUInt16BigEndian(machine.Bus.Ram[(int)address..]);

    /// <summary>
    ///  Reads a string with its length from memory.
    /// </summary>
    /// <param name="address">The address.</param>
    /// <returns>The string.</returns>
    public string Text(uint address) =>
        Encoding.ASCII.GetString(machine.Bus.Ram.Slice((int)address + 1, machine.Bus.Ram[(int)address]));

    /// <summary>
    ///  Makes a call with the parameter block.
    /// </summary>
    /// <param name="trap">The trap word.</param>
    /// <param name="selector">What D0 has, for the traps that have several routines.</param>
    /// <returns>The call's result.</returns>
    public int Call(int trap, uint selector = 0)
    {
        SetWord(Program, trap);
        SetWord(Program + 2, 0x60FE);
        SetLong(Block + 18, Name);
        machine.Processor.Registers = machine.Processor.Registers with
        {
            D0 = selector,
            A0 = Block,
            ProgramCounter = Program
        };

        checker.RunTo(Program + 2);
        return (short)machine.Processor.Registers.D0;
    }
}
