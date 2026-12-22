// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Apple3;
using System.Runtime.InteropServices;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Apple III Plus: its frame, its interlaced video and the switch that turns it on, on made-up memory and ROM.
/// </summary>
[TestClass]
public class Apple3PlusTests
{
    private const long LineLength = 912_000;

    // The switches, as $C050-$C057 set them: MIX, PG2, HIRES.
    private const byte Mix = 2;
    private const byte Page2 = 4;
    private const byte Hires = 8;

    /// <summary>
    ///  Verifies the lines of each frame: the III's 262, the Plus's 263, and the 525 of an interlaced pair of fields.
    /// </summary>
    /// <param name="plus">Whether the machine is a Plus.</param>
    /// <param name="interlaced">Whether its switch is on.</param>
    /// <param name="lines">The lines of the first whole frame and the next.</param>
    [TestMethod]
    [DataRow(false, false, new[] { 262, 262 })]
    [DataRow(true, false, new[] { 263, 263 })]
    [DataRow(true, true, new[] { 262, 263 })]
    public void AFrameHasItsLines(bool plus, bool interlaced, int[] lines)
    {
        Apple3Machine machine = Machine(plus);
        machine.Interlaced = interlaced;
        machine.Video.CyclesPerFrame.Should().Be(65 * (plus ? 263 : 262));
        long last = NextFrame(machine);
        for (int frame = 0; frame < 4; frame++)
        {
            long start = NextFrame(machine);
            long expected = lines[frame % 2];
            Math.Round((start - last) / (double)LineLength).Should().Be(expected, "frame {0}", frame);
            last = start;
        }
    }

    /// <summary>
    ///  Verifies the time to the beam's position is when the beam gets there, over fields of both lengths and from
    ///  everywhere in them, and that a position reached a little before is found when asked for.
    /// </summary>
    /// <param name="interlaced">Whether the switch is on.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void TimeToBeamCountsEachFieldsLines(bool interlaced)
    {
        Apple3Machine machine = Machine(plus: true);
        machine.Interlaced = interlaced;
        foreach (int line in new[] { 0, 100, 191, 192, 261, 262 })
        {
            int found = 0;
            long due = machine.Time + machine.TimeToBeam(line, 10);
            while (found < 4)
            {
                machine.StepCycle();
                if (machine.Time < due)
                {
                    (machine.Time + machine.TimeToBeam(line, 10)).Should().Be(due, "line {0}", line);
                    continue;
                }

                machine.Line.Should().Be(line);
                machine.Column.Should().Be(10);
                (machine.Time + machine.TimeToBeam(line, 10, since: machine.Time - due + 1)).Should().Be(due);
                due = machine.Time + machine.TimeToBeam(line, 10);
                found++;
            }
        }
    }

    /// <summary>
    ///  Verifies a position at the end of a frame is found from the start of the next, whichever field ended.
    /// </summary>
    [TestMethod]
    public void TimeToBeamLooksBackIntoTheLastFrame()
    {
        Apple3Machine machine = Machine(plus: true);
        machine.Interlaced = true;
        List<int> lastLines = [];
        for (int frame = 0; frame < 4; frame++)
        {
            NextFrame(machine);
            long since = LineLength;
            int last = machine.TimeToBeam(262, 1, since) <= 0 ? 262 : 261;
            machine.TimeToBeam(last, 1, since).Should().BeInRange(-LineLength, 0);
            lastLines.Add(last);
        }

        // The machine starts in vertical blanking, in the first field.
        lastLines.Should().Equal(262, 261, 262, 261);
    }

    /// <summary>
    ///  Verifies the Plus draws each line on two rows until its switch is on.
    /// </summary>
    /// <param name="scanned">Whether to draw what the beam scanned.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void WithoutInterlaceBothRowsShowTheLine(bool scanned)
    {
        Apple3Machine machine = Machine(plus: true);
        Show(machine, Hires | Mix | Page2);
        FillPages(machine);
        uint[] rows = Rows(machine, scanned);
        rows.Should().HaveCount(384);
        rows[..4].Should().Equal(Lit(1), Lit(1), Lit(3), Lit(3));
        Machine(plus: false).Video.Height.Should().Be(192);
    }

