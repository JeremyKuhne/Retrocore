// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json;
using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The Alto engine against ContrAlto 2 run as an oracle: single cycles of the emulator task from the suite that the
///  plans repository's <c>RetroCore/tools/contralto-oracle</c> runner generates.
/// </summary>
/// <remarks>
///  <para>
///   The suite is <c>alto-emulator.json</c> in <c>RETROCORE_ALTO_ORACLE</c>, or in <c>alto-oracle</c> under the
///   external data folder; without it the test is inconclusive. Each test is a random emulator state and
///   microinstruction in RAM0, run for one cycle, and the state after.
///  </para>
/// </remarks>
[TestClass]
public class AltoContraltoOracleTests
{
    /// <summary>
    ///  Every single-cycle test ends in the state ContrAlto 2 ends in.
    /// </summary>
    [TestMethod]
    public void EmulatorCyclesMatchContralto()
    {
        using JsonDocument document = JsonDocument.Parse(File.ReadAllBytes(OracleFile("alto-emulator.json")));
        ushort[] constants = Words(document.RootElement.GetProperty("constants"));
        List<string> failures = [];
        int count = 0;
        foreach (JsonElement test in document.RootElement.GetProperty("tests").EnumerateArray())
        {
            count++;
            string? failure = Run(test, constants);
            if (failure is not null)
            {
                failures.Add(failure);
            }
        }

        count.Should().BePositive();
        failures.Should().BeEmpty($"{failures.Count} of {count} tests differ");
    }

    /// <summary>
    ///  The path of a file the ContrAlto 2 runner wrote; the test is inconclusive without it.
    /// </summary>
    /// <param name="name">The file's name.</param>
    /// <returns>The path.</returns>
    internal static string OracleFile(string name)
    {
        string directory = Environment.GetEnvironmentVariable("RETROCORE_ALTO_ORACLE") is { Length: > 0 } configured
            ? configured
            : Path.Join(ExternalTestData.Root, "alto-oracle");

        string path = Path.Join(directory, name);
        if (!File.Exists(path))
        {
            Assert.Inconclusive($"ContrAlto 2's results are not at {path}.");
        }

        return path;
    }

    private static string? Run(JsonElement test, ushort[] constants)
    {
        AltoMicroinstruction instruction = new(test.GetProperty("instruction").GetUInt32());
        JsonElement initial = test.GetProperty("initial");
        JsonElement final = test.GetProperty("final");
        int pc = initial.GetProperty("pc").GetInt32();

        AltoEngine<AltoTestHost> alto = new(
            AltoControlStoreConfiguration.OneKRam,
            new uint[AltoEngine<AltoTestHost>.BankSize],
            [],
            constants,
            new AltoTestHost());

        alto.Ram(0)[pc] = instruction.Value;
        ICpuDebugView view = alto;
        view.TrySetRegister("BANK", (uint)AltoMicrocodeBank.Ram0);
        view.TrySetRegister("PC", (uint)pc);

        ushort[] r = Words(initial.GetProperty("r"));
        ushort[] s = Words(initial.GetProperty("s"));
        r.CopyTo(alto.R);
        for (int register = 1; register < 32; register++)
        {
            alto.SetS(0, register, s[register]);
        }

        alto.T = (ushort)initial.GetProperty("t").GetInt32();
        alto.L = (ushort)initial.GetProperty("l").GetInt32();
        alto.M = (ushort)initial.GetProperty("m").GetInt32();
        alto.IR = (ushort)initial.GetProperty("ir").GetInt32();
        alto.Skip = initial.GetProperty("skip").GetInt32() != 0;
        alto.Carry = initial.GetProperty("carry").GetInt32() != 0;
        view.TrySetRegister("ALUC0", (uint)initial.GetProperty("aluc0").GetInt32());

        alto.Step();

        List<string> differences = [];
        Compare(differences, "suspended", alto.Suspended ? 1 : 0, 0);
        ushort[] finalR = Words(final.GetProperty("r"));
        ushort[] finalS = Words(final.GetProperty("s"));
        for (int register = 0; register < 32; register++)
        {
            Compare(differences, $"R{Convert.ToString(register, 8)}", alto.R[register], finalR[register]);
        }

        for (int register = 1; register < 32; register++)
        {
            Compare(differences, $"S{Convert.ToString(register, 8)}", alto.GetS(0, register), finalS[register]);
        }

        Compare(differences, "T", alto.T, final.GetProperty("t").GetInt32());
        Compare(differences, "L", alto.L, final.GetProperty("l").GetInt32());
        Compare(differences, "M", alto.M, final.GetProperty("m").GetInt32());
        Compare(differences, "IR", alto.IR, final.GetProperty("ir").GetInt32());
        Compare(differences, "SKIP", alto.Skip ? 1 : 0, final.GetProperty("skip").GetInt32());
        Compare(differences, "CARRY", alto.Carry ? 1 : 0, final.GetProperty("carry").GetInt32());
        Compare(differences, "ALUC0", alto.AluCarry ? 1 : 0, final.GetProperty("aluc0").GetInt32());
        Compare(differences, "PC", alto.InstructionAddress, final.GetProperty("pc").GetInt32());

        // The engine ORs this cycle's branch into the NEXT of the microinstruction it fetched; ContrAlto keeps it.
        // Only pc holds an instruction in this engine's RAM0, so the fetched NEXT is the test's own when it loops,
        // else 0.
        int fetchedNext = instruction.Next == pc ? instruction.Next : 0;
        int modifier = final.GetProperty("modifier").GetInt32();

        // ContrAlto is expected to dispatch ACSOURCE as section 3.4's table does; the dumped dispatch PROM sends the S
        // group's IR[3-7] = 1, 3 and 4 to 16B rather than 5, 6 and 7 (AltoControlProms), and the engine follows it.
        int initialIr = initial.GetProperty("ir").GetInt32();
        if (instruction.Function2 == AltoFunction2.AcSource
            && (initialIr & 0xE000) == 0x6000
            && ((initialIr >> 8) & 0x1F) is 1 or 3 or 4)
        {
            int table = ((initialIr >> 8) & 0x1F) switch
            {
                1 => 5,
                3 => 6,
                _ => 7,
            };

            if (modifier != table)
            {
                differences.Add(
                    $"ACSOURCE: ContrAlto {Convert.ToString(modifier, 8)}, 3.4's table {Convert.ToString(table, 8)}");
            }

            modifier = 0xE;
        }

        Compare(differences, "MPC0", alto.GetMicroProgramCounter(0), fetchedNext | modifier);

        if (instruction.Function1 == AltoFunction1.LoadMar)
        {
            Compare(differences, "MAR", alto.Mar, final.GetProperty("mar").GetInt32());
        }

        Compare(differences, "task", alto.CurrentTask, final.GetProperty("task").GetInt32());
        return differences.Count == 0
            ? null
            : $"{test.GetProperty("name").GetString()} {instruction}: {string.Join(", ", differences)}";
    }

    private static void Compare(List<string> differences, string name, int actual, int expected)
    {
        if (actual != expected)
        {
            differences.Add($"{name} {Convert.ToString(actual, 8)} (ContrAlto {Convert.ToString(expected, 8)})");
        }
    }

    private static ushort[] Words(JsonElement array) =>
        array.EnumerateArray().Select(value => (ushort)value.GetInt32()).ToArray();
}
