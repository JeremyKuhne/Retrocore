// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The IWM's registers against its specification, revision 19 (Apple, 1982).
/// </summary>
[TestClass]
public class IwmTests
{
    /// <summary>
    ///  L6 and L7 choose the register, the data, the status or the handshake, and the data reads all ones while no
    ///  drive is enabled [State register].
    /// </summary>
    [TestMethod]
    public void StateChoosesTheRegister()
    {
        Iwm iwm = new();
        iwm.Read(0x0E, now: 0).Should().Be(0xFF, "no drive is enabled");
        iwm.Read(0x0D, now: 0);
        iwm.Read(0x0E, now: 0).Should().Be(0x80, "status: SENSE high, no drive enabled, mode 0");
        iwm.Sense = false;
        iwm.Read(0x0E, now: 0).Should().Be(0x00);
        iwm.Read(0x0F, now: 0);
        iwm.Read(0x0C, now: 0).Should().Be(0xBF, "handshake: ready, underrun, bits 0-5 ones");
        iwm.Read(0x0E, now: 0).Should().Be(0xFF);
        iwm.Read(0x09, now: 0);
        iwm.Read(0x0E, now: 0).Should().Be(0x00, "the data register, with no pulses");
    }

    /// <summary>
    ///  The mode is written with L6 and L7 set and no drive enabled, and reads in the status register's low five bits.
    /// </summary>
    [TestMethod]
    public void ModeIsWrittenOnlyWithNoDriveEnabled()
    {
        Iwm iwm = new();
        iwm.Read(0x0D, now: 0);
        iwm.Write(0x0F, 0xEF, now: 0);
        iwm.Mode.Should().Be(0x0F);
        iwm.Read(0x0E, now: 0).Should().Be(0x8F);

        iwm.Read(0x09, now: 0);
        iwm.EnabledDrive.Should().Be(1);
        iwm.Write(0x0F, 0x02, now: 0);
        iwm.Mode.Should().Be(0x0F);
        iwm.Read(0x0E, now: 0).Should().Be(0xAF, "bit 5: a drive is enabled");

        iwm.Reset();
        iwm.Mode.Should().Be(0);
        iwm.EnabledDrive.Should().Be(0);
    }

    /// <summary>
    ///  Each phase follows its two addresses, and Drive-Sel chooses the drive.
    /// </summary>
    [TestMethod]
    public void PhasesAndDriveFollowTheirAddresses()
    {
        Iwm iwm = new();
        iwm.Read(0x01, now: 0);
        iwm.Read(0x07, now: 0);
        iwm.Phases.Should().Be(0b1001);
        iwm.Write(0x00, 0, now: 0);
        iwm.Phases.Should().Be(0b1000);
        iwm.Read(0x0B, now: 0);
        iwm.EnabledDrive.Should().Be(0);
        iwm.Read(0x09, now: 0);
        iwm.EnabledDrive.Should().Be(2);
    }

    /// <summary>
    ///  A drive stays enabled for the timer's 2^23 clocks after L Motor-On is cleared, or not at all with the timer
    ///  off [Mode register].
    /// </summary>
    [TestMethod]
    public void TimerHoldsTheDriveEnabled()
    {
        Iwm iwm = new();
        iwm.Read(0x09, now: 100);
        iwm.Read(0x0D, now: 100);
        (iwm.Read(0x08, now: 1000) & 0x20).Should().Be(0x20);
        (iwm.Read(0x0E, now: 1000 + Iwm.TimerClocks - 1) & 0x20).Should().Be(0x20);
        (iwm.Read(0x0E, now: 1000 + Iwm.TimerClocks) & 0x20).Should().Be(0);

        iwm.Write(0x0F, 0x04, now: 20_000_000);
        iwm.Read(0x09, now: 20_000_000);
        (iwm.Read(0x0E, now: 20_000_000) & 0x20).Should().Be(0x20);
        (iwm.Read(0x08, now: 20_000_000) & 0x20).Should().Be(0);
        iwm.EnabledDrive.Should().Be(0);

        // Turning the timer on again does not bring the drive back.
        iwm.Write(0x0F, 0x00, now: 20_000_000);
        iwm.Mode.Should().Be(0);
        iwm.EnabledDrive.Should().Be(0);
    }
}
