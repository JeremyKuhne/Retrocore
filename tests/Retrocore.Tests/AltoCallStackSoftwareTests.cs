// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The Alto's call stack through Xerox's own BCPL programs, against the frames they keep in memory (<i>Alto Operating
///  System Reference Manual</i>, section 4.8).
/// </summary>
/// <remarks>
///  <para>
///   The packs aren't in the repository: <c>RETROCORE_ALTO_MEDIA</c> names the folder that has them, and without it the
///   tests are inconclusive.
///  </para>
/// </remarks>
[TestClass]
public class AltoCallStackSoftwareTests
{
    private const int BootCycles = 60_000_000;
    private const int ProgramCycles = 40_000_000;

    // JSR @366, through the runtime's vector for a procedure's return.
    private const ushort Return = 0x0CF6;

    /// <summary>
    ///  Each procedure that returns was called, by the stack, from where its caller's frame in memory says, and that
    ///  call is the innermost and is off the stack as the caller goes on.
    /// </summary>
    /// <param name="pack">The disk.</param>
    /// <param name="command">What starts the program.</param>
    [TestMethod]
    [Timeout(300000)]
    [DataRow("nonprog.dsk", "Bravo")]
    [DataRow("games.dsk", "Pinball")]
    public void FollowsReturns(string pack, string command)
    {
        AltoMachine alto = new();
        byte[] image = File.ReadAllBytes(AltoDiskTests.MediaFile(pack));
        alto.Disk.Drives[0].Insert(DiabloPack.FromImage(image), pack, DiabloPackCodec.Name);
        AltoDebugTarget target = new(alto);
        alto.Boot();
        int returns = 0;
        int deepest = 0;
        SortedSet<string> strays = [];
        SortedSet<int> gotos = [];
        (int Return, int Caller)? pending = null;
        bool was = false;
        bool booted = false;

        // The operating system makes its first frame itself, so the returns count from the Executive on.
        Run(BootCycles);
        booted = true;
        foreach (char character in $"{command}\r")
        {
            alto.Keyboard.Type(character).Should().BeTrue();
            while (alto.Keyboard.Pending != 0) { Step(); }
            Run(AltoKeyboard.TypingCycles);
        }

        Run(ProgramCycles);
        strays.Should().BeEmpty();
        gotos.Should().HaveCountLessThan(4);
        returns.Should().BeGreaterThan(10_000);
        deepest.Should().BeGreaterThan(10);

        void Run(ulong cycles)
        {
            for (ulong end = alto.Engine.Cycles + cycles; alto.Engine.Cycles < end;) { Step(); }
        }

        void Step()
        {
            target.StepCycle();
            bool at = target.IsInstructionBoundary;
            if (at && !was && booted) { Check((int)target.ProgramCounter / 2, alto.Engine.R[1]); }
            was = at;
        }

        void Check(int place, ushort frame)
        {
            Span<ushort> memory = alto.Memory.Bank(0);
            if (pending is { } last && frame == last.Caller && place >= last.Return && place <= last.Return + 4)
            {
                returns++;
                pending = null;
                if (Calls(last.Return, last.Caller) != 0) { strays.Add($"{last.Return:X4} still there"); }
            }

            if (memory[place] != Return) { return; }
            int caller = memory[frame];
            int back = memory[(ushort)(caller + 1)];
            pending = (back, caller);
            if (Calls(back, caller) != 1) { strays.Add($"{place:X4} to {back:X4} not called"); }
            // A goto through a variable is an indirect call that never comes back, made by this procedure.
            DebugFrame within = target.CallStack.Frames(target.Frame).ElementAtOrDefault(1);
            int from = (int)within.ProgramCounter / 2;
            if (from != back - 1)
            {
                bool indirect = memory[from] >> 8 is 0x69 or 0x0E;
                if (indirect && within[3] == frame) { gotos.Add(from); }
                else { strays.Add($"{place:X4} to {back:X4} within {from:X4}"); }
            }

            deepest = Math.Max(deepest, target.CallStack.Depth());
        }

        // The tracked calls that return to a place with a caller's frame in AC2.
        int Calls(int back, int caller) => target.CallStack.Frames(target.Frame)
            .Skip(1)
            .Count(call => call.ProgramCounter / 2 == back - 1 && call[3] == caller);
    }
}
