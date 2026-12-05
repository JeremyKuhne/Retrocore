// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Commodore.Serial;

namespace Retrocore.Tests;

/// <summary>
///  The Commodore serial bus: each line low while any connected device pulls it low.
/// </summary>
[TestClass]
public class SerialBusTests
{
    /// <summary>
    ///  A line stays low until the last device pulling it lets go, and a device that leaves releases its lines and
    ///  changes nothing after.
    /// </summary>
    [TestMethod]
    public void LinesAreLowWhileAnyDevicePullsThem()
    {
        SerialBus bus = new();
        SerialPort computer = bus.Attach();
        SerialPort drive = bus.Attach();
        bus.Low.Should().Be(SerialLines.None);

        computer.Pull(SerialLines.Atn, low: true);
        drive.Pull(SerialLines.Data, low: true);
        computer.Pull(SerialLines.Data, low: true);
        bus.Low.Should().Be(SerialLines.Atn | SerialLines.Data);
        bus.High(SerialLines.Clock).Should().BeTrue();

        computer.Pull(SerialLines.Data, low: false);
        bus.Low.Should().Be(SerialLines.Atn | SerialLines.Data, "the drive still holds DATA");

        bus.Detach(drive);
        bus.Low.Should().Be(SerialLines.Atn, "the drive let go of DATA as it left");
        drive.Pull(SerialLines.Clock, low: true);
        bus.Low.Should().Be(SerialLines.Atn, "a device off the bus pulls nothing");
        bus.Detach(drive);
        bus.Low.Should().Be(SerialLines.Atn);

        SerialPort loose = new();
        loose.Pull(SerialLines.Clock, low: true);
        bus.Detach(loose);
        bus.Low.Should().Be(SerialLines.Atn, "a port that was never attached changes nothing");
    }

    /// <summary>
    ///  Over random attaches, detaches and line changes, the bus reads as the lines of the attached ports combined.
    /// </summary>
    [TestMethod]
    public void LowCombinesTheAttachedPorts()
    {
        SerialBus bus = new();
        List<SerialPort> attached = [];
        List<SerialPort> detached = [];
        Random random = new(1541);
        for (int step = 0; step < 200_000; step++)
        {
            int action = random.Next(100);
            if (action < 5 || attached.Count == 0)
            {
                attached.Add(bus.Attach());
            }
            else if (action < 10)
            {
                SerialPort port = attached[random.Next(attached.Count)];
                bus.Detach(port);
                attached.Remove(port);
                detached.Add(port);
            }
            else if (action < 15 && detached.Count > 0)
            {
                detached[random.Next(detached.Count)].Low = (SerialLines)random.Next(16);
            }
            else if (action < 55)
            {
                attached[random.Next(attached.Count)].Low = (SerialLines)random.Next(16);
            }
            else
            {
                attached[random.Next(attached.Count)].Pull((SerialLines)(1 << random.Next(4)), random.Next(2) == 0);
            }

            SerialLines expected = SerialLines.None;
            foreach (SerialPort port in attached) { expected |= port.Low; }
            if (bus.Low != expected)
            {
                bus.Low.Should().Be(expected, $"step {step}");
            }
        }
    }

    /// <summary>
    ///  A device that samples the lines before another's change on the shared clock reads them as they were, one that
    ///  samples at or after it reads the change, and the bus's levels are the new ones throughout. Several pulls in one
    ///  access are one change, from the lines before the access.
    /// </summary>
    [TestMethod]
    public void SampledSeesTheLinesAsTheyWereAtTheReadTime()
    {
        SerialBus bus = new();
        SerialPort computer = bus.Attach();
        SerialPort drive = bus.Attach();
        SerialPort listener = bus.Attach();
        bus.SampledBy(listener).Should().Be(SerialLines.None, "with no read time a read sees the lines as they are");

        bus.Time = 100;
        computer.Pull(SerialLines.Atn, low: true);
        bus.Time = 200;
        drive.Pull(SerialLines.Data, low: true);
        drive.Pull(SerialLines.Clock, low: true);
        bus.Low.Should().Be(SerialLines.Atn | SerialLines.Data | SerialLines.Clock);

        bus.ReadTime = 150;
        bus.SampledBy(listener).Should().Be(SerialLines.Atn, "the drive's pulls at 200 came after the read");
        bus.ReadTime = 200;
        bus.SampledBy(listener).Should().Be(bus.Low, "a read at the change's time sees it");
        bus.ReadTime = long.MaxValue;
        bus.SampledBy(listener).Should().Be(bus.Low);

        // Another device pulling and letting go of CLK while the drive holds it changes nothing on the bus, so takes
        // no room in the bus's history, which keeps the last few changes.
        SerialPort other = bus.Attach();
        for (int time = 300; time < 310; time++)
        {
            bus.Time = time;
            other.Pull(SerialLines.Clock, low: time % 2 == 0);
        }

        bus.ReadTime = 150;
        bus.SampledBy(listener).Should().Be(SerialLines.Atn, "the pulls that changed nothing were no changes");
    }

