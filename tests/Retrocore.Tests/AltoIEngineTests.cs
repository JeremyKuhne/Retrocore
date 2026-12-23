// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Where the Alto I's processor differs from the Alto II's (<see cref="AltoEngineTests"/>): its memory timing, from
///  the <i>Alto Hardware Manual</i>'s section 2.3 and the memory interface's schematics, and its control PROMs.
/// </summary>
[TestClass]
public class AltoIEngineTests
{
    private const ushort Even = 0x0200;
    private const ushort Odd = 0x0201;
    private const ushort EvenWord = 0xAAAA;
    private const ushort OddWord = 0xBBBB;

    /// <summary>
    ///  Section 2.3's Alto I double-word fetch: the word at MAR in cycle 5, and the odd word of the pair in cycle 6.
    /// </summary>
    /// <param name="address">The address in MAR.</param>
    /// <param name="first">The word in cycle 5.</param>
    /// <param name="second">The word in cycle 6.</param>
    [TestMethod]
    [DataRow(Even, EvenWord, OddWord)]
    [DataRow(Odd, OddWord, OddWord)]
    public void DoubleWordFetchEndsWithTheOddWord(int address, int first, int second)
    {
        AltoEngine<AltoTestHost> alto = Engine(
            Mar(1),
            I(),
            I(bs: AltoBusSource.ReadMemoryData, l: true),
            I(bs: AltoBusSource.ReadMemoryData, t: true));

        alto.R[1] = (ushort)address;
        Run(alto, 6).Should().Equal(false, false, true, true, false, false);
        alto.L.Should().Be((ushort)first);
        alto.T.Should().Be((ushort)second);
    }

    /// <summary>
    ///  Nothing latches a word: from cycle 7 a fetch from an even address finds the memory's bus undriven, which reads
    ///  0, and one from an odd address still finds its word (memory interface sheet 1, -DS0 and -DS1).
    /// </summary>
    /// <param name="address">The address in MAR.</param>
    /// <param name="expected">What the fetch in cycle 7 reads.</param>
    [TestMethod]
    [DataRow(Even, 0)]
    [DataRow(Odd, OddWord)]
    public void LateFetchMissesTheEvenWord(int address, int expected)
    {
        AltoEngine<AltoTestHost> alto = Engine(
            Mar(1), I(), I(), I(), I(), I(), I(bs: AltoBusSource.ReadMemoryData, l: true));

        alto.L = 0x1234;
        alto.R[1] = (ushort)address;
        Run(alto, 7).Should().NotContain(unexpected: true);
        alto.L.Should().Be((ushort)expected);
    }

    /// <summary>
    ///  A store waits for cycle 5; the next, in cycle 6, writes the pair's odd word, as on section 2.3's modified Alto
    ///  Is; and one after that comes too late.
    /// </summary>
    [TestMethod]
    public void StoresInCyclesFiveAndSix()
    {
        AltoEngine<AltoTestHost> alto = Engine(Mar(1), I(), Store(2), Store(3), Store(4));
        alto.R[1] = Even;
        alto.R[2] = 0x1111;
        alto.R[3] = 0x2222;
        alto.R[4] = 0x3333;
        Run(alto, 7).Should().Equal(false, false, true, true, false, false, false);
        alto.Host.Writes.Should().Equal((0, Even, false, (ushort)0x1111), (0, Odd, false, (ushort)0x2222));
    }

