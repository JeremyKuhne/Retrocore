// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Debug;
using Retrocore.Documentation;
using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using System.Buffers.Binary;

namespace Retrocore.Tests;

/// <summary>
///  Runs a machine and checks at each routine's return that it kept the registers its <c>Keeps:</c> lists.
/// </summary>
internal sealed class MacRomContractChecker
{
    private readonly MacintoshMachine _machine;
    private readonly AssemblyResult _assembled;
    private readonly Dictionary<string, int> _routines;
    private readonly Dictionary<uint, string> _entries;
    private readonly Dictionary<uint, DebugContract> _contracts;
    private readonly HashSet<string> _returned = [];
    private readonly List<(string Routine, uint Return, uint Stack, uint[] Before)> _running = [];
    private readonly PriorityQueue<Action, ulong> _later = new();

    /// <summary>
    ///  Creates a checker.
    /// </summary>
    /// <param name="machine">The machine.</param>
    /// <param name="assembled">The ROM's source, assembled.</param>
    /// <param name="routines">Each routine and the address register it returns through, or 7 for the stack.</param>
    public MacRomContractChecker(MacintoshMachine machine, AssemblyResult assembled, Dictionary<string, int> routines)
    {
        _machine = machine;
        _assembled = assembled;
        _routines = routines;
        _entries = routines.Keys.ToDictionary(name => (uint)assembled.Symbols[name]);
        SourceMapModule module = new(assembled, MacMemoryArea.Rom);
        _contracts = DebugContracts.Build(
            new DocumentationResolver(module.Documentation),
            "",
            new DebugRegisters(M68000Isa.Description),
            name => module.TryResolve(name, out long value) ? value : null,
            0xFF_FFFF);
    }

    /// <summary>
    ///  The routines that have returned.
    /// </summary>
    public IReadOnlyCollection<string> Returned => _returned;

    /// <summary>
    ///  How many routines have not returned.
    /// </summary>
    public int Running => _running.Count;

    /// <summary>
    ///  The routines that have not returned, the last one called at the end.
    /// </summary>
    public IEnumerable<string> Unfinished => _running.Select(call => call.Routine);

    /// <summary>
    ///  Runs to the next instruction at a name of the source's.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <param name="offset">How far from it.</param>
    public void RunTo(string name, uint offset = 0) => RunTo(AddressOf(name) + offset);

    /// <summary>
    ///  Finds a name of the source's.
    /// </summary>
    /// <param name="name">The name.</param>
    /// <returns>Its address.</returns>
    public uint AddressOf(string name) => (uint)_assembled.Symbols[name];

    /// <summary>
    ///  Runs to the next instruction at an address.
    /// </summary>
    /// <param name="address">The address.</param>
    public void RunTo(uint address)
    {
        // Formatting a 1.4 MB disk takes the longest, over a minute.
        ulong limit = _machine.Clock + (120 * MacintoshMachine.ClocksPerSecond);
        do
        {
            Step();
            if (_machine.Clock < limit) { continue; }
            Assert.Fail(
                $"The ROM is at ${_machine.Processor.Registers.ProgramCounter:X6} and not at ${address:X6}, in "
                    + $"{string.Join(", ", Unfinished)}.");
        }
        while (_machine.Processor.Registers.ProgramCounter != address);
    }

    /// <summary>
    ///  Forgets the routines that have not returned, as another program starts and they never will.
    /// </summary>
    public void Forget() => _running.Clear();

    /// <summary>
    ///  Runs for a time.
    /// </summary>
    /// <param name="clocks">The processor's clocks.</param>
    public void RunFor(ulong clocks)
    {
        ulong end = _machine.Clock + clocks;
        while (_machine.Clock < end) { Step(); }
    }

    /// <summary>
    ///  Has something happen while the machine runs, such as the mouse's button being released.
    /// </summary>
    /// <param name="ticks">After how many 60ths of a second.</param>
    /// <param name="action">What happens.</param>
    public void After(int ticks, Action action) =>
        _later.Enqueue(action, _machine.Clock + (ulong)ticks * MacintoshMachine.ClocksPerSecond / 60);

    /// <summary>
    ///  Runs an instruction.
    /// </summary>
    public void Step()
    {
        do { _machine.Step(); } while (!_machine.Processor.IsInstructionBoundary);
        while (_later.TryPeek(out Action? action, out ulong clock) && _machine.Clock >= clock)
        {
            _later.Dequeue();
            action();
        }

        // The processor has 24 lines for an address, and a handle's flags can be in the high byte.
        uint address = _machine.Processor.Registers.ProgramCounter & 0xFF_FFFF;
        bool isEntry = _entries.TryGetValue(address, out string? routine);
        if (!isEntry && (_running.Count == 0 || _running[^1].Return != address)) { return; }
        uint[] registers = Registers(_machine);

        // One routine can go on into the next, and then both return.
        while (_running.Count > 0 && _running[^1].Return == address && registers[15] >= _running[^1].Stack)
        {
            (string name, _, _, uint[] before) = _running[^1];
            _running.RemoveAt(_running.Count - 1);
            _returned.Add(name);
            foreach (string register in _contracts[(uint)_assembled.Symbols[name]].Registers)
            {
                // The stack pointer is past the return address again.
                int index = (register[0] == 'A' ? 8 : 0) + register[1] - '0';
                uint expected = before[index] + (index == 15 && _routines[name] == 7 ? 4u : 0);
                registers[index].Should().Be(expected, $"{name} keeps {register}");
            }
        }

        if (routine is null) { return; }
        uint through = registers[8 + _routines[routine]];
        uint target = through;
        if (_routines[routine] == 7)
        {
            target = BinaryPrimitives.ReadUInt32BigEndian(_machine.Bus.Ram[(int)through..]);
        }

        _running.Add((routine, target & 0xFF_FFFF, registers[15], registers));
    }

    // D0 to D7 and A0 to A7.
    private static uint[] Registers(MacintoshMachine machine)
    {
        M68000Registers registers = machine.Processor.Registers;
        return
        [
            registers.D0, registers.D1, registers.D2, registers.D3, registers.D4, registers.D5, registers.D6, registers.D7,
            registers.A0, registers.A1, registers.A2, registers.A3, registers.A4, registers.A5, registers.A6,
            registers.SupervisorStackPointer
        ];
    }
}
