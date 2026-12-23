// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The Orbit on its own, driven with the functions its microcode uses (Sproull's <i>Programmer's Guide to Orbit, the ROS
///  Adapter, and the Dover Printer</i>, April 14, 1978, sections 1.5 to 1.9).
/// </summary>
[TestClass]
public class AltoOrbitTests
{
    // F1 functions.
    private const int DeltaWordCount = 0xC;
    private const int ReadWidth = 0xD;
    private const int OutputData = 0xE;
    private const int ReadStatus = 0xF;

    // F2 functions.
    private const int SetWidth = 0x8;
    private const int Place = 0x9;
    private const int Height = 0xA;
    private const int FontData = 0xB;
    private const int Ink = 0xC;
    private const int Control = 0xD;
    private const int Command = 0xE;

    // OrbitControl's bits.
    private const int ResetControl = 0x01;
    private const int ClearRefresh = 0x02;
    private const int SetFirstAddress = 0x04;
    private const int GoAway = 0x08;
    private const int ClearBehind = 0x10;
    private const int TakeSlots = 0xC0;
    private const int LeaveSlots = 0x80;

    // OrbitStatus's bits.
    private const int Behind = 0x10;
    private const int Stable = 0x20;
    private const int ImageBuffer = 0x40;

    private const int BandWords = AltoOrbit.BandLines * AltoOrbit.LineWords;
    private const int Next7 = 0x4;

    /// <summary>
    ///  A character's raster goes up its columns from its place, with the ink of its bits' places, and leaves what is
    ///  there where it is 0; DWC and DBCWidth say how far it went.
    /// </summary>
    [TestMethod]
    public void MergesACharacter()
    {
        AltoOrbit orbit = Started();
        SetInk(orbit, 0xFFFF);

        // Three columns of 5 dots from (2, 30), whose raster starts at the first word's bit 3.
        Function2(orbit, Height, 0x1000 - 5);
        Function2(orbit, Place, (2 << 12) | 30);
        Function2(orbit, SetWidth, (3 << 12) | (3 - 1));
        Modifier(orbit, ReadStatus, 0).Should().Be(0, "the board is in a character segment");
        Function2(orbit, FontData, 0b111_10101_01110_111);
        Modifier(orbit, ReadStatus, 0).Should().Be(0);
        Read(orbit, ReadWidth).Should().Be(0, "bit 0 of the word, in the last column");
        Read(orbit, DeltaWordCount).Should().Be(1);
        Function2(orbit, FontData, 0b10_11111111111111);
        Modifier(orbit, ReadStatus, 0).Should().Be(Next7, "the width ran out");
        Read(orbit, DeltaWordCount).Should().Be(1, "the second word wasn't used up");
        Read(orbit, ReadWidth).Should().Be((2 << 12) | 0xFFF);

        Column(orbit, 1).Should().Be(0);
        Column(orbit, 2).Should().Be(0b10_101);
        Column(orbit, 3).Should().Be(0b01_110);
        Column(orbit, 4).Should().Be(0b11_110);
        Column(orbit, 5).Should().Be(0);

        // Ink of 0 clears what a 1 of the raster covers, and only that.
        SetInk(orbit, 0);
        Function2(orbit, Place, (2 << 12) | 30);
        Function2(orbit, SetWidth, 0);
        Function2(orbit, FontData, 0x8000);
        Column(orbit, 2).Should().Be(0b00_101);

        // The dots at y = 30 to 34, the first the highest: two in word 1, three in word 2.
        static int Column(AltoOrbit orbit, int x) =>
            ((orbit.ImageWord(x, 1) & 0x3) << 3) | (orbit.ImageWord(x, 2) >> 13);
    }

    /// <summary>
    ///  A character that reaches the band's edge ends there, with the rest of its width for the next band.
    /// </summary>
    [TestMethod]
    public void ACharacterEndsAtTheBandsEdge()
    {
        AltoOrbit orbit = Started();
        SetInk(orbit, 0xFFFF);
        Function2(orbit, Height, 0x1000 - 16);
        Function2(orbit, Place, 14 << 12);
        Function2(orbit, SetWidth, 5 - 1);
        Function2(orbit, FontData, 0xFFFF);
        Modifier(orbit, ReadStatus, 0).Should().Be(0);
        Function2(orbit, FontData, 0xFFFF);
        Modifier(orbit, ReadStatus, 0).Should().Be(Next7);
        Read(orbit, ReadWidth).Should().Be(3 - 1, "three columns are left");
        Read(orbit, DeltaWordCount).Should().Be(2);
        orbit.ImageWord(15, 0).Should().Be(0xFFFF);
        orbit.ImageWord(0, 0).Should().Be(0);
    }

