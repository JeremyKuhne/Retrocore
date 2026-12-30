// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.M6502;

namespace Retrocore.Machines.Lisa;

/// <content>Sleeping through the loop in which the program waits for a command.</content>
public sealed partial class LisaFloppyController
{
    // The loop adds one to a byte, takes one from the low byte of a counter, and looks at the command byte, all in page
    // zero. A turn takes longer when the counter's byte comes to 0, and the 68000's command ends the loop. So what
    // whole turns leave behind is known without running them. The board says up to which clock a sleeping controller is
    // looked at.
    //
    // INC zp, DEC zp, BNE, LDA zp and BPL back, the branches both taken and within a page.
    private const uint LoopCycles = 19;

    // The loop's addresses, or -1 for its start if the ROM has none.
    private readonly int _loopStart;
    private readonly int _loopUp;
    private readonly int _loopDown;
    private readonly int _loopCommand;

    // Whether the last step left the disk state machine as it was, with nothing coming from the drive.
    private bool _isStateSettled;

    // The cycle in which the loop was last seen to start.
    private ulong _loopCycle;

    // The turns to sleep through, 0 when awake, and the clock of the first cycle after them.
    private uint _turns;
    private ulong _wakeClock;
    private int _mount;
    private bool _sense;

    /// <summary>
    ///  Gets whether the controller is asleep in its loop.
    /// </summary>
    internal bool IsAsleep => _turns != 0;

    /// <summary>
    ///  Gets whether the drive has changed under a sleeping controller.
    /// </summary>
    internal bool IsDisturbed => IsAsleep
        && (Drive.MountGeneration != _mount || Drive.Sense != _sense);

    /// <summary>
    ///  Gets or sets whether the controller may sleep, which a test turns off to compare.
    /// </summary>
    internal bool IdleSleepEnabled { get; set; } = true;

    /// <summary>
    ///  Goes to sleep if the program has just gone round its loop and nothing but the 68000 or the drive could change
    ///  the next turns. Whoever calls this must also call <see cref="CatchUp"/> before a look or a change from outside.
    /// </summary>
    internal void TrySleep()
    {
        if (!_isStateSettled
            || !IdleSleepEnabled
            || !Processor.IsInstructionBoundary
            || Processor.Registers.ProgramCounter != _loopStart)
        {
            return;
        }

        ulong cycles = Processor.CycleCount;
        bool isRepeat = cycles - _loopCycle == LoopCycles;
        _loopCycle = cycles;
        if (!isRepeat) { return; }

        // The turn that makes the counter's byte 0 goes on to its high byte, and isn't slept through.
        uint turns = (uint)(byte)(_ram[_loopDown] - 1);
        if (turns == 0) { return; }
        ProcessorRegisters registers = Processor.Registers;
        if ((_ram[_loopCommand] & 0x80) != 0 || registers.Accumulator != _ram[_loopCommand]) { return; }
        _turns = turns;
        _wakeClock = SyncNextCycleClock(cycles + (turns * LoopCycles));
        _mount = Drive.MountGeneration;
        _sense = Drive.Sense;
    }

    /// <summary>
    ///  Runs a sleeping controller up to a clock, and wakes it.
    /// </summary>
    /// <param name="clock">The 68000 clock, whose cycle has run.</param>
    internal void CatchUp(ulong clock)
    {
        if (IsAsleep) { Wake((clock * ClocksPerCycleDenominator / ClocksPerCycleNumerator) - Processor.CycleCount); }
    }

    private void Wake(ulong cycles)
    {
        byte turns = (byte)(cycles / LoopCycles);
        _turns = 0;
        _ram[_loopUp] += turns;
        _ram[_loopDown] -= turns;
        Processor.SkipCycles(turns * (ulong)LoopCycles);

        // The rest of a turn reaches neither the latches nor the drive, so only the processor runs.
        for (ulong rest = cycles % LoopCycles; rest != 0; rest--) { Processor.StepCycle(); }
    }

    private static int FindLoop(ReadOnlySpan<byte> rom)
    {
        for (int start = 0; start <= RomSize - 14; start++)
        {
            // Where BNE goes, and BPL's way back from there.
            if (rom[start] != 0xE6 || rom[start + 2] != 0xC6 || rom[start + 4] != 0xD0) { continue; }
            int look = start + 6 + (sbyte)rom[start + 5];
            if (look < start + 6 || look + 4 > RomSize || (look + 4) >> 8 != start >> 8) { continue; }
            if (rom[look] == 0xA5
                && rom[look + 2] == 0x10
                && look + 4 + (sbyte)rom[look + 3] == start
                && rom[start + 1] != rom[start + 3]
                && rom[look + 1] != rom[start + 1]
                && rom[look + 1] != rom[start + 3])
            {
                return start;
            }
        }

        return -1;
    }
}
