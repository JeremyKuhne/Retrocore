// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using System.Numerics;
using System.Security.Cryptography;
using System.Text;
using Retrocore.Machines.Commodore;
using Retrocore.Media.Commodore;

namespace Retrocore.Hosting;

/// <summary>
///  Completes the data transfer of a verified canonical PET tape.
/// </summary>
internal sealed class PetTapeSkip : ITapeSkip
{
    /// <summary>
    ///  The SDK PET 4032 BASIC 4 LD100 tail jump to TRD.
    /// </summary>
    internal const ushort Boundary = 0xF3FE;

    // The BASIC 4 KERNAL's addresses, shared by both 4032 editors: the instruction after LOAD's jsr LD15, the
    // tape read's return at the end of TAPE (TAPE_6), and the editor's IRQ entry (KEY) the tape routines put back in
    // CINV.
    private const ushort Basic4Continuation = 0xF418;
    private const ushort Basic4TapeReturn = 0xF92A;
    private const ushort Basic4EditorIrq = 0xE455;

    // The PET 2001 BASIC 2 KERNAL's equivalents of the addresses above, and its LD100 tail jump to TRD.
    private const ushort Basic2Boundary = 0xF3BF;
    private const ushort Basic2Continuation = 0xF3D9;
    private const ushort Basic2TapeReturn = 0xF8E5;
    private const ushort Basic2EditorIrq = 0xE62E;
    private const ushort ProgramStart = 0x0401;

    /// <summary>
    ///  The pulse at which the ROM has accepted the header, two into the block's 80-pulse tail: it stops the motor in
    ///  this pulse, or just as it ends (<see cref="HeaderStop"/>).
    /// </summary>
    internal const int HeaderEnd = 35_299;

    /// <summary>
    ///  The pulse after <see cref="HeaderEnd"/>, where the deck is when the ROM stops the motor just as that pulse
    ///  ends, as it does on either 4032's cassette 2.
    /// </summary>
    internal const int HeaderStop = HeaderEnd + 1;
    private const int TailRemaining = 78;
    private const int HeaderLeader = 0x6A00;
    private const int ProgramLeader = 0x1500;
    private const int SyncPulses = 9 * 20;
    private const int HeaderPulses = HeaderEnd + TailRemaining;

    private readonly PetMachine _machine;
    private readonly CommodoreDatasette _deck;
    private readonly CommodoreTape _tape;
    private readonly int _mount;
    private readonly long _version;
    private readonly byte[] _payload;
    private readonly byte _checksum;

    private PetTapeSkip(PetMachine machine, CommodoreDatasette deck, CommodoreTape tape, ReadOnlySpan<byte> payload)
    {
        _machine = machine;
        _deck = deck;
        _tape = tape;
        _mount = deck.MountGeneration;
        _version = tape.Version;
        _payload = payload.ToArray();
        foreach (byte value in payload) { _checksum ^= value; }
        EarliestCycle = machine.Processor.CycleCount;
        for (int i = 0; i < HeaderEnd; i++) { EarliestCycle += (ulong)tape.Pulses[i]; }
    }

    /// <inheritdoc/>
    ushort ITapeSkip.Boundary => Entry;

    /// <summary>
    ///  Gets the earliest cycle the deck could finish the header, even if its motor never stopped, counted from a
    ///  transfer prepared at the tape's start, as a project boot prepares it; one prepared mid-header gets a later
    ///  bound.
    /// </summary>
    public ulong EarliestCycle { get; }

    /// <summary>
    ///  Gets whether the transfer can no longer run: its tape changed or the deck moved past the header.
    /// </summary>
    public bool Expired =>
        !ReferenceEquals(_deck.Tape, _tape)
            || _deck.MountGeneration != _mount
            || _tape.Version != _version
            || _deck.Position > HeaderStop;

    /// <summary>
    ///  Gets whether the prepared tape and the deck it is in are unchanged since it was verified.
    /// </summary>
    /// <param name="deck">The Datasette to compare.</param>
    /// <returns>Whether the verification still describes the deck's tape.</returns>
    internal bool Describes(CommodoreDatasette deck) =>
        ReferenceEquals(deck, _deck)
            && ReferenceEquals(deck.Tape, _tape)
            && deck.MountGeneration == _mount
            && _tape.Version == _version
            && !_tape.IsDirty;

