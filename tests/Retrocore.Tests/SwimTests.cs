// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The SWIM's two halves and the ISM's registers against Apple's specification (1987) and user's reference (1988).
/// </summary>
[TestClass]
public sealed class SwimTests
{
    // The ISM's registers: written at 0-7, read at 8-15.
    private const int Crc = 2;
    private const int Parameter = 3;
    private const int Phase = 4;
    private const int Setup = 5;
    private const int Zeroes = 6;
    private const int Ones = 7;
    private const int Reading = 8;

    /// <summary>
    ///  Writes of the IWM's mode with bit 6 set, clear, set and set, one after another, show the ISM [Switching Modes].
    /// </summary>
    /// <param name="bits">Bit 6 of each write.</param>
    /// <param name="switches">Whether the ISM answers after them.</param>
    [TestMethod]
    [DataRow("1011", true)]
    [DataRow("0101011", true, DisplayName = "after others")]
    [DataRow("1010", false)]
    [DataRow("1111", false)]
    [DataRow("0011", false)]
    [DataRow("011", false)]
    public void FourModeWritesShowTheIsm(string bits, bool switches)
    {
        Swim swim = new();
        SelectMode(swim);
        foreach (char bit in bits) { swim.Write(0x0F, (byte)(bit == '1' ? 0x57 : 0x17), now: 0); }
        swim.IsIsm.Should().Be(switches);
    }

    /// <summary>
    ///  With a drive enabled the writes are of data, not of the mode, and do not switch.
    /// </summary>
    [TestMethod]
    public void AnEnabledDriveKeepsTheIwm()
    {
        Swim swim = new();
        SelectMode(swim);
        swim.Read(0x09, now: 0);
        WriteSwitch(swim);
        swim.IsIsm.Should().BeFalse();
    }

    /// <summary>
    ///  Clearing bit 6 of the mode goes back to the IWM, whose mode is what the last of the four writes made it.
    /// </summary>
    [TestMethod]
    public void ClearingModeBit6ShowsTheIwm()
    {
        Swim swim = Ism();
        swim.Read(Zeroes + Reading, now: 0).Should().Be(0x40);
        swim.Write(Zeroes, 0xF8, now: 0);
        swim.IsIsm.Should().BeFalse();
        swim.Read(0x0E, now: 0).Should().Be(0x97, "the status: SENSE high and the mode");
    }

    /// <summary>
    ///  Ones set the mode's bits and zeroes clear them, and the setup register reads back.
    /// </summary>
    [TestMethod]
    public void ModeBitsAreSetAndCleared()
    {
        Swim swim = Ism();
        swim.Write(Ones, 0x92, now: 0);
        swim.Read(Zeroes + Reading, now: 0).Should().Be(0xD2);
        swim.Read(Ones + Reading, now: 0).Should().Be(0xDE, "room to write two bytes, the motor on, both inputs high, and a CRC of ones");
        swim.Write(Zeroes, 0x12, now: 0);
        swim.Read(Zeroes + Reading, now: 0).Should().Be(0xC0);
        swim.Read(Ones + Reading, now: 0).Should().Be(0x1E, "nothing to read");
        swim.Write(Setup, 0x22, now: 0);
        swim.Read(Setup + Reading, now: 0).Should().Be(0x22);
    }

    /// <summary>
    ///  Reads and writes of the parameters each go on to the next of sixteen, and an access to the mode starts them again.
    /// </summary>
    [TestMethod]
    public void ParametersCountThroughSixteen()
    {
        Swim swim = Ism();
        for (int i = 0; i < 17; i++) { swim.Write(Parameter, (byte)(i + 1), now: 0); }
        swim.Read(Parameter + Reading, now: 0).Should().Be(2);
        swim.Read(Zeroes + Reading, now: 0);
        swim.Read(Parameter + Reading, now: 0).Should().Be(17, "a read of the mode counts too");
        swim.Write(Zeroes, 0, now: 0);
        swim.Read(Parameter + Reading, now: 0).Should().Be(17, "the seventeenth went over the first");
        swim.Read(Parameter + Reading, now: 0).Should().Be(2);
    }

    /// <summary>
    ///  The phase lines are outputs from reset and in the IWM, are the same in both halves, and keep their levels through
    ///  a switch.
    /// </summary>
    [TestMethod]
    public void BothHalvesShareThePhases()
    {
        Swim swim = new();
        swim.Read(0x03, now: 0);
        SelectMode(swim);
        WriteSwitch(swim);
        swim.Read(Phase + Reading, now: 0).Should().Be(0xF2);
        swim.Write(Phase, 0xF5, now: 0);
        swim.Phases.Should().Be(5);
        swim.Iwm.Mode.Should().Be(0x17, "the phases' writes leave the mode alone");
        swim.Write(Phase, 0xC5, now: 0);
        swim.Read(Phase + Reading, now: 0).Should().Be(0xC4, "phase 0 is an input");
        swim.Write(Phase, 0xF5, now: 0);
        swim.Write(Zeroes, 0x40, now: 0);
        swim.Phases.Should().Be(5);
        swim.Read(0x00, now: 0);
        swim.Phases.Should().Be(4);
        WriteSwitch(swim);
        swim.Write(Phase, 0xB4, now: 0);
        swim.Phases.Should().Be(0);
        swim.Write(Zeroes, 0x40, now: 0);
        swim.Phases.Should().Be(4, "the IWM's lines are outputs");
    }

    /// <summary>
    ///  With no read or write under way the CRC register holds the IWM's three new bits [Three New Bits].
    /// </summary>
    [TestMethod]
    public void TheCrcRegisterSetsUpTheIwm()
    {
        Swim swim = Ism();
        swim.Write(Crc, 0x5F, now: 0);
        swim.IwmSetup.Should().Be(0x40);
        swim.Write(Ones, 0x08, now: 0);
        swim.Write(Crc, 0x80, now: 0);
        swim.IwmSetup.Should().Be(0x40, "with a read or a write under way the register is the CRC's");
        swim.Reset();
        swim.IwmSetup.Should().Be(0);
        swim.IsIsm.Should().BeFalse();
    }

    private static Swim Ism()
    {
        Swim swim = new();
        SelectMode(swim);
        WriteSwitch(swim);
        swim.IsIsm.Should().BeTrue();
        return swim;
    }

    private static void SelectMode(Swim swim)
    {
        swim.Read(0x0D, now: 0);
        swim.Read(0x0F, now: 0);
    }

    private static void WriteSwitch(Swim swim)
    {
        foreach (byte value in (ReadOnlySpan<byte>)[0x57, 0x17, 0x57, 0x57]) { swim.Write(0x0F, value, now: 0); }
    }
}
