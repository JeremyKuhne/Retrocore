// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json;
using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The Alto booting Bitsavers' packs from reset against ContrAlto 2 run as an oracle: the microinstructions ROM0's
///  tasks run and the cycles they take, the disk transfers and seeks, and the screen the boot ends on.
/// </summary>
/// <remarks>
///  <para>
///   The oracle's results are <c>alto-boot-*.json</c>, which the plans repository's
///   <c>RetroCore/tools/contralto-oracle</c> runner writes, found as <see cref="AltoContraltoOracleTests"/> finds its
///   suite; without them, or without the packs, the tests are inconclusive.
///  </para>
///  <para>
///   The two don't run in step cycle for cycle, since their devices keep different time. The documents decide those
///   differences: section 4's 875 lines at 60 fields a second make a line 224 cycles, where ContrAlto's is about 234,
///   and the Diablo's seek times (<see cref="DiabloDrive"/>) are longer than ContrAlto's. So the comparison is of what
///   doesn't depend on when a device asks for its task.
///  </para>
/// </remarks>
[TestClass]
public class AltoContraltoBootTests
{
    // Branches that one machine takes and the other doesn't, for these reasons.
    // - ContrAlto lets KWD run once more after WDINHIB is set, when its wakeup came just before (KwdHeaderPointer goes
    //   to KwdNewSector); section 6.1 has WDINHIB keep KWD from awakening.
    // - SWRNRDY tells ROM0 that the drive isn't ready during a seek, as section 6.1's table has it, so KsecWaitSector
    //   goes to KsecSleepTask; in these boots ContrAlto never does.
    // - An interrupt during a BITBLT, which comes at different times: EmuBitBltGrayIndex to EmuBitBltDone, and
    //   EmuBitBltSaveMultiplier to EmuBitBltLineStep on resuming it.
    private static readonly (int Task, string From, string To)[] s_explained =
    [
        (AltoTasks.DiskWord, "KwdHeaderPointer", "KwdNewSector"),
        (AltoTasks.DiskSector, "KsecWaitSector", "KsecSleepTask"),
        (AltoTasks.Emulator, "EmuBitBltGrayIndex", "EmuBitBltInterruptCheck"),
        (AltoTasks.Emulator, "EmuBitBltInterruptCheck", "EmuBitBltInterrupted"),
        (AltoTasks.Emulator, "EmuBitBltInterrupted", "EmuBitBltTable"),
        (AltoTasks.Emulator, "EmuBitBltTable", "EmuBitBltFetchHeight"),
        (AltoTasks.Emulator, "EmuBitBltFetchHeight", "EmuBitBltLinesNotDone"),
        (AltoTasks.Emulator, "EmuBitBltLinesNotDone", "EmuBitBltBackUp"),
        (AltoTasks.Emulator, "EmuBitBltBackUp", "EmuBitBltSavePc"),
        (AltoTasks.Emulator, "EmuBitBltSavePc", "EmuBitBltSaveLinesDone"),
        (AltoTasks.Emulator, "EmuBitBltSaveLinesDone", "EmuBitBltDone"),
        (AltoTasks.Emulator, "EmuBitBltSaveMultiplier", "EmuBitBltLineStep"),
    ];

    private static readonly Lazy<uint[]> s_altoI = new(
        () => AltoSdkMicrocode.RomImage(AltoSdkMicrocode.AssembleAltoIRom0(), AltoModel.AltoI));

    /// <summary>
    ///  Each pack boots to ContrAlto 2's screen, point for point, through the same disk transfers and seeks in the
    ///  same order, its microinstructions following one another and taking cycles as ContrAlto 2's do.
    /// </summary>
    /// <param name="pack">The pack's name.</param>
    [TestMethod]
    [DataRow("allgames")]
    [DataRow("bcpl")]
    [DataRow("bravox")]
    [DataRow("diags")]
    [DataRow("games")]
    [DataRow("xmsmall")]
    public void BootsAsContraltoDoes(string pack) => Boot(pack, AltoModel.AltoII);

    /// <summary>
    ///  Each pack boots on the Alto I as it does on ContrAlto 2's.
    /// </summary>
    /// <param name="pack">The pack's name.</param>
    [TestMethod]
    [DataRow("allgames")]
    [DataRow("diags")]
    public void AltoIBootsAsContraltoDoes(string pack) => Boot(pack, AltoModel.AltoI);

