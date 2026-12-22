// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;
using Retrocore.Machines.Chips;

namespace Retrocore.Machines.Atari;

/// <summary>
///  Tells when a drive's firmware is going around its idle loop with nothing left to change, so that the drive can stop
///  running it until something does, and says how to catch up.
/// </summary>
/// <remarks>
///  <para>
///   An idle <see cref="Atari810"/> or <see cref="Atari1050"/> polls the bus for a command, some tens of cycles at a
///   time, for as long as the computer is on. The loop is found by watching rather than by address, so any firmware's
///   will do: the drive takes a mark at an instruction, and when the 6507 comes back to it with the same registers and
///   RAM, having written to neither chip, and the chips are in the same state, then every turn after that one is the
///   same, as long as the drive's inputs are.
///  </para>
///  <para>
///   The drive then only counts its cycles. To catch up it adds the whole turns to the chips' clocks and runs what is
///   left of the last one, which leaves it exactly where running every cycle would have. Its caller must do so before a
///   changed input reaches the firmware and before anything looks at the drive's state.
///  </para>
/// </remarks>
internal sealed class AtariDriveIdleLoop
{
    // A mark the 6507 hasn't come back to in this many cycles is on something it did once, so another is taken.
    private const int LongestLoop = 4096;

    // The 6532's address for its interrupt flags.
    private const int InterruptFlags = 0x05;

    private readonly Riot6532 _riot;
    private readonly WesternDigitalFloppyDiskController _fdc;
    private readonly byte[] _ram;
    private readonly byte[] _markedRam = new byte[128];
    private readonly byte[] _markedRiotRam = new byte[128];
    private bool _marked;
    private ulong _markedCycle;
    private ProcessorRegisters _markedRegisters;
    private uint _markedOutputs;
    private byte _markedFlags;
    private byte _markedStatus;
    private bool _markedInterrupt;
    private bool _markedRequest;
    private int _markedInputs;
    private ulong _markedBoundaries;
    private uint _length;
    private uint _instructions;
    private ulong _slept;

    /// <summary>
    ///  Creates the watcher for a drive.
    /// </summary>
    /// <param name="riot">The drive's 6532.</param>
    /// <param name="fdc">The drive's disk controller.</param>
    /// <param name="ram">The drive's 128 bytes of 6810 RAM.</param>
    internal AtariDriveIdleLoop(Riot6532 riot, WesternDigitalFloppyDiskController fdc, byte[] ram)
    {
        _riot = riot;
        _fdc = fdc;
        _ram = ram;
    }

    /// <summary>
    ///  Gets whether the drive only counts its cycles.
    /// </summary>
    internal bool IsAsleep { get; private set; }

    /// <summary>
    ///  Sleeps through a cycle, if the drive is asleep and its inputs are the ones it went to sleep with.
    /// </summary>
    /// <param name="inputs">The drive's inputs.</param>
    /// <returns>Whether the cycle was slept through; if not, and it's asleep, the drive must catch up.</returns>
    internal bool Sleeps(int inputs)
    {
        if (!IsAsleep || inputs != _markedInputs) { return false; }
        _slept++;
        return true;
    }

    /// <summary>
    ///  Drops the mark: something has happened that the loop may not do again.
    /// </summary>
    internal void Forget() => _marked = false;

    /// <summary>
    ///  Looks at the drive between two instructions, while its motor is off and nothing outside the firmware is timing
    ///  anything.
    /// </summary>
    /// <param name="registers">The 6507's registers.</param>
    /// <param name="cycle">The cycles it has run.</param>
    /// <param name="boundaries">The instructions it has ended.</param>
    /// <param name="inputs">The drive's inputs, as the firmware last saw them.</param>
    internal void Watch(in ProcessorRegisters registers, ulong cycle, ulong boundaries, int inputs)
    {
        if (_marked && cycle - _markedCycle <= LongestLoop && inputs == _markedInputs)
        {
            if (registers.ProgramCounter == _markedRegisters.ProgramCounter && IsAsMarked(registers))
            {
                _marked = false;
                _length = (uint)(cycle - _markedCycle);
                _instructions = (uint)(boundaries - _markedBoundaries);
                _slept = 0;
                IsAsleep = true;
            }

            return;
        }

        // The timer changes what the firmware and the controller see when it runs out, and not after that.
        // Nor may an edge of the controller's request, which both drives wire to PA7, be still to reach the 6532.
        bool settled = _fdc.DataRequest == ((_riot.PortAInput & 0x80) != 0);
        _marked = settled && !_riot.TimerCounting && !_fdc.IsBusy;
        if (!_marked) { return; }
        _markedCycle = cycle;
        _markedBoundaries = boundaries;
        _markedRegisters = registers;
        _markedInputs = inputs;
        _markedOutputs = _riot.OutputVersion;
        _markedFlags = _riot.Peek(InterruptFlags);
        _markedStatus = _fdc.Peek(0);
        _markedInterrupt = _fdc.InterruptRequest;
        _markedRequest = _fdc.DataRequest;
        _ram.CopyTo(_markedRam, 0);
        _riot.Ram.CopyTo(_markedRiotRam);
    }

    /// <summary>
    ///  Wakes the drive, moving its chips on by the whole turns of the loop it slept through.
    /// </summary>
    /// <returns>
    ///  The whole turns' cycles and instructions, to add to the 6507's counts, and the cycles of the last turn, which the
    ///  drive must then run.
    /// </returns>
    internal (ulong Cycles, ulong Instructions, uint Part) Wake()
    {
        IsAsleep = false;
        uint part = (uint)(_slept % _length);
        ulong whole = _slept - part;
        _riot.Advance((long)whole);
        _fdc.Advance((long)whole);
        return (whole, whole / _length * _instructions, part);
    }

    private bool IsAsMarked(in ProcessorRegisters registers) =>
        registers.Accumulator == _markedRegisters.Accumulator
            && registers.X == _markedRegisters.X
            && registers.Y == _markedRegisters.Y
            && registers.StackPointer == _markedRegisters.StackPointer
            && registers.Status == _markedRegisters.Status
            && _riot.OutputVersion == _markedOutputs
            && _riot.Peek(InterruptFlags) == _markedFlags
            && !_fdc.IsBusy
            && _fdc.Peek(0) == _markedStatus
            && _fdc.InterruptRequest == _markedInterrupt
            && _fdc.DataRequest == _markedRequest
            && _ram.AsSpan().SequenceEqual(_markedRam)
            && _riot.Ram.SequenceEqual(_markedRiotRam);
}
