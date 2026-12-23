// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;

namespace Retrocore.Hosting;

internal sealed partial class AltoDebugTarget
{
    /// <summary>
    ///  How long the operating system has to start a launch's program, in the machine's seconds. A disk boot, the
    ///  Executive and a small program take about 10.
    /// </summary>
    internal const int SecondsToStart = 60;

    /// <summary>
    ///  Puts a pack built for a launch in drive 0.
    /// </summary>
    /// <param name="image">The pack's image.</param>
    /// <param name="label">What the drive says is in it: the pack is from no file.</param>
    /// <returns>The pack.</returns>
    internal DiabloPack InsertProgram(byte[] image, string label)
    {
        DiabloDrive drive = _machine.Disk.Drives[0];
        (DiabloPack pack, DiabloPackCodec codec) = DiabloPackCodec.Load(image);
        MediaActions.KeepReplaced(drive, "the program's pack took its place");
        drive.Insert(pack, label, codec.Format);
        return pack;
    }

    /// <summary>
    ///  Presses the boot button and runs the machine until it is at the program that drive 0's pack starts.
    /// </summary>
    /// <param name="entry">The address of the program's first instruction.</param>
    /// <param name="inMemory">Whether the program is in memory, as other programs run at the same addresses.</param>
    /// <param name="poll">Runs now and then on the way, and throws to stop.</param>
    /// <exception cref="InvalidOperationException">
    ///  The program didn't start in <see cref="SecondsToStart"/> seconds.
    /// </exception>
    internal void StartProgram(uint entry, Func<bool> inMemory, Action poll)
    {
        _machine.Boot();
        Mesa?.Forget();
        _calls.Reset();
        Stepper = new(_machine, _calls, Mesa);
        long end = (long)SecondsToStart * AltoMachine.CyclesPerSecond;
        for (long cycle = 0; cycle < end; cycle++)
        {
            if (IsInstructionBoundary && ProgramCounter == entry && inMemory()) { return; }
            if (cycle % (AltoMachine.CyclesPerSecond / 10) == 0) { poll(); }
            StepCycle();
        }

        throw new InvalidOperationException($"The Alto didn't start the program in {SecondsToStart} seconds.");
    }
}
