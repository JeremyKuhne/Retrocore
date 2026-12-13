// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Z80;
using Retrocore.Hosting;
using Retrocore.Machines.Trs80;
using Retrocore.Media.Trs80;

namespace Retrocore.Debug;

/// <summary>
///  Completes the data transfer of a verified SDK <c>level2</c> project's SYSTEM tape, on a Model I with Level II 1.2
///  or 1.3, or a Model III.
/// </summary>
/// <remarks>
///  <para>
///   The transfer completes where SYSTEM's loader (<c>ST_SYSTEM</c> in Level2.asm) has matched the tape's name and
///   reaches <c>GETDT</c>, before the first block: the blocks go into memory, the deck's head moves on to the end
///   block's <c>$78</c>, at the same place in its bit cell, and the registers and the blinking asterisk are left as
///   the last good block leaves them at <c>GETDT</c>. The ROM then reads the entry address and stops the motor
///   itself, as it does after a real load. Below the stack pointer is still what reading the name pushed, rather
///   than the last block's checksum, which the ROM's reads after <c>GETDT</c> overwrite as a real load's do.
///  </para>
///  <para>
///   The ROMs, the tape and the program's place in RAM are verified before boot runs, and the ROM's and the deck's
///   state at the boundary before anything changes; any difference leaves the load to run in full.
///  </para>
/// </remarks>
/// <typeparam name="TBus">The machine's bus.</typeparam>
internal sealed class Trs80TapeTransfer<TBus> : ITapeSkip where TBus : IBus<ushort, byte>, IPortBus<ushort, byte>
{
    // SYSTEM's loader, the same in Level II 1.2 and 1.3 and the Model III's ROM.
    private const ushort LoaderBlocks = 0x02E7;             // GETDT
    private const ushort LoaderStack = 0x4288;              // ST_SYSTEM's stack
    private const ushort BlinkCharacter = 0x3C3F;           // CASSETTE_BLINK_CHAR
    private const byte BlinkToggle = 0x0A;                  // between * and a space

    // The Model III's tape reader: REDLOC, the reader, as RDATA, CASDCB zero for 500 baud, and BLINK's byte count.
    private const ushort Reader = 0x420E;
    private const ushort Model3Reader500 = 0x3203;
    private const ushort Speed = 0x4211;
    private const ushort BlinkCount = 0x4212;
    private const byte BlinkMask = 0x5F;

    private readonly Z80Processor<TBus> _cpu;
    private readonly TBus _bus;
    private readonly Trs80CassetteDrive _deck;
    private readonly CassetteImage _tape;
    private readonly bool _model3;
    private readonly int _mount;
    private readonly long _version;
    private readonly IReadOnlyList<(int Address, byte[] Bytes)> _blocks;
    private readonly int _nameEnd;
    private readonly int _endBlock;
    private bool _refusedForGood;

    /// <summary>
    ///  Prepares the transfer of a verified tape.
    /// </summary>
    /// <param name="cpu">The machine's Z80.</param>
    /// <param name="bus">The machine's bus.</param>
    /// <param name="deck">The cassette recorder.</param>
    /// <param name="tape">The verified tape in it.</param>
    /// <param name="model3">Whether the ROM is the Model III's.</param>
    /// <param name="blocks">The tape's blocks.</param>
    /// <param name="nameEnd">The byte after the name as far as it was typed, which the loader reads next.</param>
    internal Trs80TapeTransfer(
        Z80Processor<TBus> cpu, TBus bus, Trs80CassetteDrive deck, CassetteImage tape, bool model3,
        IReadOnlyList<(int Address, byte[] Bytes)> blocks, int nameEnd)
    {
        _cpu = cpu;
        _bus = bus;
        _deck = deck;
        _tape = tape;
        _model3 = model3;
        _mount = deck.MountGeneration;
        _version = tape.Version;
        _blocks = blocks;
        _nameEnd = nameEnd;
        _endBlock = tape.Bytes.Count - 3;

        // The head cannot finish the name's last bit sooner than a cell for each bit before it.
        long cells = ((nameEnd - deck.Transport.Position) * 8) - 1;
        EarliestCycle = cpu.CycleCount + (ulong)Math.Max(0, cells * deck.CellCycles);
    }