    /// <summary>
    ///  Verifies that with the switch on page 1 shows on both rows of each line, and when the program shows page 2, on
    ///  the lower row, with page 2 above.
    /// </summary>
    /// <param name="page2">Whether the program shows page 2.</param>
    /// <param name="scanned">Whether to draw what the beam scanned.</param>
    [TestMethod]
    [DataRow(false, false)]
    [DataRow(false, true)]
    [DataRow(true, false)]
    [DataRow(true, true)]
    public void InterlaceShowsPageOneBetweenTheLines(bool page2, bool scanned)
    {
        Apple3Machine machine = Machine(plus: true);
        machine.Interlaced = true;
        Show(machine, (byte)(Hires | Mix | (page2 ? Page2 : 0)));
        FillPages(machine);
        Rows(machine, scanned)[..4].Should().Equal(
            page2 ? [Lit(1), Lit(0), Lit(3), Lit(2)] : [Lit(0), Lit(0), Lit(2), Lit(2)]);

        machine.Interlaced = false;
        int shown = page2 ? 1 : 0;
        Rows(machine, scanned)[..4].Should().Equal(Lit(shown), Lit(shown), Lit(shown + 2), Lit(shown + 2));
    }

    /// <summary>
    ///  Verifies Apple II emulation shows the page the program chose on both rows, as its modes ignore FORCPAGE.
    /// </summary>
    [TestMethod]
    public void AppleIIModesIgnoreTheField()
    {
        Apple3Machine machine = Machine(plus: true);
        machine.Interlaced = true;
        Show(machine, Hires | Page2);
        machine.Bus.Write(0xFFE3, 0xFF);
        machine.Bus.Write(0xFFEF, 0x00);
        machine.Bus.AppleIIMode.Should().BeTrue();

        // Page 2, at $4000, lit and page 1, at $2000, clear; then the other way around.
        machine.Bus.Ram[0x2000..0x4000].Fill(0x7F);
        Rows(machine, scanned: true)[..2].Should().Equal(uint.MaxValue, uint.MaxValue);
        machine.Bus.Ram[0x2000..0x4000].Clear();
        machine.Bus.Ram[..0x2000].Fill(0x7F);
        Rows(machine, scanned: true)[..2].Should().Equal(0xFF00_0000, 0xFF00_0000);
    }