    /// <summary>
    ///  Section 2.3's double-word store/fetch: a store at the even address in cycle 5 and a fetch of the odd word in 6.
    /// </summary>
    [TestMethod]
    public void StoreThenFetchReadsTheOddWord()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            Mar(1), I(), I(), I(), Store(2), I(bs: AltoBusSource.ReadMemoryData, l: true));

        alto.R[1] = Even;
        alto.R[2] = 0x1111;
        Run(alto, 6).Should().NotContain(unexpected: true);
        alto.L.Should().Be(OddWord);
        alto.Host.Memory[Even].Should().Be(0x1111);
    }

    /// <summary>
    ///  The I/O page's registers answer a fetch in any cycle from the fifth, but take a store in the fifth alone.
    /// </summary>
    [TestMethod]
    public void IoRegistersAnswerLateFetches()
    {
        AltoEngine<AltoTestHost> alto = Engine(
            Mar(1), I(), I(), I(), Store(2), Store(3), I(bs: AltoBusSource.ReadMemoryData, l: true));

        alto.R[1] = 0xFE1C;
        alto.R[2] = 0x1111;
        alto.R[3] = 0x2222;
        Run(alto, 7).Should().NotContain(unexpected: true);
        alto.L.Should().Be(0x1111);
        alto.Host.Writes.Should().ContainSingle();
    }

    /// <summary>
    ///  Another MAR&lt;- waits only in cycles 3 and 4 (memory interface sheet 2, CE), so abandoning a reference takes a
    ///  cycle less than on the Alto II, and one that has stored in cycle 5 is followed by the next in 6.
    /// </summary>
    [TestMethod]
    public void AbandonedReferenceWaitsForCycleFive()
    {
        Abandon(AltoModel.AltoI).Should().Equal(false, false, true, true, false, false);
        Abandon(AltoModel.AltoII).Should().Equal(false, false, true, true, true, false);

        static List<bool> Abandon(AltoModel model) =>
            Run(Engine(model, Mar(1), I(), Mar(2)), 6);

        AltoEngine<AltoTestHost> alto = Engine(Mar(1), I(), I(), I(), Store(2), Mar(3));
        alto.R[3] = Odd;
        Run(alto, 6).Should().NotContain(unexpected: true);
        alto.Mar.Should().Be(Odd);
    }

    /// <summary>
    ///  ACSOURCE sends the emulator's IR[3-7] = 1, 3 and 4 where section 3.4's table says, unlike the Alto II's.
    /// </summary>
    /// <param name="instruction">The emulated instruction, octal.</param>
    /// <param name="dispatch">The Alto I's dispatch.</param>
    [TestMethod]
    [DataRow("060400", 5)]
    [DataRow("061400", 6)]
    [DataRow("062000", 7)]
    [DataRow("061000", 3)]
    public void AcSourceFollowsTheTable(string instruction, int dispatch)
    {
        AltoEngine<AltoTestHost> alto = Engine(I(f2: AltoFunction2.AcSource));
        alto.IR = Convert.ToUInt16(instruction, 8);
        Run(alto, 1);
        alto.GetMicroProgramCounter(AltoTasks.Emulator).Should().Be(0x10 | dispatch);
    }

    /// <summary>
    ///  SWMODE switches banks in any RAM-related task on the Alto I, in the emulator alone on the Alto II.
    /// </summary>
    /// <param name="model">The model.</param>
    /// <param name="expected">The bank the task goes on in.</param>
    [TestMethod]
    [DataRow(AltoModel.AltoI, AltoMicrocodeBank.Ram0)]
    [DataRow(AltoModel.AltoII, AltoMicrocodeBank.Rom0)]
    public void RamRelatedTasksSwitchBanks(AltoModel model, AltoMicrocodeBank expected)
    {
        uint[] rom = new uint[AltoEngine<AltoTestHost>.BankSize];
        rom[0] = I(next: 0x20, f1: AltoFunction1.Task);
        rom[0x20] = I(next: 0x20);
        rom[AltoTasks.TridentOutput] = I(next: 0x30, f1: AltoFunction1.SwitchMode);
        rom[0x30] = I(next: 0x30);
        AltoEngine<AltoTestHost> alto = Engine(model, rom);
        alto.RamRelatedTasks |= 1 << AltoTasks.TridentOutput;
        alto.Host.WakeupRequests = 1 << AltoTasks.TridentOutput;
        Run(alto, 3);
        alto.GetMicrocodeBank(AltoTasks.TridentOutput).Should().Be(expected);
    }

    /// <summary>
    ///  The Alto I has none of the Alto II's control store options.
    /// </summary>
    [TestMethod]
    public void OptionsAreTheAltoIIs()
    {
        Action threeKRam = () => _ = new AltoEngine<AltoTestHost>(
            AltoControlStoreConfiguration.ThreeKRam, new uint[1024], [], new ushort[256], new(), AltoModel.AltoI);

        threeKRam.Should().Throw<ArgumentException>();
        Engine(I()).Model.Should().Be(AltoModel.AltoI);
    }

    private static List<bool> Run(AltoEngine<AltoTestHost> alto, int cycles)
    {
        List<bool> suspended = [];
        for (int i = 0; i < cycles; i++)
        {
            alto.Step();
            suspended.Add(alto.Suspended);
        }

        return suspended;
    }

    private static AltoEngine<AltoTestHost> Engine(params uint[] program) => Engine(AltoModel.AltoI, program);

    // The program runs from 0 through even addresses spaced for a dispatch, and then stays in an idle word.
    private static AltoEngine<AltoTestHost> Engine(AltoModel model, params uint[] program)
    {
        uint[] rom = program;
        if (program.Length < AltoEngine<AltoTestHost>.BankSize)
        {
            rom = new uint[AltoEngine<AltoTestHost>.BankSize];
            for (int i = 0; i <= program.Length; i++)
            {
                uint word = i < program.Length ? program[i] : I();
                rom[i * 0x10] = word | (uint)(Math.Min(i + 1, program.Length) * 0x10);
            }
        }

        AltoTestHost host = new();
        host.Memory[Even] = EvenWord;
        host.Memory[Odd] = OddWord;
        ushort[] constants = [.. Enumerable.Repeat((ushort)0xFFFF, AltoEngine<AltoTestHost>.ConstantRomSize)];
        return new(AltoControlStoreConfiguration.OneKRam, rom, [], constants, host, model);
    }

    private static uint Mar(int register) => I(bs: AltoBusSource.ReadR, r: register, f1: AltoFunction1.LoadMar);

    private static uint Store(int register) =>
        I(bs: AltoBusSource.ReadR, r: register, f2: AltoFunction2.StoreMemoryData);

    private static uint I(
        int next = 0,
        int bs = AltoBusSource.None,
        int r = 0,
        int f1 = 0,
        int f2 = 0,
        bool t = false,
        bool l = false) =>
            AltoMicroinstruction.Create(r, aluFunction: 0, bs, f1, f2, t, l, next).Value;
}