    /// <inheritdoc/>
    public ushort Boundary => LoaderBlocks;

    /// <inheritdoc/>
    public ulong EarliestCycle { get; }

    /// <summary>
    ///  Gets whether a launch should stop looking for the boundary: the tape changed, the head moved past the name's
    ///  end into the blocks, which the ROM is then reading itself, or the loader's arrival was refused for a stack that
    ///  isn't its own, a reset held there, a Model III reader set otherwise, or a deck not where the skip needs it.
    ///  None of those pass by the loader's next arrival, which comes after the head has read on, and once one has
    ///  refused it the transfer no longer completes. A refusal for an interrupt due or enabled, a WAIT, or the
    ///  processor being mid-instruction, waiting or elsewhere, leaves it to try again then.
    /// </summary>
    public bool Expired =>
        _refusedForGood
            || !ReferenceEquals(_deck.Tape, _tape)
            || _deck.MountGeneration != _mount
            || _tape.Version != _version
            || _tape.IsDirty
            || _deck.Transport.Position > _nameEnd;

    /// <inheritdoc/>
    public bool TryComplete()
    {
        Z80Registers registers = _cpu.Registers;

        // Not yet at the loader's arrival, or an interrupt due or enabled there or a WAIT, which pass once taken or
        // released; the rest doesn't pass by the next arrival.
        if (!_cpu.IsInstructionBoundary
            || _cpu.IsWaiting
            || (_cpu.Signals & (Z80Signals.NonMaskableInterrupt | Z80Signals.Wait)) != Z80Signals.None
            || registers.Iff1
            || registers.PC != LoaderBlocks)
        {
            return false;
        }

        if (_refusedForGood
            || (_cpu.Signals & Z80Signals.Reset) != Z80Signals.None
            || registers.SP != LoaderStack
            || !ReferenceEquals(_deck.Tape, _tape)
            || _deck.MountGeneration != _mount
            || _tape.Version != _version
            || _tape.IsDirty
            || (_model3 && (_bus.Read(Speed) != 0 || Word(Reader) != Model3Reader500))
            || !_deck.TrySkip(_nameEnd, _endBlock))
        {
            _refusedForGood = true;
            return false;
        }

        // The blocks, each where it says, and the registers the last one leaves at GETDT: B counted down, C its
        // checksum, matched by the checksum byte read into A (CP C), and HL past its bytes.
        byte checksum = 0;
        int end = 0;
        foreach ((int address, byte[] bytes) in _blocks)
        {
            checksum = (byte)(address + (address >> 8));
            for (int index = 0; index < bytes.Length; index++)
            {
                _bus.Write((ushort)(address + index), bytes[index]);
                checksum += bytes[index];
            }

            end = address + bytes.Length;
        }

        registers.A = registers.C = checksum;
        registers.B = 0;
        registers.HL = (ushort)end;
        registers.F = (byte)(0x42 | (checksum & 0x28));    // CP C, equal: zero and subtract, X and Y from C
        _cpu.Registers = registers;
        _cpu.Latches = _cpu.Latches with { WZ = LoaderBlocks, Q = 0 }; // JR Z,GETDT

        // Level II's BCASIN blinks the asterisk at GETDT for each block, which the ROM's own pass makes one more; the
        // Model III's reader blinks it every 32 bytes it reads.
        byte blink = _bus.Read(BlinkCharacter);
        if (_model3)
        {
            byte count = _bus.Read(BlinkCount);
            for (int read = _nameEnd; read < _endBlock; read++)
            {
                count = (byte)((count + 1) & BlinkMask);
                if (count == 0) { blink ^= BlinkToggle; }
            }

            _bus.Write(BlinkCount, count);
        }
        else if ((_blocks.Count & 1) != 0)
        {
            blink ^= BlinkToggle;
        }

        _bus.Write(BlinkCharacter, blink);
        return true;
    }

    private ushort Word(ushort address) => (ushort)(_bus.Read(address) | (_bus.Read((ushort)(address + 1)) << 8));
}
