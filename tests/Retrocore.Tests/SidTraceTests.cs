// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The SID's voice 3 against traces of perfect6581, a simulation of the 6581's netlist: each trace's writes, idle
///  cycles and reads are run on the chip as the 64 runs it, each access then a cycle, and every read must give the
///  netlist's value. The netlist has no delays, so its waveforms read as the 8580's, not a real 6581's, whose triangle
///  and sawtooth OSC3 shows a cycle earlier; <see cref="IsAsTheNetlist"/> allows for two more of its differences from
///  the chips. <c>SidTraces/README.md</c> says how the traces were made.
/// </summary>
[TestClass]
public class SidTraceTests
{
    // The traces made; a trace lost from the folder or not copied fails the count, not just shrinks the tests.
    private static readonly string[] s_names =
    [
        "Attack", "Decay", "EnvelopeBug", "GatePhases", "GateToggles", "Noise", "Pulse", "Ring", "Sawtooth", "Triangle"
    ];

    /// <summary>
    ///  Every trace made is there.
    /// </summary>
    [TestMethod]
    public void TheTracesAreAllThere() =>
        Traces.Select(name => (string)name[0]).Should().Equal(s_names);

    /// <summary>
    ///  Gets the traces' names.
    /// </summary>
    public static IEnumerable<object[]> Traces => Directory
        .GetFiles(Path.Join(AppContext.BaseDirectory, "SidTraces"), "*.trace")
        .Select(path => new object[] { Path.GetFileNameWithoutExtension(path) })
        .OrderBy(name => (string)name[0], StringComparer.Ordinal);

    /// <summary>
    ///  Every read in the trace gives the netlist's value, cycle for cycle.
    /// </summary>
    /// <param name="name">The trace.</param>
    [TestMethod]
    [DynamicData(nameof(Traces))]
    public void ReadsMatchTheNetlist(string name) => Replay(name, new(SidModel.Mos8580, 1_000_000));

    /// <summary>
    ///  A chip that ran, every voice busy, then took a <see cref="Sid.Reset"/> replays the trace as a new one does.
    /// </summary>
    /// <param name="name">The trace.</param>
    [TestMethod]
    [DynamicData(nameof(Traces))]
    public void ReadsMatchTheNetlistAfterAReset(string name)
    {
        Sid sid = new(SidModel.Mos8580, 1_000_000);
        for (int register = 0; register < 25; register++)
        {
            sid.Write(register, (byte)((register * 0x35) + 0x47));
            sid.Tick();
        }

        for (int voice = 0; voice < 3; voice++)
        {
            sid.Write((7 * voice) + 4, 0xC1);
            sid.Tick();
        }

        for (int cycle = 0; cycle < 12_345; cycle++)
        {
            sid.Tick();
        }

        // Noise and gate on voice 3; the tick lands the write, which a reset would otherwise drop pending.
        sid.Write(0x12, 0x81);
        sid.Tick();
        Replay(name, sid);
    }

    private static void Replay(string name, Sid sid)
    {
        // The netlist's accumulator starts at 0: TEST clears it, and a reset leaves it.
        sid.Write(0x12, 8);
        sid.Tick();
        sid.Reset();

        string[] lines = File.ReadAllLines(Path.Join(AppContext.BaseDirectory, "SidTraces", name + ".trace"));
        int control = 0;
        bool differed = false;
        long cycle = 0;
        int reads = 0;
        for (int index = 0; index < lines.Length; index++)
        {
            string[] fields = lines[index].Split(' ', StringSplitOptions.RemoveEmptyEntries);
            if (fields.Length == 0 || fields[0] is "#" or "=")
            {
                continue;
            }

            switch (fields[0])
            {
                case "w":
                    int written = Hex(fields[1]);
                    control = written == 0x12 ? Hex(fields[2]) : control;
                    sid.Write(written, (byte)Hex(fields[2]));
                    sid.Tick();
                    cycle++;
                    break;
                case "s":
                    for (int count = int.Parse(fields[1], CultureInfo.InvariantCulture); count > 0; count--)
                    {
                        sid.Tick();
                        cycle++;
                    }

                    break;
                case "r":
                    int register = Hex(fields[1]);
                    List<byte> expected = Expected(lines, index + 1);
                    expected.Should().HaveCount(int.Parse(fields[2], CultureInfo.InvariantCulture), $"line {index + 1}");
                    for (int read = 0; read < expected.Count; read++)
                    {
                        byte value = sid.Read(register);
                        bool wasDifferent = differed;
                        differed = value != expected[read];
                        if (differed && (wasDifferent || register != 0x1B || !IsAsTheNetlist(control, expected[read], value)))
                        {
                            string where = $"{name} line {index + 1}, read {read} (cycle {cycle})";
                            Assert.Fail($"{where}: the netlist gives ${expected[read]:X2}, the model ${value:X2}.");
                        }

                        sid.Tick();
                        cycle++;
                        reads++;
                    }

                    break;
                default:
                    Assert.Fail($"{name} line {index + 1}: unknown command {fields[0]}.");
                    break;
            }
        }

        reads.Should().BeGreaterThan(0);
    }

    // Whether an OSC3 read that differs, alone, does so as the netlist does from real chips: its sawtooth's top bit
    // rises and falls a cycle before the others, and its pulse is low at the width itself, where VICE's oscsample1 has
    // it high.
    private static bool IsAsTheNetlist(int control, byte netlist, byte value) => (control & 0xF0) switch
    {
        0x20 => (netlist ^ value) == 0x80 && (value & 0x7F) == 0x7F,
        0x40 => netlist == 0 && value == 0xFF,
        _ => false
    };

    // The values of the "=" lines after a read, each VV or VV*N.
    private static List<byte> Expected(string[] lines, int start)
    {
        List<byte> values = [];
        for (int index = start; index < lines.Length && lines[index].StartsWith('='); index++)
        {
            foreach (string run in lines[index][1..].Split(' ', StringSplitOptions.RemoveEmptyEntries))
            {
                int star = run.IndexOf('*', StringComparison.Ordinal);
                byte value = (byte)Hex(star < 0 ? run : run[..star]);
                int count = star < 0 ? 1 : int.Parse(run[(star + 1)..], CultureInfo.InvariantCulture);
                values.AddRange(Enumerable.Repeat(value, count));
            }
        }

        return values;
    }

    private static int Hex(string text)
    {
        int value = int.Parse(text, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
        value.Should().BeInRange(0, 0xFF, $"{text} is a byte");
        return value;
    }
}