    private static void Boot(string pack, AltoModel model)
    {
        byte[] image = File.ReadAllBytes(AltoDiskTests.MediaFile($"{pack}.dsk"));
        string machine = model == AltoModel.AltoI ? "alto1" : "alto";
        string results = AltoContraltoOracleTests.OracleFile($"{machine}-boot-{pack}.json");
        using JsonDocument document = JsonDocument.Parse(File.ReadAllBytes(results));
        JsonElement oracle = document.RootElement;
        byte[] screen = Points(oracle.GetProperty("screen").GetBytesFromBase64());

        AltoMachine alto = new(model: model);
        alto.Disk.Drives[0].Insert(DiabloPack.FromImage(image), pack, DiabloPackCodec.Name);
        alto.Boot();
        IReadOnlyDictionary<string, int> labels = Labels(model);
        AltoBootRecorder recorder = new(alto, labels);
        long fields = alto.Display.Fields;
        bool shown = false;
        while (!shown && alto.Engine.Cycles < 100_000_000)
        {
            recorder.Cycle();
            alto.Step();
            if (alto.Display.Fields != fields)
            {
                fields = alto.Display.Fields;
                shown = alto.Display.Frame.SequenceEqual(screen);
            }
        }

        shown.Should().BeTrue("the screen becomes ContrAlto 2's");

        // ContrAlto 2 ran on after its screen appeared, so it has more commands.
        recorder.Commands.Should().HaveCountGreaterThan(450);
        (int, int, int)[] commands = [.. Triples(oracle, "commands")];
        commands.Where(IsProbe).Should().ContainSingle();
        recorder.Commands.Should().Equal(
            commands.Where(command => !IsProbe(command)).Take(recorder.Commands.Count));

        // The runs only one took are cut differently by task switches or are of the branches below.
        Dictionary<UInt128, HashSet<uint>> runs = [];
        foreach (int[] list in Lists(oracle, "runs"))
        {
            UInt128 run = AltoBootRecorder.RunOf(list[0], list.AsSpan(1, AltoBootRecorder.RunLength));
            if (!runs.TryGetValue(run, out HashSet<uint>? costs))
            {
                runs[run] = costs = [];
            }

            Span<int> cycles = list.AsSpan(1 + AltoBootRecorder.RunLength);
            if (model == AltoModel.AltoI)
            {
                ShortenNextReferences(
                    list.AsSpan(1 + AltoBootRecorder.RunLength - cycles.Length, cycles.Length), cycles);
            }

            costs.Add(AltoBootRecorder.CostsOf(cycles));
        }

        UInt128[] common = [.. runs.Keys.Where(recorder.Runs.ContainsKey)];
        common.Should().HaveCountGreaterThan(model == AltoModel.AltoI ? 1700 : 1750);
        common.Where(run => !runs[run].SetEquals(recorder.Runs[run])).Should().BeEmpty("their cycles are the same");

        // This machine has no Ethernet board, so its task never runs.
        HashSet<(int Task, int From, int To)> branches = [.. Triples(oracle, "branches")];
        branches.SymmetricExceptWith(recorder.Branches);
        branches.Where(branch => branch.Task != AltoTasks.Ethernet)
            .Except(s_explained.Select(branch => (branch.Task, labels[branch.From], labels[branch.To])))
            .Should().BeEmpty();
    }

    // The operating system asks drive 0 for cylinder 203, which the Model 31 lacks, just after sending it to cylinder 0
    // and asking for drive 1. The arm is still moving and drive 1's not ready latch is still set, a fatal error, so
    // KsecNotReady ends the command before KsecStrobe (sheets 11 and 15 of the disk control board's schematics).
    // ContrAlto doesn't report the moving arm, so it strobes the seek, which then fails.
    private static bool IsProbe((int Command, int DiskAddress, int CommandBlock) command) =>
        ((command.DiskAddress >> 3) & 0x1FF) == 203;

    // ContrAlto's Alto I takes the next MAR<- in cycle 7 of a reference. In the memory interface's schematic it waits
    // in cycles 3 and 4 alone, and section 2.3's example of a store "followed immediately by another memory cycle" has
    // it in cycle 6 without a wait. So this machine's waits two cycles less, if it waits at all.
    private static void ShortenNextReferences(ReadOnlySpan<int> addresses, Span<int> cycles)
    {
        for (int i = 0; i < cycles.Length; i++)
        {
            if (new AltoMicroinstruction(s_altoI.Value[addresses[i]]).Function1 == AltoFunction1.LoadMar)
            {
                cycles[i] = Math.Max(1, cycles[i] - 2);
            }
        }
    }

    private static IReadOnlyDictionary<string, int> Labels(AltoModel model) =>
        (model == AltoModel.AltoI ? AltoSdkMicrocode.AssembleAltoIRom0() : AltoSdkMicrocode.AssembleRom0()).Labels;

    private static IEnumerable<int[]> Lists(JsonElement oracle, string name) =>
        oracle.GetProperty(name).EnumerateArray()
            .Select(list => list.EnumerateArray().Select(value => value.GetInt32()).ToArray());

    private static IEnumerable<(int, int, int)> Triples(JsonElement oracle, string name) =>
        Lists(oracle, name).Select(list => (list[0], list[1], list[2]));

    /// <summary>
    ///  Unpacks a screen the runner wrote: eight points a byte, the first in the high bit, 1 for black.
    /// </summary>
    /// <param name="packed">The bytes.</param>
    /// <returns>A byte for each point, as <see cref="AltoDisplay.Frame"/> has them.</returns>
    internal static byte[] Points(byte[] packed)
    {
        byte[] points = new byte[AltoDisplay.Width * AltoDisplay.Height];
        for (int i = 0; i < points.Length; i++)
        {
            points[i] = (byte)((packed[i >> 3] >> (7 - (i & 7))) & 1);
        }

        return points;
    }
}