    /// <summary>
    ///  Gets the Datasette whose transfer was prepared.
    /// </summary>
    internal CommodoreDatasette Drive => _deck;

    /// <summary>
    ///  Gets the verified entry for this model's cassette data read.
    /// </summary>
    internal ushort Entry => BoundaryFor(_machine.Model);

    /// <summary>
    ///  Gets the entry address for a supported model.
    /// </summary>
    /// <param name="model">The PET model.</param>
    /// <returns>The entry, or zero for an unsupported model.</returns>
    internal static ushort BoundaryFor(PetModel model) => model switch
    {
        PetModel.Pet4032 or PetModel.Pet4032Business => Boundary,
        PetModel.Pet2001Basic2 => Basic2Boundary,
        _ => 0
    };

    /// <summary>
    ///  Verifies the ROMs and both copies of the mounted tape before boot runs it.
    /// </summary>
    /// <param name="target">The fresh project machine.</param>
    /// <param name="name">The tape's expected program name.</param>
    /// <param name="prg">The expected PRG, including its load address.</param>
    /// <returns>A prepared transfer if supported, otherwise null.</returns>
    internal static PetTapeSkip? Prepare(PetDebugTarget target, string name, byte[] prg)
    {
        return Prepare(target.Machine, target.Machine.Bus.Cassette1, name, prg);
    }

    /// <summary>
    ///  Verifies a mounted canonical tape without relying on a project or its original program file.
    /// </summary>
    /// <param name="machine">The machine with the tape.</param>
    /// <returns>A prepared transfer if supported, otherwise null.</returns>
    internal static PetTapeSkip? Prepare(PetMachine machine)
    {
        CommodoreDatasette? deck = machine.Bus.Ram[0xD4] switch
        {
            1 => machine.Bus.Cassette1,
            2 => machine.Bus.Cassette2,
            _ => null
        };

        return deck is null ? null : Prepare(machine, deck);
    }

    /// <summary>
    ///  Verifies the canonical tape mounted in one Datasette without relying on a project or its program file.
    /// </summary>
    /// <param name="machine">The machine with the tape.</param>
    /// <param name="deck">The Datasette holding the tape.</param>
    /// <returns>A prepared transfer if supported, otherwise null.</returns>
    internal static PetTapeSkip? Prepare(PetMachine machine, CommodoreDatasette deck) =>
        Prepare(machine, deck, otherDevices: true);

    /// <summary>
    ///  Verifies the ROMs and the canonical tape in one Datasette.
    /// </summary>
    /// <param name="machine">The machine with the tape.</param>
    /// <param name="deck">The Datasette holding the tape.</param>
    /// <param name="otherDevices">
    ///  Whether a disk unit or a tape in the other Datasette also refuses it now, rather than at its boundary.
    /// </param>
    /// <returns>A prepared transfer if supported, otherwise null.</returns>
    internal static PetTapeSkip? Prepare(PetMachine machine, CommodoreDatasette deck, bool otherDevices) =>
        BoundaryFor(machine.Model) != 0 && deck.Tape is { } tape && CanonicalProgram(tape, out string name, out byte[] prg)
            ? Prepare(machine, deck, name, prg, otherDevices)
            : null;

    private static PetTapeSkip? Prepare(
        PetMachine machine, CommodoreDatasette deck, string name, byte[] prg, bool otherDevices = true)
    {
        CommodoreDatasette other = ReferenceEquals(deck, machine.Bus.Cassette1) ? machine.Bus.Cassette2 : machine.Bus.Cassette1;
        if ((otherDevices && (machine.Disks.Count != 0 || other.Tape is not null))
            || deck.Tape is not { IsDirty: false } tape
            || prg.Length < 3
            || Word(prg, 0) != ProgramStart
            || ProgramStart + prg.Length - 2 > machine.Bus.Ram.Length
            || !SupportedRom(machine)
            || !tape.Pulses.SequenceEqual(CommodoreTapeBuilder.FromPrg(name, prg).Pulses))
        {
            return null;
        }

        return new(machine, deck, tape, prg.AsSpan(2));
    }