    /// <summary>
    ///  Reading the last word of a band makes the buffers change places, a word is read once and then zero, and what the
    ///  Alto reads is a word behind.
    /// </summary>
    [TestMethod]
    public void ReadsAndClearsTheBands()
    {
        AltoOrbit orbit = Started();
        SetInk(orbit, 0xA5C3);
        Fill(orbit);
        (Read(orbit, ReadStatus) & (Behind | ImageBuffer)).Should().Be(0);

        ReadWords(orbit, BandWords - 1).Should().OnlyContain(word => word == 0);
        (Read(orbit, ReadStatus) & (Behind | ImageBuffer)).Should().Be(0);
        Read(orbit, OutputData);
        (Read(orbit, ReadStatus) & (Behind | ImageBuffer)).Should().Be(Behind | ImageBuffer);
        Function2(orbit, Control, ClearBehind);
        (Read(orbit, ReadStatus) & Behind).Should().Be(0);

        ushort[] words = ReadWords(orbit, BandWords + 1);
        words[0].Should().Be(0, "the register in front holds the other band's last word");
        for (int word = 0; word < BandWords; word++)
        {
            // The ink has a bit for each y, modulo 16.
            words[word + 1].Should().Be(0xA5C3);
        }

        // Reading cleared both.
        ReadWords(orbit, 2 * BandWords).Should().OnlyContain(word => word == 0);
    }

    /// <summary>
    ///  FA takes the beginning of each scan-line off what is read, from the end of the line it is set in.
    /// </summary>
    [TestMethod]
    public void TheFirstAddressShortensTheLines()
    {
        const int First = 0x64;
        AltoOrbit orbit = Started();
        Function2(orbit, Control, (First << 8) | SetFirstAddress);
        int words = AltoOrbit.LineWords + ((AltoOrbit.BandLines - 1) * (AltoOrbit.LineWords - First));
        ReadWords(orbit, words - 1);
        (Read(orbit, ReadStatus) & ImageBuffer).Should().Be(0);
        Read(orbit, OutputData);
        (Read(orbit, ReadStatus) & ImageBuffer).Should().Be(ImageBuffer);
        ReadWords(orbit, AltoOrbit.BandLines * (AltoOrbit.LineWords - First));
        (Read(orbit, ReadStatus) & ImageBuffer).Should().Be(0);
    }

    /// <summary>
    ///  SIO starts the task, GOAWAY lets it sleep until the buffers change places or the memories need a refresh, and
    ///  BLOCK stops it.
    /// </summary>
    [TestMethod]
    public void WakesItsTask()
    {
        const ushort Awake = 1 << AltoTasks.Orbit;
        AltoOrbit orbit = new();
        orbit.Wakeups.Should().Be(0);
        orbit.StartIo(0x2);
        orbit.Wakeups.Should().Be(0);
        orbit.StartIo(0x4);
        orbit.Wakeups.Should().Be(Awake);

        Function2(orbit, Control, GoAway);
        orbit.Wakeups.Should().Be(0);
        ReadWords(orbit, BandWords);
        orbit.Wakeups.Should().Be(Awake);
        (Read(orbit, ReadStatus) & Behind).Should().Be(0, "the image was ready");

        Function2(orbit, Control, GoAway);
        Modifier(orbit, 0, Height).Should().Be(0);
        const int RefreshCycles = 2_000_000 / 170;
        Run(orbit, RefreshCycles - 1);
        orbit.Wakeups.Should().Be(0);
        Run(orbit, 1);
        orbit.Wakeups.Should().Be(Awake);
        Modifier(orbit, 0, Height).Should().Be(Next7);
        Function2(orbit, Control, ClearRefresh);
        orbit.Wakeups.Should().Be(0);

        ReadWords(orbit, BandWords);
        orbit.Wakeups.Should().Be(Awake);
        orbit.Execute(new(AltoTasks.Orbit, 0, AltoFunction1.Block, 0), 0);
        orbit.Wakeups.Should().Be(0);
    }

