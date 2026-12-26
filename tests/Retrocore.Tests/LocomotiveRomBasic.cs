// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Basic;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Cpc;

namespace Retrocore.Tests;

/// <summary>
///  Runs the routines of Locomotive BASIC in a CPC's ROM one at a time, to compare with them.
/// </summary>
internal sealed class LocomotiveRomBasic
{
    private const ushort GateArray = 0x7F00;
    private const byte Mode = 0x85;

    // Free RAM under BASIC's ROM: the line or expression, and where the routine returns to.
    private const ushort Input = 0x4000;
    private const ushort Return = 0x5000;
    private const ushort Stack = 0xBFF8;

    private readonly CpcMachine _machine;
    private readonly bool _first;

    // The version's routines: storing a line, listing one, evaluating an expression, writing a number, and errors.
    private readonly ushort _store;
    private readonly ushort _list;
    private readonly ushort _evaluate;
    private readonly ushort _write;
    private readonly ushort _error;

    // What says "Division by zero" or "Overflow" and goes on with the largest number, unless the program handles errors.
    private readonly ushort _divided;
    private readonly ushort _overflowed;

    // Where a line is stored, where a listing goes, and a value and its type.
    private readonly ushort _stored;
    private readonly ushort _listing;
    private readonly ushort _value;

    // The next free place in the list of strings that are being worked with, which is after it, and the functions that are.
    private readonly ushort _strings;
    private readonly ushort _functions;

    /// <summary>
    ///  Creates a machine and runs it until BASIC is ready, or ends the test inconclusive without its ROMs.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="lines">Lines to type first, with ten seconds for them to run.</param>
    internal LocomotiveRomBasic(CpcModel model, params string[] lines)
    {
        _machine = CpcSoftwareTests.Start(model);
        if (lines.Length != 0)
        {
            CpcSoftwareTests.Type(_machine, string.Concat(lines.Select(line => line + "\r")), seconds: 10);
        }

        _first = model == CpcModel.Cpc464;
        (_store, _list, _evaluate, _write) = _first
            ? ((ushort)0xDEBB, (ushort)0xE163, (ushort)0xCEFB, (ushort)0xEE8F)
            : ((ushort)0xDFA4, (ushort)0xE254, (ushort)0xCF62, (ushort)0xEF5A);

        (_error, _divided, _overflowed) = _first
            ? ((ushort)0xCA94, (ushort)0xCAEA, (ushort)0xCAF3)
            : ((ushort)0xCB55, (ushort)0xCBB5, (ushort)0xCBBE);

        (_stored, _listing, _value) = _first
            ? ((ushort)0xAE7F, (ushort)0xACA4, (ushort)0xB0C1)
            : ((ushort)0xAE62, (ushort)0xAC8A, (ushort)0xB09F);

        (_strings, _functions) = _first ? ((ushort)0xB09A, (ushort)0xAE29) : ((ushort)0xB07C, (ushort)0xAE10);

        // BASIC's ROM is above, and RAM below, in the screen's mode 1.
        _machine.Bus.Out(GateArray, Mode);
        Memory = new(
            address => _machine.Bus.Ram[address & 0xFFFF],
            (address, value) => _machine.Bus.Write((ushort)address, value));
    }

    /// <summary>
    ///  Gets the machine's memory.
    /// </summary>
    internal DelegateBasicMemory Memory { get; }

    /// <summary>
    ///  Gets the code of the last error.
    /// </summary>
    internal int Error { get; private set; }

    /// <summary>
    ///  Stores a line as when it is typed.
    /// </summary>
    /// <param name="line">The line's characters, without its number.</param>
    /// <returns>Its tokens, or <see langword="null"/> after an error.</returns>
    internal byte[]? Store(string line)
    {
        Write([.. Encoding.Latin1.GetBytes(line), 0]);
        if (!Call(_store, registers => registers with { HL = Input })) { return null; }

        // BC has the length of the tokens and a zero.
        int start = Word(_stored);
        return Bytes(start, _machine.Processor.Registers.BC - 1);
    }

