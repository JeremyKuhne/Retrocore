// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Apple2;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  ZEXALL and ZEXDOC run as commands of SoftCard CP/M on a II Plus: the Z80 has its instructions, stack and data
///  through the card's address translation, and the program loads from the disk and prints through CP/M.
/// </summary>
/// <remarks>
///  <para>
///   <see cref="Z80ExerciserTests"/> runs the same programs on the core alone. As there, each of a program's tests is
///   a test case of its own, with the program's table cut down to it, and the pinned files are never changed. The
///   disk is one of the SoftCard's own (<see cref="Apple2CpmTests"/>), changed in memory only.
///  </para>
/// </remarks>
[TestClass]
public sealed class SoftCardExerciserTests
{
    private const string Disk = "CPM2.2(56k).dsk";

    // The Apple's cycles between looks at the screen, about a second of its time.
    private const ulong Chunk = 1_000_000;

    // The most of the Apple's cycles a test may take before it fails rather than hang: 2.5 times the longest test's 10
    // billion, two of the Z80's T-states each.
    private const ulong Budget = 25_000_000_000;

    // The tests of over 100 million of the Apple's cycles, 13 of the 67 and 22 of the 23 billion
    // they all take: the arithmetic on the accumulator and register pairs, BIT on registers, the block compares, NEG,
    // and DAA with its neighbors.
    private static readonly HashSet<int> s_long = [0, 1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12, 56];

    /// <summary>
    ///  Gets the index of every test in a program's table.
    /// </summary>
    public static IEnumerable<object[]> Tests => Z80ExerciserTests.Tests;

    /// <summary>
    ///  A ZEXALL test reports OK on the Apple's screen. The long ones are optional: set <c>RETROCORE_SOFTCARD_ZEX</c>
    ///  to run them.
    /// </summary>
    /// <param name="test">The test's index in the program's table.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DynamicData(nameof(Tests))]
    public void ZexallTestPasses(int test)
    {
        if (s_long.Contains(test)) { Optional(); }
        Exercise("ZEXALL", test);
    }

    /// <summary>
    ///  A ZEXDOC test reports OK on the Apple's screen. Optional: set <c>RETROCORE_SOFTCARD_ZEX</c> to run it.
    /// </summary>
    /// <param name="test">The test's index in the program's table.</param>
    [TestMethod]
    [TestCategory("Conformance")]
    [DynamicData(nameof(Tests))]
    public void ZexdocTestPasses(int test)
    {
        Optional();
        Exercise("ZEXDOC", test);
    }

    private static void Optional()
    {
        if (Environment.GetEnvironmentVariable("RETROCORE_SOFTCARD_ZEX") is null)
        {
            Assert.Inconclusive("Set RETROCORE_SOFTCARD_ZEX=1 to run ZEXALL's long tests and ZEXDOC under the SoftCard's CP/M.");
        }
    }

    private static void Exercise(string name, int test)
    {
        byte[] program = Z80ExerciserTests.SelectTest(
            ExternalTestData.Read(Z80OracleTests.ZexallPin, $"{name.ToLowerInvariant()}.com"),
            test);

        // The disk has 3K free, and the program takes 9K: GBASIC goes to make room.
        byte[] image = CpmVolume.Read(Apple2CpmTests.Image(Disk)).Delete("GBASIC.COM");
        image = CpmVolume.Read(image).Inject($"{name}.COM", program);

        // The II Plus's screen, which CP/M prints on in capitals.
        Apple2Machine machine = Apple2CpmTests.Boot(image, Disk, Apple2Model.IIPlus);
        Apple2CpmTests.RunUntil(machine, "A>", seconds: 20);
        Apple2CpmTests.Type(machine, $"{name}\r");
        Apple2CpmTests.RunUntil(machine, "INSTRUCTION EXERCISER", seconds: 20);

        ulong start = machine.Bus.CycleCount;
        string screen;
        while (!(screen = Apple2CpmTests.Screen(machine)).Contains("TESTS COMPLETE", StringComparison.Ordinal))
        {
            ulong run = machine.Bus.CycleCount - start;
            if (run >= Budget || screen.TrimEnd().EndsWith("A>", StringComparison.Ordinal))
            {
                Assert.Fail($"{name} did not finish its test in {run:N0} cycles. The screen:\n{screen}");
            }

            machine.Run(Chunk);
        }

        Console.WriteLine(screen);
        Console.WriteLine($"{machine.Bus.CycleCount - start:N0} cycles, to the next {Chunk:N0}.");
        screen.Should().Contain(" OK", "the test's CRC matches a real Z80's");
        screen.Should().NotContain("ERROR");
    }
}