    /// <summary>
    ///  A command takes its 33 bits to arrive, and one sent too soon spoils it or is lost; the adapter's status comes a
    ///  nibble at a time, and says when it doesn't change.
    /// </summary>
    [TestMethod]
    public void TalksToItsAdapter()
    {
        AltoTestRos ros = new();
        AltoOrbit orbit = Started();
        orbit.Adapter = ros;

        Function2(orbit, Command, 0x2ABC);
        Run(orbit, (33 * 4) - 1);
        ros.Commands.Should().BeEmpty();
        Run(orbit, 1);
        ros.Commands.Should().Equal((ushort)0x2ABC);

        // One in the dead time is lost, and starts it again.
        Run(orbit, 100);
        Function2(orbit, Command, 0x2FFF);
        Run(orbit, (48 * 4) - 1);
        Function2(orbit, Command, 0x2FFF);
        Run(orbit, 48 * 4);
        ros.Rejected.Should().Be(0);
        Function2(orbit, Command, 0x4567);
        Run(orbit, (33 + 48) * 4);
        ros.Commands.Should().Equal((ushort)0x2ABC, (ushort)0x4567);

        // In the middle of another.
        Function2(orbit, Command, 0x3123);
        Run(orbit, 60);
        Function2(orbit, Command, 0x3FFF);
        ros.Rejected.Should().Be(1);
        Run(orbit, (33 + 48) * 4);
        ros.Commands.Should().HaveCount(2);

        // Two whole rounds of status after the reset. It is stable in the silence, 320 bits of 577.
        Function2(orbit, Control, ResetControl);
        int stable = 0;
        for (int cycle = 0; cycle < 2 * 577 * 4; cycle++)
        {
            stable += (Read(orbit, ReadStatus) & Stable) != 0 ? 1 : 0;
            Run(orbit, 1);
        }

        stable.Should().Be(2 * 320 * 4);
        StatusWord(orbit, 0).Should().Be(0x4567);
        StatusWord(orbit, 1).Should().Be(0xBA98);
        StatusWord(orbit, 2).Should().Be(0);
    }

    /// <summary>
    ///  Packets go out only when the adapter asks and the program lets them, 64 bits every 16 cycles, and the last of each
    ///  scan-line is marked.
    /// </summary>
    [TestMethod]
    public void SendsPackets()
    {
        AltoTestRos ros = new() { RequestsPacket = true };
        AltoOrbit orbit = Started();
        orbit.Adapter = ros;
        SetInk(orbit, 0x1234);
        Fill(orbit);
        ReadWords(orbit, BandWords);

        Run(orbit, 100);
        ros.Packets.Should().BeEmpty();
        Function2(orbit, Control, TakeSlots);
        Run(orbit, 64 * 16 * AltoOrbit.BandLines);
        Function2(orbit, Control, LeaveSlots);
        Run(orbit, 100);
        ros.Packets.Should().HaveCount(64 * AltoOrbit.BandLines);
        for (int packet = 0; packet < ros.Packets.Count; packet++)
        {
            ros.Packets[packet].Should().Be((0x1234_1234_1234_1234UL, packet % 64 == 63));
        }

        // The buffers changed places again.
        (Read(orbit, ReadStatus) & ImageBuffer).Should().Be(0);
        ros.Packets.Clear();
        ros.RequestsPacket = false;
        Function2(orbit, Control, TakeSlots);
        Run(orbit, 100);
        ros.Packets.Should().BeEmpty();
    }

    private static AltoOrbit Started()
    {
        AltoOrbit orbit = new();
        orbit.StartIo(0x4);
        Function2(orbit, Control, ResetControl);
        return orbit;
    }

    private static void SetInk(AltoOrbit orbit, ushort ink)
    {
        for (int x = 0; x < AltoOrbit.BandLines; x++)
        {
            Function2(orbit, Place, x << 12);
            Function2(orbit, Ink, ink);
        }
    }

    // Covers the whole band with the ink.
    private static void Fill(AltoOrbit orbit)
    {
        Function2(orbit, Height, 0);
        Function2(orbit, Place, 0);
        Function2(orbit, SetWidth, 15);
        for (int word = 0; word < BandWords; word++)
        {
            Function2(orbit, FontData, 0xFFFF);
        }

        Modifier(orbit, ReadStatus, 0).Should().Be(Next7);
    }

    private static ushort[] ReadWords(AltoOrbit orbit, int count)
    {
        ushort[] words = new ushort[count];
        for (int i = 0; i < count; i++)
        {
            words[i] = Read(orbit, OutputData);
        }

        return words;
    }

    private static int StatusWord(AltoOrbit orbit, int word)
    {
        int value = 0;
        for (int nibble = 0; nibble < 4; nibble++)
        {
            Function2(orbit, Control, ((word * 4) + nibble) << 8);
            value = (value << 4) | (Read(orbit, ReadStatus) & 0xF);
        }

        return value;
    }

    private static int Modifier(AltoOrbit orbit, int function1, int function2) =>
        orbit.NextModifier(new(AltoTasks.Orbit, 0, function1, function2));

    private static ushort Read(AltoOrbit orbit, int function1)
    {
        AltoTaskFunctions functions = new(AltoTasks.Orbit, 0, function1, 0);
        ushort bus = orbit.ReadBus(functions);
        orbit.Execute(functions, bus);
        return bus;
    }

    private static void Function2(AltoOrbit orbit, int function2, int bus) =>
        orbit.Execute(new(AltoTasks.Orbit, 0, 0, function2), (ushort)bus);

    private static void Run(AltoOrbit orbit, int cycles)
    {
        for (int i = 0; i < cycles; i++)
        {
            orbit.Step();
        }
    }
}