    /// <summary>
    ///  Lists a line.
    /// </summary>
    /// <param name="line">The line's tokens.</param>
    /// <returns>The characters after the number and its space.</returns>
    internal string List(byte[] line)
    {
        int length = line.Length + 5;
        Write([(byte)length, (byte)(length >> 8), 10, 0, .. line, 0, 0, 0]);
        if (!Call(_list, registers => registers with { HL = Input, DE = 10 }))
        {
            throw new AssertFailedException($"LIST failed with error {Error}.");
        }

        return Text(_listing)["10 ".Length..];
    }

    /// <summary>
    ///  Evaluates an expression.
    /// </summary>
    /// <param name="expression">The expression's tokens.</param>
    /// <returns>
    ///  The value's bytes, two for an integer, five for a real and the characters of a string with its type; or
    ///  <see langword="null"/> after an error, whose code is then in <see cref="Error"/>.
    /// </returns>
    internal (byte Type, byte[] Value)? Evaluate(byte[] expression)
    {
        Write([.. expression, 0, 0, 0]);

        // As a statement starts: no strings that are being worked with, and no function.
        BasicProgram.WriteWord(Memory, _strings, _strings + 2);
        BasicProgram.WriteWord(Memory, _functions, 0);
        BasicProgram.WriteWord(Memory, _functions + 2, 0);
        if (!Call(_evaluate, registers => registers with { HL = Input })) { return null; }
        int at = _machine.Processor.Registers.HL;
        if (Memory.Read(at) != 0)
        {
            Error = 2;
            return null;
        }

        byte type = Memory.Read(_value);
        if (type != 3) { return (type, Bytes(_value + 1, type)); }
        int descriptor = Word(_value + 1);

        // BASIC 1.1 has the empty string of a variable that isn't there in its ROM.
        return (type, Bytes(Word(descriptor + 1), _machine.Bus.Read((ushort)descriptor)));
    }

    /// <summary>
    ///  Writes a real as PRINT does, without the space before it.
    /// </summary>
    /// <param name="number">Its five bytes.</param>
    /// <returns>The text.</returns>
    internal string Print(byte[] number)
    {
        Memory.Write(_value, 5);
        for (int index = 0; index < number.Length; index++) { Memory.Write(_value + 1 + index, number[index]); }
        if (!Call(_write, registers => registers))
        {
            throw new AssertFailedException($"PRINT failed with error {Error}.");
        }

        return Text(_machine.Processor.Registers.HL);
    }

    private void Write(byte[] bytes)
    {
        for (int index = 0; index < bytes.Length; index++) { Memory.Write(Input + index, bytes[index]); }
    }

    // Calls a routine with interrupts off, and gives whether it came back without an error.
    private bool Call(ushort routine, Func<Z80Registers, Z80Registers> change)
    {
        BasicProgram.WriteWord(Memory, Stack, Return);
        while (!_machine.Processor.IsInstructionBoundary) { _machine.StepCycle(); }
        _machine.Processor.Registers = change(_machine.Processor.Registers with
        {
            PC = routine,
            SP = Stack,
            AlternateBC = GateArray | Mode,
            Iff1 = false,
            Iff2 = false
        });

        for (int step = 0; step < 2_000_000; step++)
        {
            ushort pc = _machine.Processor.Registers.PC;
            if (pc == Return) { return true; }
            if (pc == _divided || pc == _overflowed)
            {
                Error = pc == _divided ? 11 : 6;
                return false;
            }

            if (pc == _error)
            {
                Error = _first ? _machine.Processor.Registers.E : _machine.Processor.Registers.A;
                return false;
            }

            do
            {
                _machine.StepCycle();
            }
            while (!_machine.Processor.IsInstructionBoundary);
        }

        throw new AssertFailedException($"${routine:X4} did not return.");
    }

    private string Text(int address)
    {
        List<byte> bytes = [];
        for (; Memory.Read(address) is not 0 and byte value; address++) { bytes.Add(value); }
        return Encoding.Latin1.GetString([.. bytes]);
    }

    private int Word(int address) => BasicProgram.Word(Memory, address);

    private byte[] Bytes(int address, int length) =>
        [.. Enumerable.Range(address, length).Select(at => Memory.Read(at))];
}