    /// <summary>
    ///  Verifies an Apple III has no interlace switch, on the machine or in a launch.
    /// </summary>
    [TestMethod]
    public void OnlyThePlusHasTheSwitch()
    {
        Apple3Machine machine = Machine(plus: false);
        machine.Interlaced = false;
        Action on = () => machine.Interlaced = true;
        on.Should().Throw<InvalidOperationException>();

        Action launch = () => Launch(new() { ["interlace"] = true });
        launch.Should().Throw<ArgumentException>().WithMessage("*iiiplus*");
        Action unknown = () => Launch(new() { ["model"] = "iiie" });
        unknown.Should().Throw<ArgumentException>().WithMessage("*'iiie'*");

        using Apple3DebugTarget target = Launch(new() { ["model"] = "iii" });
        target.Machine.IsPlus.Should().BeFalse();
        target.BeamLines.Should().Be(262);
        target.Hardware().Should().NotContain(row => row.Id == "video");
        Action set = () => target.HardwareAction("video", "setSetting", Interlace(on: true));
        set.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  Verifies a launched Plus: its name, its switch as a setting of its video row, kept in the machine's
    ///  configuration, and its picture's size.
    /// </summary>
    [TestMethod]
    public void TheMachineViewHasTheSwitch()
    {
        using Apple3DebugTarget target = Launch(new() { ["model"] = "iiiplus" });
        target.MachineState()["model"]?.GetValue<string>().Should().Be("Apple III Plus");
        target.Hardware()[0].Name.Should().Be("Apple III Plus");
        target.VideoSize.Should().Be((560, 384));
        target.BeamLines.Should().Be(263);
        Setting(target).Should().BeFalse();

        target.HardwareAction("video", "setSetting", Interlace(on: true));
        target.Machine.Interlaced.Should().BeTrue();
        Setting(target).Should().BeTrue();
        target.RenderVideo().Length.Should().Be(560 * 384 * 4);

        JsonObject saved = MachineConfiguration.Capture(target);
        using Apple3DebugTarget restored = Launch(new() { ["model"] = "iiiplus" });
        MachineConfiguration.Restore(restored, saved).Should().BeEmpty();
        restored.Machine.Interlaced.Should().BeTrue();

        JsonObject wrong = Interlace(on: true);
        wrong["setting"] = "color";
        Action set = () => target.HardwareAction("video", "setSetting", wrong);
        set.Should().Throw<ArgumentException>().WithMessage("*'color'*");
        using Apple3DebugTarget interlaced = Launch(new() { ["model"] = "iiiplus", ["interlace"] = true });
        interlaced.Machine.Interlaced.Should().BeTrue();
    }

    /// <summary>
    ///  Verifies a break on the Plus's last line, which an interlaced picture has every other field, also when the
    ///  switch changes on the way to it.
    /// </summary>
    [TestMethod]
    public void BeamBreaksReachTheLastLine()
    {
        Apple3DebugTarget target = new(Machine(plus: true));
        target.SetBeamBreaks([262 * 65]);
        long first = NextBreak(target);
        long second = NextBreak(target);
        Math.Round((second - first) / (double)LineLength).Should().Be(263);
        target.HardwareAction("video", "setSetting", Interlace(on: true));
        long third = NextBreak(target);
        Math.Round((third - second) / (double)LineLength).Should().Be(525);
        target.HardwareAction("video", "setSetting", Interlace(on: false));
        long fourth = NextBreak(target);
        Math.Round((fourth - third) / (double)LineLength).Should().Be(263);
    }

    private static JsonObject Interlace(bool on) => new()
    {
        ["setting"] = "interlace",
        ["value"] = on
    };

    private static bool? Setting(Apple3DebugTarget target) =>
        target.Hardware().Single(row => row.Id == "video").Settings?.Single().Value;

    private static Apple3DebugTarget Launch(JsonObject args)
    {
        args["sound"] = "off";
        args["roms"] = "sdk";
        return Apple3DebugTarget.Launch(args);
    }

    // Runs to the next beam break, on line 262, and gives when it came.
    private static long NextBreak(Apple3DebugTarget target)
    {
        target.StepCycle();
        while (target.CycleBreak() is null) { target.StepCycle(); }
        target.Machine.Line.Should().Be(262);
        return target.Machine.Time;
    }

    // Runs to the start of the next frame, and gives when it came.
    private static long NextFrame(Apple3Machine machine)
    {
        while (machine.Line == 0) { machine.StepCycle(); }
        while (machine.Line != 0) { machine.StepCycle(); }
        return machine.Time;
    }

    // Lights a dot in each of the first two lines of both pages of 560-dot graphics: dot 0 on page 1's line 0, dot 1 on
    // page 2's, dots 2 and 3 on line 1.
    private static void FillPages(Apple3Machine machine)
    {
        Span<byte> ram = machine.Bus.Ram;
        ram[0x0000] = 1 << 0;
        ram[0x4000] = 1 << 1;
        ram[0x0400] = 1 << 2;
        ram[0x4400] = 1 << 3;
    }

    // A row with one dot lit, as Rows gives it.
    private static uint Lit(int dot) => 1u << dot;

    // Each row's first eight dots as bits, or, when all 560 are alike, that color.
    private static uint[] Rows(Apple3Machine machine, bool scanned)
    {
        if (scanned)
        {
            // The rest of this frame, then two fields, so an interlaced picture has both.
            for (int field = 0; field < 3; field++) { NextFrame(machine); }
        }

        byte[] pixels = new byte[machine.Video.Width * machine.Video.Height * 4];
        machine.Video.Render(pixels, scanned);
        ReadOnlySpan<uint> dots = MemoryMarshal.Cast<byte, uint>(pixels);
        uint[] rows = new uint[machine.Video.Height];
        for (int y = 0; y < rows.Length; y++)
        {
            ReadOnlySpan<uint> row = dots.Slice(y * 560, 560);
            if (!row.ContainsAnyExcept(row[0]))
            {
                rows[y] = row[0];
                continue;
            }

            for (int dot = 0; dot < 8; dot++)
            {
                if (row[dot] == uint.MaxValue) { rows[y] |= 1u << dot; }
            }
        }

        return rows;
    }

    private static void Show(Apple3Machine machine, byte switches)
    {
        for (int i = 0; i < 4; i++)
        {
            machine.Bus.Write((ushort)(0xC050 + (2 * i) + ((switches >> i) & 1)), 0);
        }
    }

    // A machine with clear RAM on a made-up ROM that loops at $F000.
    private static Apple3Machine Machine(bool plus)
    {
        byte[] rom = new byte[0x1000];
        rom[0] = 0x4C;                           // JMP $F000
        rom[2] = 0xF0;
        rom[0xFFC] = 0x00;
        rom[0xFFD] = 0xF0;
        Apple3Machine machine = new(new Apple3Roms(rom, new byte[256]), plus: plus);
        machine.Bus.Ram.Clear();
        return machine;
    }
}
