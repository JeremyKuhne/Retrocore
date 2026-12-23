// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Macintosh;
using System.Buffers.Binary;

namespace Retrocore.Tests;

/// <summary>
///  A program that calls the Toolbox managers of a Macintosh's ROM, each in many ways. What the 64K ROM of the
///  Macintosh 512K hasn't, it leaves out there.
/// </summary>
/// <param name="machine">The machine.</param>
/// <param name="checker">What runs it.</param>
internal sealed partial class MacManagerCalls(MacintoshMachine machine, MacRomContractChecker checker)
{
    private const int True = 0x100;
    private const int False = 0;

    // An address after the later ROMs.
    private const uint End = 0x44_0000;

    // The first of the 64K ROM that the Toolbox is, in words from the ROM's start.
    private const uint FirstOffset = 0x533A / 2;
    private const uint EndOffset = 0x8000;

    // Low memory.
    private const uint MouseMoved = 0x828;
    private const uint MouseRaw = 0x82C;
    private const uint CursorMoved = 0x8CE;
    private const uint KeysHeld = 0x174;
    private const uint ResErr = 0xA60;
    private const uint ApplZone = 0x2AA;

    // Where the later ROMs have their managers and drivers from.
    private readonly uint _first = machine.Model.IsSE ? 0x40_9896u : 0x40_F456;

    // Where the later ROMs have the Toolbox's vectors.
    private readonly uint _toolbox = machine.Model.IsSE ? 0xE00u : 0xC00;

    private readonly MacDrawingCalls _calls = new(machine, checker);
    private readonly bool _hasLargeRom = machine.Model.RomSize != MacModel.Mac512K.RomSize;

    /// <summary>
    ///  Reads the Operating System's 256 vectors and the Toolbox's 512, or the 64K ROM's 512 for both, which are words:
    ///  half of the offset in the ROM.
    /// </summary>
    /// <returns>Each one's address and what it has.</returns>
    public Dictionary<uint, uint> ReadVectors() => !_hasLargeRom
        ? Enumerable.Range(0, 0x200).Select(index => 0x400 + 2 * (uint)index)
            .ToDictionary(address => address, address => (uint)(ushort)_calls.At(address))
        : Enumerable.Range(0, 0x100).Select(index => 0x400 + 4 * (uint)index)
            .Concat(Enumerable.Range(0, 0x200).Select(index => _toolbox + 4 * (uint)index))
            .ToDictionary(address => address, _calls.LongAt);

    /// <summary>
    ///  Lets the disk start until the Finder waits, and then starts a program in its place, with the ROM's own routines.
    /// </summary>
    /// <param name="own">The vectors as the ROM sets them.</param>
    public void Start(Dictionary<uint, uint> own)
    {
        for (int second = 0; second < 40; second++) { checker.RunFor(MacintoshMachine.ClocksPerSecond); }
        checker.RunTo("GetOSEvent::Done");
        checker.Forget();
        foreach ((uint address, uint routine) in own)
        {
            if (!_hasLargeRom)
            {
                if (routine is >= FirstOffset and < EndOffset)
                {
                    BinaryPrimitives.WriteUInt16BigEndian(machine.Bus.Ram[(int)address..], (ushort)routine);
                }
            }
            else if (routine >= _first && routine < End)
            {
                _calls.SetLong(address, routine);
            }
        }

        machine.Processor.Registers = machine.Processor.Registers with { StatusRegister = 0x2000 };

        // The Finder's tasks go with its heap.
        const uint FirstTask = 0x162;
        uint zone = _calls.LongAt(ApplZone);
        for (uint task = _calls.LongAt(FirstTask), next; task != 0; task = next)
        {
            next = _calls.LongAt(task);
            if (task > zone) { System("VRemove", task); }
        }

        // So do its routines: DeskHook, DragHook, MBarHook, MenuHook and ResErrProc.
        foreach (uint hook in (uint[])[0xA6C, 0x9F6, 0xA2C, 0xA30, 0xAF2]) { _calls.SetLong(hook, 0); }
        Long("UnlodeScrap").Should().Be(0, "the scrap goes to the disk");
        System("InitApplZone");
        System("SetApplLimit", 0x5_F000);
        Call("InitGraf", _calls.LongAt(machine.Processor.Registers.A5));
        Call("InitFonts");
        Call("InitWindows");
        Call("InitMenus");
        Call("TEInit");
        Call("InitDialogs", 0u);
        Call("InitCursor");
    }

    private static int Trap(string name) => MacTraps.Set.Parse(name) ?? throw new ArgumentException(name);

    // An error as D0's long.
    private static uint Error(int number) => unchecked((uint)number);

    private void Call(string trap, params ReadOnlySpan<object> arguments) => _calls.Call(Trap(trap), arguments);

    private short Word(string trap, params ReadOnlySpan<object> arguments) => _calls.Word(Trap(trap), arguments);

    private bool Is(string trap, params ReadOnlySpan<object> arguments) => _calls.Is(Trap(trap), arguments);

    private uint Long(string trap, params ReadOnlySpan<object> arguments) => _calls.Long(Trap(trap), arguments);

    // Bit 8 of an Operating System's trap word has A0 kept as the routine leaves it.
    private (uint A0, uint D0) System(string trap, uint a0 = 0, uint d0 = 0, uint a1 = 0) =>
        _calls.Registers(Trap(trap) | 0x100, a0, d0, a1);
}