    /// <summary>
    ///  Completes the transfer only at the verified CALL and device boundary.
    /// </summary>
    /// <returns>Whether the transfer ran.</returns>
    public bool TryComplete()
    {
        PetBus bus = _machine.Bus;
        Processor<PetBus> cpu = _machine.Processor;
        bool first = ReferenceEquals(_deck, bus.Cassette1);
        CommodoreDatasette other = first ? bus.Cassette2 : bus.Cassette1;
        if (!cpu.IsInstructionBoundary
            || cpu.Status != ProcessorExecutionStatus.Running
            || bus.InterruptRequested
            || cpu.Signals != ProcessorSignals.None
            || cpu.HasLatchedInterrupt
            || _machine.Disks.Count != 0
            || other.Tape is not null
            || !ReferenceEquals(_deck.Tape, _tape)
            || _deck.MountGeneration != _mount
            || _tape.Version != _version
            || _tape.IsDirty
            || _deck.Position is not (HeaderEnd or HeaderStop)
            || other.Motor
            || _machine.Keyboard.IsTyping
            || _machine.Keyboard.AnyPressed)
        {
            return false;
        }

        ProcessorRegisters registers = cpu.Registers;
        Span<byte> ram = bus.Ram;
        int end = ProgramStart + _payload.Length;
        bool basic2 = _machine.Model == PetModel.Pet2001Basic2;
        ushort continuation = basic2 ? Basic2Continuation : Basic4Continuation;
        ushort tapeReturn = basic2 ? Basic2TapeReturn : Basic4TapeReturn;
        ushort editorIrq = basic2 ? Basic2EditorIrq : Basic4EditorIrq;
        int header = first ? 0x27A : 0x33A;
        if (registers.ProgramCounter != Entry
            || registers.StackPointer > 0xFD
            || Word(ram, 0x101 + registers.StackPointer) != continuation - 1
            || (registers.Status & (StatusRegister.IRQBDisable | StatusRegister.DecimalMode)) != 0
            || Word(ram, 0x90) != editorIrq
            || ram[0x78] != 2
            || ram[0x96] != 0
            || ram[0x9B] != 0xFF
            || ram[0x9D] != 0
            || ram[0xD1] > 16
            || ram[0xD4] != (first ? 1 : 2)
            || ram[header] != 1
            || Word(ram, header + 1) != ProgramStart
            || Word(ram, header + 3) != end
            || Word(ram, 0xFB) != ProgramStart
            || Word(ram, 0xC7) != ProgramStart
            || Word(ram, 0xC9) != end
            || (bus.Pia1.ControlA & 1) != 0
            || (first && (bus.Pia1.ControlA & 0x80) != 0)
            || (bus.Pia1.ControlB & 1) == 0
            || (bus.Via.Peek(14) & 0x7F) != 0
            || (!first && (bus.Via.Peek(13) & 0x10) != 0)
            || !SkipDeck())
        {
            return false;
        }

        _payload.CopyTo(ram[ProgramStart..]);
        BinaryPrimitives.WriteUInt16LittleEndian(ram[0xC7..], (ushort)end); // SAL after the final checksum scan
        ram[0xC3] = ram[0xDD] = ram[0xDF] = _checksum;
        ram[0xD9] = (byte)((BitOperations.PopCount(_checksum) & 1) == 0 ? 1 : 0);
        registers.Accumulator = (byte)(editorIrq >> 8);
        registers.X = registers.Y = 0;
        registers.Status = (registers.Status & ~StatusRegister.Negative) | StatusRegister.Zero | StatusRegister.Carry;
        registers.ProgramCounter = tapeReturn;
        cpu.Registers = registers;
        return true;
    }

    // Moves the deck from the header's tail to the data block's, to the pulse where the ROM's own read stops it: in the
    // phase the header's stop left it, or, from the moment HeaderEnd ended, at that pulse's last cycle, where the read
    // line is high as at the ROM's own stop. The tests compare the pulse and the read line, not the phase.
    private bool SkipDeck() => _deck.Position == HeaderEnd
        ? _deck.TrySkipTo(_tape.Pulses.Count - TailRemaining)
        : _deck.TrySkipToEndOf(_tape.Pulses.Count - TailRemaining);

