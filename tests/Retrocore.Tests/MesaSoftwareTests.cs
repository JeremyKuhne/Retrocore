// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Hosting;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Mesa's thread in the debugger, followed through Xerox's own Mesa programs.
/// </summary>
/// <remarks>
///  <para>
///   The packs aren't in the repository: <c>RETROCORE_ALTO_MEDIA</c> names the folder that has them, and without it the
///   tests are inconclusive.
///  </para>
/// </remarks>
[TestClass]
public class MesaSoftwareTests
{
    private const int BootCycles = 60_000_000;
    private const ulong LongestStart = 300_000_000;
    private const int Codes = 400_000;

    /// <summary>
    ///  Each byte code is followed by the one that <see cref="MesaByteCodes"/> says, unless it goes somewhere else by
    ///  what it does, and each procedure returns to where its caller's frame says.
    /// </summary>
    /// <param name="pack">The disk.</param>
    /// <param name="command">What starts the program.</param>
    /// <param name="hostAddress">The Ethernet host, or 0 for an Alto without the board.</param>
    /// <param name="controlStore">Where Mesa's microcode is: in ROM1, or in either kind of control RAM.</param>
    [TestMethod]
    [Timeout(300000)]
    [DataRow("nonprog.dsk", "Laurel", 0, AltoControlStoreConfiguration.TwoKRom)]
    [DataRow("nonprog.dsk", "Laurel", 0, AltoControlStoreConfiguration.OneKRam)]
    [DataRow("nonprog.dsk", "Laurel", 0, AltoControlStoreConfiguration.ThreeKRam)]
    [DataRow("allgames.dsk", "Chess", 1, AltoControlStoreConfiguration.TwoKRom)]
    public void Follows(string pack, string command, int hostAddress, AltoControlStoreConfiguration controlStore)
    {
        AltoMachine alto = new(hostAddress: hostAddress == 0 ? null : hostAddress, controlStore: controlStore);
        byte[] image = File.ReadAllBytes(AltoDiskTests.MediaFile(pack));
        alto.Disk.Drives[0].Insert(DiabloPack.FromImage(image), pack, DiabloPackCodec.Name);
        alto.Boot();
        AltoDisplayTests.RunFor(alto, BootCycles);
        foreach (char character in $"{command}\r")
        {
            alto.Keyboard.Type(character).Should().BeTrue();
            while (alto.Keyboard.Pending != 0) { alto.Step(); }
            AltoDisplayTests.RunFor(alto, AltoKeyboard.TypingCycles);
        }

        AltoDebugTarget target = new(alto);
        MesaDebugProcessor mesa = target.Mesa;
        ulong last = alto.Engine.Cycles + LongestStart;
        SortedSet<string> strays = [];
        SortedSet<string> unnamed = [];
        int returns = 0;
        int calls = 0;
        DebugFrame before = default;
        MesaInstruction code = default;
        uint? returnsTo = null;
        for (int count = 0; count < Codes;)
        {
            if (!mesa.StepCycle())
            {
                alto.Engine.Cycles.Should().BeLessThan(last, $"{command} runs {Codes} byte codes; it has run {count}");
                continue;
            }

            DebugFrame now = mesa.Frame;
            if (count++ != 0)
            {
                string name = MesaByteCodes.Name(mesa.Peek(before.ProgramCounter)) ?? "";
                bool sameFrame = MesaDebugProcessor.LocalFrame(before) == MesaDebugProcessor.LocalFrame(now);
                if (returnsTo is { } place)
                {
                    returns++;
                    if (now.ProgramCounter != place)
                    {
                        strays.Add($"{Text(before)} -> {now.ProgramCounter:X5}, not {place:X5}");
                    }
                }
                else if (!sameFrame)
                {
                    calls += mesa.CallerOf(MesaDebugProcessor.LocalFrame(now)) == MesaDebugProcessor.LocalFrame(before) ? 1 : 0;
                }
                else if (now.ProgramCounter != code.Next
                    && now.ProgramCounter != code.Target
                    && !Leaves(name)
                    && !Padded(now))
                {
                    strays.Add($"{Text(before)} -> {now.ProgramCounter:X5}");
                }
            }

            byte value = mesa.Peek(now.ProgramCounter);
            if (MesaByteCodes.Name(value) is null)
            {
                unnamed.Add($"{Convert.ToString(value, 8)}B at {now.ProgramCounter:X5}");
            }

            before = now;
            code = Decode(now.ProgramCounter);
            returnsTo = code.Text == "RET" && mesa.CallerOf(MesaDebugProcessor.LocalFrame(now)) is { } caller
                ? mesa.ResumeFrame(caller).ProgramCounter
                : null;
        }

        strays.Should().BeEmpty();
        unnamed.Should().BeEmpty();
        returns.Should().BeGreaterThan(1000);
        calls.Should().BeGreaterThan(1000);
        mesa.CallStack.Frames(mesa.Frame).Length.Should().BeGreaterThan(2);

        string Text(DebugFrame frame) => $"{frame.ProgramCounter:X5} {Decode(frame.ProgramCounter).Text}";

        MesaInstruction Decode(uint place) => MesaByteCodes.Decode(
            word => (ushort)(mesa.Peek((uint)word << 1) | (mesa.Peek(((uint)word << 1) + 1) << 8)),
            (int)place);

        // Whether the only thing between a code and the one that ran after it is a NOOP at an odd byte.
        bool Padded(in DebugFrame now) =>
            (code.Next & 1) == 1 && now.ProgramCounter == code.Next + 1 && mesa.Peek((uint)code.Next) == 0;

        // Codes that go on by a table or by a process's state.
        static bool Leaves(string name) => name is "JIW" or "LST" or "LSTF";
    }
}