    /// <summary>
    ///  A read made before two changes sees the lines as they were before both, not just before the later one.
    /// </summary>
    [TestMethod]
    public void SampledGoesBackPastEveryLaterChange()
    {
        SerialBus bus = new();
        SerialPort computer = bus.Attach();
        SerialPort drive = bus.Attach();
        SerialPort other = bus.Attach();

        bus.Time = 100;
        computer.Pull(SerialLines.Atn, low: true);
        bus.Time = 120;
        drive.Pull(SerialLines.Data, low: true);

        bus.ReadTime = 90;
        bus.SampledBy(other).Should().Be(SerialLines.None, "both changes came after the read");
        bus.ReadTime = 110;
        bus.SampledBy(other).Should().Be(SerialLines.Atn, "only the drive's change came after the read");
    }

    /// <summary>
    ///  The bus keeps its last four changes: a read before all four sees the lines as they were before the oldest,
    ///  and a read older still sees no further back.
    /// </summary>
    [TestMethod]
    public void SampledGoesBackFourChanges()
    {
        SerialBus bus = new();
        SerialPort computer = bus.Attach();
        SerialPort listener = bus.Attach();
        SerialLines[] lines = [SerialLines.Atn, SerialLines.Clock, SerialLines.Data, SerialLines.Srq, SerialLines.Atn];
        for (int change = 0; change < lines.Length; change++)
        {
            bus.Time = 100 * (change + 1);
            computer.Low = lines[change];
        }

        // The changes at 200, 300, 400 and 500 are kept; the one at 100, to ATN, is not.
        bus.ReadTime = 450;
        bus.SampledBy(listener).Should().Be(SerialLines.Srq, "one change came after the read");
        bus.ReadTime = 350;
        bus.SampledBy(listener).Should().Be(SerialLines.Data, "two changes came after the read");
        bus.ReadTime = 250;
        bus.SampledBy(listener).Should().Be(SerialLines.Clock, "three changes came after the read");
        bus.ReadTime = 150;
        bus.SampledBy(listener).Should().Be(SerialLines.Atn, "four changes came after the read");
        bus.ReadTime = 50;
        bus.SampledBy(listener).Should().Be(SerialLines.Atn, "the change at 100 is past what the bus keeps");
    }

    /// <summary>
    ///  A device sees its own pulls at once, as its pins drive the line, even one stamped after its read time, while
    ///  another device's later change stays unseen.
    /// </summary>
    [TestMethod]
    public void SampledIncludesTheReadersOwnPulls()
    {
        SerialBus bus = new();
        SerialPort computer = bus.Attach();
        SerialPort drive = bus.Attach();

        bus.Time = 100;
        computer.Pull(SerialLines.Atn, low: true);
        drive.Pull(SerialLines.Data, low: true);
        bus.ReadTime = 50;
        bus.SampledBy(drive).Should().Be(SerialLines.Data, "the drive's own DATA, but not the 64's ATN");
        bus.SampledBy(computer).Should().Be(SerialLines.Atn, "the 64's own ATN, but not the drive's DATA");
    }

    /// <summary>
    ///  A drive's ATN acknowledge, the XOR gate of ATN and its ATNA that pulls DATA, answers ATN as the line changes:
    ///  another device sampling the bus at the drive's read time, in the microsecond after the change, sees ATN and the
    ///  answer together, and one sampling before the change sees the lines as they were. Drive 8 leaves ATNA clear and
    ///  answers ATN pulled; drive 9 sets ATNA and answers ATN let go.
    /// </summary>
    /// <param name="address">The drive's device number.</param>
    [TestMethod]
    [DataRow(data: 8)]
    [DataRow(data: 9)]
    public void AtnAcknowledgeAnswersAsAtnChanges(int address)
    {
        SerialBus bus = new();
        SerialPort computer = bus.Attach();
        SerialPort listener = bus.Attach();
        Cbm1541 drive = new(AtnaRoms(), bus, address);
        bool atna = address == 9;
        DriveClock clock = new(bus, drive);
        clock.Settle();
        bus.Low.Should().Be(atna ? SerialLines.Data : SerialLines.None, "drive 9's gate answers ATN released");

        // Each change lands between one access and the next sample, so the next microsecond sees it.
        for (int change = 0; change < 2; change++)
        {
            bool held = change == 0;
            bus.Time = clock.Access + 200;
            computer.Pull(SerialLines.Atn, held);
            SerialLines atn = held ? SerialLines.Atn : SerialLines.None;
            SerialLines expected = atn | (held == atna ? SerialLines.None : SerialLines.Data);
            clock.Step();
            string atnChange = held ? "pulled" : "let go";
            bus.SampledBy(listener).Should().Be(expected, $"the gate answers ATN {atnChange} at once");
            bus.ReadTime = clock.Access - 1_200;
            bus.SampledBy(listener).Should().NotBe(expected, "a sample before the change sees the lines as they were");
            (drive.Via1.PortBInput & 0x81).Should().Be(
                (held ? 0x80 : 0) | ((expected & SerialLines.Data) != 0 ? 0x01 : 0),
                "the drive sees its own answer with ATN");
        }
    }

