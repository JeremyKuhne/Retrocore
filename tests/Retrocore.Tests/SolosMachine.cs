// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.I8080;

namespace Retrocore.Tests;

/// <summary>
///  SOLOS on the 8080 core with flat memory and the ports it uses: a keyboard with scripted keys, serial and parallel
///  ports that are always ready to send, and a tape. It is not a Sol: it has no wait states, and the display is only
///  its memory and top row.
/// </summary>
internal sealed class SolosMachine
{
    /// <summary>
    ///  The ROM's address.
    /// </summary>
    internal const int RomAddress = 0xC000;

    /// <summary>
    ///  Where <see cref="Call"/> leaves the stack when a routine returns.
    /// </summary>
    internal const ushort Stack = 0x8000;

    // No command or routine a test runs takes this many instructions.
    private const long MaximumSteps = 20_000_000;

    private readonly Z80TestBus _bus = new();
    private readonly I8080Processor<Z80TestBus> _cpu;
    private readonly Queue<byte> _keys = new();
    private readonly Queue<byte> _tape = new();
    private readonly IReadOnlyDictionary<string, long> _names;
    private byte _motors;

    /// <summary>
    ///  Loads the ROM.
    /// </summary>
    /// <param name="solos">The assembled ROM.</param>
    internal SolosMachine(AssemblyResult solos)
    {
        _names = solos.SymbolsWithHistoricalNames;
        solos.Sections[0].Bytes.Span.CopyTo(_bus.Memory.AsSpan(RomAddress));

        // Port $FA has the key ready bit low when a key is waiting, and the parallel device always ready.
        _bus.InputHandler = port => (port & 0xFF) switch
        {
            0xF8 => 0x80,
            0xFA => (byte)(0x82 | (_keys.Count == 0 ? 1 : 0) | (_motors != 0 && _tape.Count > 0 ? 0x40 : 0)),
            0xFB => _tape.TryDequeue(out byte value) ? value : (byte)0,
            0xFC => _keys.Dequeue(),
            _ => 0xFF
        };

        _bus.OutputHandler = Out;
        _cpu = new I8080Processor<Z80TestBus>(_bus);
    }

    /// <summary>
    ///  Gets the memory.
    /// </summary>
    internal byte[] Memory => _bus.Memory;

    /// <summary>
    ///  Gets what the serial port sent.
    /// </summary>
    internal List<byte> SerialSent { get; } = [];

    /// <summary>
    ///  Gets the bytes written to the tape.
    /// </summary>
    internal List<byte> TapeWritten { get; } = [];

    /// <summary>
    ///  Gets the values written to port $FA that started a recorder.
    /// </summary>
    internal List<byte> MotorsUsed { get; } = [];

    /// <summary>
    ///  Gets the row of display memory at the top of the screen.
    /// </summary>
    internal int DisplayRow { get; private set; }

    /// <summary>
    ///  Gets a name's address.
    /// </summary>
    /// <param name="name">The name, current or historical.</param>
    /// <returns>The address.</returns>
    internal ushort Address(string name) => (ushort)_names[name];

    /// <summary>
    ///  Reads two bytes of memory, low byte first.
    /// </summary>
    /// <param name="address">Their address.</param>
    /// <returns>The value.</returns>
    internal int Word(int address) => Memory[address] | (Memory[address + 1] << 8);

    /// <summary>
    ///  Adds keys for SOLOS to take.
    /// </summary>
    /// <param name="keys">The keys.</param>
    internal void Type(string keys)
    {
        foreach (char key in keys) { _keys.Enqueue((byte)key); }
    }

    /// <summary>
    ///  Puts a recording in the recorders. SOLOS drops one byte as it starts one, so there is one more before it.
    /// </summary>
    /// <param name="bytes">The bytes recorded.</param>
    internal void PlayTape(byte[] bytes)
    {
        _tape.Clear();
        _tape.Enqueue(0);
        foreach (byte value in bytes) { _tape.Enqueue(value); }
    }

    /// <summary>
    ///  Gets the text of a row of the screen, without the cursor and the blanks at the end.
    /// </summary>
    /// <param name="row">The row, from the top.</param>
    /// <returns>The text.</returns>
    internal string Row(int row)
    {
        int address = 0xCC00 + (((row + DisplayRow) % 16) * 64);
        return string.Concat(Memory[address..(address + 64)].Select(value => (char)(value & 0x7F))).TrimEnd();
    }

    /// <summary>
    ///  Runs SOLOS until it has taken every key and waits for another.
    /// </summary>
    /// <param name="restart">Whether to start it, rather than go on from where the last run stopped.</param>
    internal void RunCommands(bool restart = true)
    {
        ushort wait = Address("Commands::ReadLine");
        if (restart) { _cpu.Registers = new I8080Registers { PC = Address("Start"), SP = Stack }; }
        for (long steps = 0; _keys.Count > 0 || _cpu.Registers.PC != wait; steps++)
        {
            if (steps > MaximumSteps) { Assert.Fail($"The commands do not end: PC is ${_cpu.Registers.PC:X4}."); }
            _cpu.StepInstruction();
        }
    }

    /// <summary>
    ///  Prints characters on the display, one call for each.
    /// </summary>
    /// <param name="characters">The characters.</param>
    /// <returns>What the last call returned.</returns>
    internal SolosResult Print(params byte[] characters)
    {
        SolosResult result = default;
        foreach (byte character in characters)
        {
            result = Call("Display::Print", bc: (ushort)(character << 8));
        }

        return result;
    }

    /// <summary>
    ///  Calls a routine, which must return with the stack as it was.
    /// </summary>
    /// <param name="name">Its name.</param>
    /// <param name="a">A.</param>
    /// <param name="bc">BC.</param>
    /// <param name="de">DE.</param>
    /// <param name="hl">HL.</param>
    /// <returns>What it returned.</returns>
    internal SolosResult Call(string name, byte a = 0, ushort bc = 0, ushort de = 0, ushort hl = 0)
    {
        // The return address is 0, where nothing runs.
        Memory[Stack - 2] = 0;
        Memory[Stack - 1] = 0;
        I8080Registers registers = new() { PC = Address(name), SP = Stack - 2, A = a, BC = bc, DE = de, HL = hl };
        SolosResult result = Run(registers, stop: 0);
        result.Registers.SP.Should().Be(Stack, $"{name} returns to its caller");
        return result;
    }

    /// <summary>
    ///  Runs from some registers until an address.
    /// </summary>
    /// <param name="registers">The registers.</param>
    /// <param name="stop">The address.</param>
    /// <returns>The registers there, and the states it took.</returns>
    internal SolosResult Run(I8080Registers registers, ushort stop)
    {
        _cpu.Registers = registers;
        ulong start = _cpu.CycleCount;
        for (long steps = 0; _cpu.Registers.PC != stop; steps++)
        {
            if (steps > MaximumSteps) { Assert.Fail($"The routine does not end: PC is ${_cpu.Registers.PC:X4}."); }
            _cpu.StepInstruction();
        }

        return new SolosResult(_cpu.Registers, _cpu.CycleCount - start);
    }

    private void Out(ushort port, byte value)
    {
        switch (port & 0xFF)
        {
            case 0xF9:
                SerialSent.Add(value);
                break;
            case 0xFA:
                _motors = (byte)(value & 0xC0);
                if (_motors != 0) { MotorsUsed.Add(value); }
                break;
            case 0xFB:
                TapeWritten.Add(value);
                break;
            case 0xFE:
                DisplayRow = value & 0x0F;
                break;
        }
    }
}
