// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The SID's voice 3 against traces of perfect6581, a simulation of the 6581's netlist: each trace's writes, idle
///  cycles and reads are run on the chip as the 64 runs it, each access then a cycle, and every read must give the
///  netlist's value. <c>SidTraces/README.md</c> says how the traces were made.
/// </summary>
[TestClass]
public class SidTraceTests
{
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
    public void ReadsMatchTheNetlist(string name)
    {
        string[] lines = File.ReadAllLines(Path.Join(AppContext.BaseDirectory, "SidTraces", name + ".trace"));
        Sid sid = new(SidModel.Mos6581, 1_000_000);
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
                    sid.Write(Hex(fields[1]), (byte)Hex(fields[2]));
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
                        if (value != expected[read])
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

    private static int Hex(string text) => int.Parse(text, NumberStyles.HexNumber, CultureInfo.InvariantCulture);
}