    private static bool CanonicalProgram(CommodoreTape tape, out string name, out byte[] prg)
    {
        name = "";
        prg = [];
        IReadOnlyList<int> pulses = tape.Pulses;
        Span<byte> header = stackalloc byte[21];
        for (int i = 0; i < header.Length; i++)
        {
            if (!ReadByte(pulses, HeaderLeader + SyncPulses + (i * 20), out header[i])) { return false; }
        }

        int start = Word(header, 1);
        int end = Word(header, 3);
        if (header[0] != 1 || start != ProgramStart || end <= start || end > 0x8000) { return false; }
        for (int i = 5; i < header.Length; i++)
        {
            if (header[i] >= 0x80) { return false; }
        }

        name = Encoding.ASCII.GetString(header[5..]);
        prg = new byte[end - start + 2];
        BinaryPrimitives.WriteUInt16LittleEndian(prg, (ushort)start);
        int data = HeaderPulses + ProgramLeader + SyncPulses;
        for (int i = 2; i < prg.Length; i++)
        {
            if (!ReadByte(pulses, data + ((i - 2) * 20), out prg[i])) { return false; }
        }

        return true;
    }

    private static bool ReadByte(IReadOnlyList<int> pulses, int start, out byte value)
    {
        value = 0;
        if (start + 20 > pulses.Count
            || pulses[start] != CommodoreTapeBuilder.Long
            || pulses[start + 1] != CommodoreTapeBuilder.Medium)
        {
            return false;
        }

        for (int bit = 0; bit < 8; bit++)
        {
            int first = pulses[start + 2 + (bit * 2)];
            int second = pulses[start + 3 + (bit * 2)];
            if (first == CommodoreTapeBuilder.Medium && second == CommodoreTapeBuilder.Short)
            {
                value |= (byte)(1 << bit);
            }
            else if (first != CommodoreTapeBuilder.Short || second != CommodoreTapeBuilder.Medium)
            {
                return false;
            }
        }

        return true;
    }

    private static ushort Word(ReadOnlySpan<byte> bytes, int start) => BinaryPrimitives.ReadUInt16LittleEndian(bytes[start..]);

    private static bool SupportedRom(PetMachine machine)
    {
        if (machine.Model == PetModel.Pet4032)
        {
            return RomMatches(machine.Bus, 0xB000, 0x3800, "F954EB647B6CE1DA88AD431C26F09D1360A71EA1E3E1776A4769EDD9580597C9")
                && RomMatches(machine.Bus, 0xF000, 0x1000, "7CF8678B748BDA1FFEDEE69EA54888FEB3F5EC66DCA8143375CBDF8C3DE4D573");
        }

        if (machine.Model == PetModel.Pet4032Business)
        {
            return RomMatches(machine.Bus, 0xB000, 0x3000, "71BB94523F666FC10A2DA1B15790620D07EF0ED9696A37922CBEA28D8F468025")
                && RomMatches(machine.Bus, 0xE000, 0x800, "D3B7B8FD3405055DF62B265E01141464532FD0500B907BB9B9164740B2210BAC")
                && RomMatches(machine.Bus, 0xF000, 0x1000, "7CF8678B748BDA1FFEDEE69EA54888FEB3F5EC66DCA8143375CBDF8C3DE4D573");
        }

        return machine.Model == PetModel.Pet2001Basic2
            && RomMatches(machine.Bus, 0xC000, 0x2000, "5B426B5C50350E5D50C4308A81288BB34F310D7384BCC43C66A0E18716A4CDBE")
            && RomMatches(machine.Bus, 0xE000, 0x800, "5338B1DFFEBD695F6110C9995E16F7536BB63A909C2A0062B4789DE46904ADE9")
            && RomMatches(machine.Bus, 0xF000, 0x1000, "056D5E84A6E4F2B5B40A4109F49515C2496A4BF99139A9F59ABE486DED5CD03D");
    }

    private static bool RomMatches(PetBus bus, int start, int count, string sha256)
    {
        byte[] bytes = new byte[count];
        for (int i = 0; i < count; i++) { bytes[i] = bus.Peek((ushort)(start + i)); }
        return Convert.ToHexString(SHA256.HashData(bytes)) == sha256;
    }
}