    /// <summary>
    ///  Two drives, both with ATNA clear, each see ATN pulled and DATA held by the gates together, in the microsecond
    ///  whose sample follows the change, whichever runs first; a change after the sample neither sees until the next.
    /// </summary>
    /// <param name="eightFirst">Whether drive 8 runs before drive 10 in each microsecond.</param>
    [TestMethod]
    [DataRow(data: true)]
    [DataRow(data: false)]
    public void DrivesSeeAtnAndItsAcknowledgeTogether(bool eightFirst)
    {
        SerialBus bus = new();
        SerialPort computer = bus.Attach();
        Cbm1541Roms roms = AtnaRoms();
        Cbm1541 eight = new(roms, bus, 8);
        Cbm1541 ten = new(roms, bus, 10);
        DriveClock clock = new(bus, eightFirst ? [eight, ten] : [ten, eight]);
        clock.Settle();
        bus.Low.Should().Be(SerialLines.None, "with ATN released and both ATNAs clear, nothing holds DATA");

        bus.Time = clock.Access + 200;
        computer.Pull(SerialLines.Atn, low: true);
        clock.Step();
        (eight.Via1.PortBInput & 0x81).Should().Be(0x81, "drive 8 sees ATN and DATA held together");
        (ten.Via1.PortBInput & 0x81).Should().Be(0x81, "drive 10 sees ATN and DATA held together");

        clock.Step();
        bus.Time = clock.Access + 700;
        computer.Pull(SerialLines.Atn, low: false);
        clock.Step();
        (eight.Via1.PortBInput & 0x81).Should().Be(0x81, "ATN let go after the sample is not seen yet");
        (ten.Via1.PortBInput & 0x81).Should().Be(0x81);
        clock.Step();
        (eight.Via1.PortBInput & 0x81).Should().Be(0, "both see ATN let go and DATA released together");
        (ten.Via1.PortBInput & 0x81).Should().Be(0);
    }

    // Runs drives as C64Machine.StepDisks does, a microsecond being 1,000 on the bus's clock: each drive's access lands
    // at the end of its microsecond, and its port samples the bus 500 before.
    private sealed class DriveClock(SerialBus bus, params Cbm1541[] drives)
    {
        public long Access { get; private set; }

        public void Step()
        {
            Access += 1_000;
            bus.Time = Access;
            bus.ReadTime = Access - 500;
            foreach (Cbm1541 drive in drives) { drive.StepCycle(); }
        }

        // The reset's 7 cycles and the ROM's 18 come to 25; past them each drive waits with ATNA set or clear.
        public void Settle()
        {
            for (int cycle = 0; cycle < 40; cycle++) { Step(); }
        }
    }

    // A drive ROM that sets VIA 1's port B's directions, ATNA from the device number's low jumper (set on drives 9 and
    // 11), and waits.
    private static Cbm1541Roms AtnaRoms()
    {
        byte[] high = new byte[0x2000];
        byte[] program =
        [
            0xA9, 0x1A,         // LDA #$1A
            0x8D, 0x02, 0x18,   // STA $1802      PB1, PB3 and PB4 out
            0xAD, 0x00, 0x18,   // LDA $1800
            0x29, 0x20,         // AND #$20       the jumper on PB5
            0x4A,               // LSR            to PB4, ATNA
            0x8D, 0x00, 0x18,   // STA $1800
            0x4C, 0x0E, 0xE0    // JMP *
        ];

        program.CopyTo(high, 0);
        high[0x1FFC] = 0x00;
        high[0x1FFD] = 0xE0;
        return new(new byte[0x2000], high);
    }

    /// <summary>
    ///  Moving the clock back keeps the reads ordered against the changes as they were.
    /// </summary>
    [TestMethod]
    public void RebaseKeepsTheOrder()
    {
        SerialBus bus = new();
        SerialPort computer = bus.Attach();
        SerialPort listener = bus.Attach();
        bus.Time = 1_000;
        computer.Pull(SerialLines.Atn, low: true);
        bus.ReadTime = 999;
        bus.Rebase(900);
        bus.Time.Should().Be(100);
        bus.ReadTime.Should().Be(99);
        bus.SampledBy(listener).Should().Be(SerialLines.None, "the read still comes before the change");
        bus.ReadTime = 100;
        bus.SampledBy(listener).Should().Be(SerialLines.Atn);

        // As far back as the clock goes, the change moves with it.
        bus.ReadTime = long.MaxValue;
        bus.Rebase(long.MaxValue);
        bus.ReadTime.Should().Be(long.MaxValue, "no read time stays none");
        bus.ReadTime = 99 - long.MaxValue;
        bus.SampledBy(listener).Should().Be(SerialLines.None, "the read still comes before the change");
        bus.ReadTime = 100 - long.MaxValue;
        bus.SampledBy(listener).Should().Be(SerialLines.Atn, "the read comes at the change, moved back with the clock");
    }
}
