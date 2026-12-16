// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Coco;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The CoCo 3's GIME: its timer, its interrupt sources and when each fires, how <c>$FF92</c> and <c>$FF93</c>
///  acknowledge them, and its registers' unreadable bits, against MAME's <c>gime.cpp</c> and <c>coco3.cpp</c>, but
///  for the keyboard interrupt, which follows PIA 0's strobed rows as the GIME's input pins see them; the slow timer,
///  which counts lines as they start, the horizontal sync Tandy's service manual names as its input, where MAME times
///  line lengths from the write; and the 1987 GIME's timer, which MAME has only in a branch it never takes.
/// </summary>
[TestClass]
public class CocoGimeTests
{
    private const byte Floating = 0xA5;

    /// <summary>
    ///  At the slow input the timer counts lines, underflowing every value plus two lines on the 1986 GIME and plus
    ///  one on the 1987 GIME, from the line after the load, then reloads; each underflow toggles the blink.
    /// </summary>
    /// <param name="revision">The GIME.</param>
    /// <param name="value">The 12-bit value.</param>
    [TestMethod]
    [DataRow(CocoGimeRevision.Gime1986, 1)]
    [DataRow(CocoGimeRevision.Gime1986, 5)]
    [DataRow(CocoGimeRevision.Gime1986, 0x105)]
    [DataRow(CocoGimeRevision.Gime1987, 1)]
    [DataRow(CocoGimeRevision.Gime1987, 5)]
    [DataRow(CocoGimeRevision.Gime1987, 0x105)]
    public void SlowTimerUnderflowsEveryValuePlusTheRevisionsOffsetInLines(CocoGimeRevision revision, int value)
    {
        CocoGime gime = new(revision);
        int period = value + (revision == CocoGimeRevision.Gime1986 ? 2 : 1);
        gime.Write(0xFF92, CocoGime.TimerInterrupt);
        Load(gime, value);
        gime.TimerCount.Should().Be(period);
        gime.Read(0xFF92, Floating);

        // The load's own cycle does not count, even when a line starts in it.
        gime.Tick(2, lineStarted: true);
        gime.TimerCount.Should().Be(period);

        bool blink = gime.Blink;
        for (int line = 1; line <= 3 * period; line++)
        {
            gime.Tick(2, lineStarted: false);
            gime.PendingIrq.Should().Be(0, "only lines count at the slow input");
            gime.Tick(2, lineStarted: true);
            bool underflow = line % period == 0;
            gime.Read(0xFF92, Floating).Should().Be(underflow ? CocoGime.TimerInterrupt : (byte)0, $"line {line}");
            if (underflow) { blink = !blink; }
            gime.Blink.Should().Be(blink);
        }
    }

    /// <summary>
    ///  At the fast input the timer counts 279 ns ticks, two each time unit, and a count carries past each reload, so
    ///  underflows keep their spacing within a cycle.
    /// </summary>
    /// <param name="revision">The GIME.</param>
    /// <param name="value">The 12-bit value.</param>
    [TestMethod]
    [DataRow(CocoGimeRevision.Gime1986, 1)]
    [DataRow(CocoGimeRevision.Gime1986, 2)]
    [DataRow(CocoGimeRevision.Gime1986, 0xFFF)]
    [DataRow(CocoGimeRevision.Gime1987, 1)]
    [DataRow(CocoGimeRevision.Gime1987, 2)]
    [DataRow(CocoGimeRevision.Gime1987, 0xFFF)]
    public void FastTimerCountsTwoTicksEachTimeUnit(CocoGimeRevision revision, int value)
    {
        CocoGime gime = new(revision);
        int period = value + (revision == CocoGimeRevision.Gime1986 ? 2 : 1);
        gime.Write(0xFF91, 0x20);
        gime.Write(0xFF92, CocoGime.TimerInterrupt);
        Load(gime, value);
        gime.Read(0xFF92, Floating);
        gime.Tick(1, lineStarted: false);
        gime.TimerCount.Should().Be(period, "the load's own cycle does not count");

        for (int unit = 1; unit <= 3 * period; unit++)
        {
            gime.Tick(1, lineStarted: unit % CocoTiming.UnitsPerLine == 0);
            bool underflow = (2 * unit / period) != (2 * (unit - 1) / period);
            gime.Read(0xFF92, Floating).Should().Be(underflow ? CocoGime.TimerInterrupt : (byte)0, $"unit {unit}");
        }
    }

    /// <summary>
    ///  Only a write to <c>$FF94</c>, or a change of INIT1's input select, loads the timer; <c>$FF95</c> waits for the
    ///  next load, and a reload takes the registers as they are then.
    /// </summary>
    [TestMethod]
    public void OnlyFF94OrTheInputSelectLoadsTheTimer()
    {
        CocoGime gime = new();
        gime.Write(0xFF95, 10);
        gime.TimerCount.Should().Be(0, "$FF95 alone does not start it");
        gime.Write(0xFF94, 0);
        gime.TimerCount.Should().Be(12);

        gime.Tick(1, lineStarted: true);
        gime.Tick(1, lineStarted: true);
        gime.TimerCount.Should().Be(11);
        gime.Write(0xFF95, 3);
        gime.TimerCount.Should().Be(11, "$FF95 waits for the next load");

        gime.Write(0xFF91, 0x01);
        gime.TimerCount.Should().Be(11, "the task select does not load it");
        gime.Write(0xFF91, 0x21);
        gime.TimerCount.Should().Be(5, "changing the input select loads it");
        gime.Tick(1, lineStarted: false);
        gime.Tick(1, lineStarted: false);
        gime.TimerCount.Should().Be(3);
        gime.Write(0xFF91, 0x21);
        gime.TimerCount.Should().Be(3, "writing the same input select does not");
        gime.Tick(1, lineStarted: false);
        gime.TimerCount.Should().Be(1, "nor holds the next cycle as a load does");

        gime.Write(0xFF95, 7);
        gime.Tick(1, lineStarted: false);
        gime.TimerCount.Should().Be(8, "it reloads with the registers as they are at the underflow, 9, and counts on");
        gime.Write(0xFF94, 0xF1);
        gime.TimerCount.Should().Be(0x107 + 2, "$FF94's high four bits are unused");
    }

    /// <summary>
    ///  A value of zero stops the timer, written or reloaded; then changing the timer's enable in <c>$FF92</c> or
    ///  <c>$FF93</c> raises its interrupt, as MAME has it, and a running timer's does not.
    /// </summary>
    [TestMethod]
    public void ZeroStopsTheTimerAndTogglingAStoppedTimersEnableRaisesIt()
    {
        CocoGime gime = new();
        gime.Write(0xFF92, CocoGime.TimerInterrupt);
        gime.PendingIrq.Should().Be(CocoGime.TimerInterrupt, "the stopped timer's enable changed");
        gime.Read(0xFF92, Floating);
        gime.Write(0xFF93, CocoGime.TimerInterrupt);
        gime.PendingIrq.Should().Be(CocoGime.TimerInterrupt, "a raise pends in each register that enables it");
        gime.PendingFirq.Should().Be(CocoGime.TimerInterrupt);
        gime.Read(0xFF92, Floating);
        gime.Read(0xFF93, Floating);
        gime.Write(0xFF92, CocoGime.TimerInterrupt | CocoGime.HorizontalBorderInterrupt);
        gime.PendingIrq.Should().Be(0, "the timer's enable did not change");

        for (int line = 0; line < 600; line++) { gime.Tick(2, lineStarted: true); }
        gime.PendingIrq.Should().Be(0, "a stopped timer does not count");

        Load(gime, 1);
        gime.Write(0xFF95, 0);
        gime.Write(0xFF92, CocoGime.HorizontalBorderInterrupt);
        gime.Write(0xFF92, CocoGime.TimerInterrupt);
        gime.PendingIrq.Should().Be(0, "a running timer's enable raises nothing");
        for (int line = 0; line < 4; line++) { gime.Tick(2, lineStarted: true); }
        gime.Read(0xFF92, Floating).Should().Be(CocoGime.TimerInterrupt);
        gime.TimerCount.Should().Be(0, "the reload took $FF95's zero");
        for (int line = 0; line < 600; line++) { gime.Tick(2, lineStarted: true); }
        gime.PendingIrq.Should().Be(0);
    }

    /// <summary>
    ///  Reading <c>$FF92</c> or <c>$FF93</c> returns its pending sources and clears only them; a peek clears nothing;
    ///  writing either clears the pending sources it no longer enables; and a source neither enables is lost.
    /// </summary>
    [TestMethod]
    public void ReadingOrDisablingAcknowledges()
    {
        CocoGime gime = new();
        Load(gime, 100);
        gime.Write(0xFF92, 0x3F);
        gime.Write(0xFF93, CocoGime.KeyboardInterrupt | CocoGime.SerialInterrupt);
        gime.Raise(CocoGime.KeyboardInterrupt);
        gime.Raise(CocoGime.CartridgeInterrupt);
        gime.Raise(CocoGime.SerialInterrupt);
        gime.Peek(0xFF92, Floating).Should().Be(0x07);
        gime.Peek(0xFF93, Floating).Should().Be(0x06);

        gime.Read(0xFF92, Floating).Should().Be(0x07, "the unused bits read zero");
        gime.Read(0xFF92, Floating).Should().Be(0);
        gime.Read(0xFF93, Floating).Should().Be(0x06, "reading $FF92 leaves the FIRQ sources");

        gime.Raise(CocoGime.KeyboardInterrupt);
        gime.Raise(CocoGime.CartridgeInterrupt);
        gime.Write(0xFF92, CocoGime.CartridgeInterrupt);
        gime.PendingIrq.Should().Be(CocoGime.CartridgeInterrupt, "disabling the keyboard acknowledged it");
        gime.PendingFirq.Should().Be(CocoGime.KeyboardInterrupt);
        gime.Write(0xFF92, 0x3F);
        gime.PendingIrq.Should().Be(CocoGime.CartridgeInterrupt, "enabling does not bring back what was cleared");

        gime.Write(0xFF92, 0);
        gime.Write(0xFF93, 0);
        gime.Raise(CocoGime.VerticalBorderInterrupt);
        gime.Write(0xFF92, CocoGime.VerticalBorderInterrupt);
        gime.PendingIrq.Should().Be(0, "a source raised while disabled is lost");
    }

    /// <summary>
    ///  INIT0's IEN and FEN gate the pending sources onto IRQ and FIRQ without changing them, and the bus adds PIA 0's
    ///  outputs to IRQ and PIA 1's to FIRQ.
    /// </summary>
    [TestMethod]
    public void Init0GatesThePendingSourcesOntoTheCpusLines()
    {
        CocoMachine machine = Blank();
        CocoBus bus = machine.Bus;
        CocoGime gime = Gime(bus);
        gime.Write(0xFF92, CocoGime.CartridgeInterrupt);
        gime.Write(0xFF93, CocoGime.CartridgeInterrupt);
        gime.Raise(CocoGime.CartridgeInterrupt);
        bus.InterruptRequested.Should().BeFalse("IEN is off");
        bus.FastInterruptRequested.Should().BeFalse("FEN is off");

        gime.Write(0xFF90, 0x20);
        bus.InterruptRequested.Should().BeTrue();
        bus.FastInterruptRequested.Should().BeFalse();
        gime.Write(0xFF90, 0x10);
        bus.InterruptRequested.Should().BeFalse();
        bus.FastInterruptRequested.Should().BeTrue();
        gime.Write(0xFF90, 0x30);
        gime.Read(0xFF92, Floating);
        bus.InterruptRequested.Should().BeFalse("reading $FF92 released IRQ");
        bus.FastInterruptRequested.Should().BeTrue();
        gime.Read(0xFF93, Floating);
        bus.FastInterruptRequested.Should().BeFalse();

        // PIA 0's field sync interrupt (CB1) drives IRQ beside the GIME's, and PIA 1's CART interrupt FIRQ.
        bus.Write(0xFF03, 0x05);
        bus.Pia0.CB1 = true;
        bus.Pia0.CB1 = false;
        bus.InterruptRequested.Should().BeTrue();
        bus.Read(0xFF02);
        bus.InterruptRequested.Should().BeFalse();
        bus.Write(0xFF23, 0x07);
        bus.Pia1.CB1 = false;
        bus.Pia1.CB1 = true;
        bus.FastInterruptRequested.Should().BeTrue();
        bus.Read(0xFF22);
        bus.FastInterruptRequested.Should().BeFalse();
    }

    /// <summary>
    ///  The horizontal border interrupt fires as each line starts, when HS rises, not when HS falls eight units before.
    /// </summary>
    [TestMethod]
    public void HorizontalBorderFiresAsEachLineStarts()
    {
        CocoMachine machine = Blank();
        CocoBus bus = machine.Bus;
        CocoGime gime = Gime(bus);
        Coco3Video video = bus.RequireCoco3Video();
        video.Reset();
        gime.Write(0xFF92, CocoGime.HorizontalBorderInterrupt);
        for (int line = 0; line < CocoTiming.Coco3LinesPerField + 2; line++)
        {
            for (int unit = 1; unit < CocoTiming.UnitsPerLine; unit++)
            {
                bus.Tick(1);
                if (unit == CocoTiming.UnitsPerLine - 8) { video.HorizontalSync.Should().BeFalse(); }
                gime.PendingIrq.Should().Be(0, $"line {line} unit {unit}");
            }

            bus.Tick(1);
            video.HorizontalSync.Should().BeTrue();
            gime.Read(0xFF92, Floating).Should().Be(CocoGime.HorizontalBorderInterrupt, $"line {line + 1} starts");
        }
    }

    /// <summary>
    ///  The vertical border interrupt fires once a field, 21 units into the first line of the bottom border, or 13 in
    ///  the 40 and 80-column widths; the compatible mode is never wide.
    /// </summary>
    /// <param name="init0">INIT0.</param>
    /// <param name="resolution"><c>$FF99</c>.</param>
    /// <param name="bottom">The first line of the bottom border.</param>
    /// <param name="unit">The unit within it.</param>
    [TestMethod]
    [DataRow(0x00, 0x00, 25 + 192, 21)]
    [DataRow(0x00, 0x04, 25 + 192, 13)]
    [DataRow(0x00, 0x15, 25 + 192, 13)]
    [DataRow(0x00, 0x1E, 25 + 192, 13)]
    [DataRow(0x00, 0x10, 25 + 192, 21)]
    [DataRow(0x80, 0x04, 25 + 192, 21)]
    [DataRow(0x00, 0x20, 23 + 200, 21)]
    [DataRow(0x00, 0x64, 8 + 225, 13)]
    public void VerticalBorderFiresInTheFirstBottomBorderLine(int init0, int resolution, int bottom, int unit)
    {
        CocoMachine machine = Blank();
        CocoBus bus = machine.Bus;
        CocoGime gime = Gime(bus);
        gime.Write(0xFF90, (byte)init0);
        gime.Write(0xFF99, (byte)resolution);
        gime.Write(0xFF92, CocoGime.VerticalBorderInterrupt);
        bus.RequireCoco3Video().Reset();
        int at = (bottom * CocoTiming.UnitsPerLine) + unit;
        for (int field = 0; field < 2; field++)
        {
            bus.Tick(at - 1);
            gime.Read(0xFF92, Floating).Should().Be(0, $"field {field}: one unit before");
            bus.Tick(1);
            gime.Read(0xFF92, Floating).Should().Be(CocoGime.VerticalBorderInterrupt, $"field {field}");
            bus.Tick((CocoTiming.Coco3LinesPerField * CocoTiming.UnitsPerLine) - at);
            gime.PendingIrq.Should().Be(0, "once a field");
        }
    }

    /// <summary>
    ///  The GIME's field is 263 lines, one more than the VDG's 262; FS falls in line 245 and rises in line 249, each at
    ///  the vertical border interrupt's unit, 21 or 13 in the wide widths.
    /// </summary>
    /// <param name="resolution"><c>$FF99</c>.</param>
    /// <param name="unit">The unit FS changes at.</param>
    [TestMethod]
    [DataRow(0x00, 21)]
    [DataRow(0x15, 13)]
    public void GimeFieldIs263LinesWithFieldSyncAtTheBorderPoint(int resolution, int unit)
    {
        CocoMachine machine = Blank();
        CocoBus bus = machine.Bus;
        Gime(bus).Write(0xFF99, (byte)resolution);
        Coco3Video video = bus.RequireCoco3Video();
        video.Reset();
        video.CyclesPerFrame.Should().Be(263 * CocoTiming.CyclesPerLine);
        for (int field = 0; field < 2; field++)
        {
            int fall = (245 * CocoTiming.UnitsPerLine) + unit;
            int rise = (249 * CocoTiming.UnitsPerLine) + unit;
            bus.Tick(fall - 1);
            video.FieldSync.Should().BeTrue();
            bus.Tick(1);
            video.FieldSync.Should().BeFalse($"FS falls at line 245 unit {unit}");
            bus.Tick(rise - fall - 1);
            video.FieldSync.Should().BeFalse();
            bus.Tick(1);
            video.FieldSync.Should().BeTrue($"FS rises at line 249 unit {unit}");
            video.Fields.Should().Be(field);
            bus.Tick((263 * CocoTiming.UnitsPerLine) - rise - 1);
            video.Fields.Should().Be(field);
            bus.Tick(1);
            video.Fields.Should().Be(field + 1, "the field is 263 lines");
            video.FieldSync.Should().BeTrue();
        }
    }

    /// <summary>
    ///  The CoCo 2's VDG keeps its 262-line field, with FS falling as line 216 starts and rising as the field ends.
    /// </summary>
    [TestMethod]
    public void VdgFieldStays262Lines()
    {
        CocoMachine machine = new(new() { Model = CocoModel.Coco2 }, CocoRoms.ForCoco12(new byte[0x2000], []));
        CocoBus bus = machine.Bus;
        CocoVideo video = bus.RequireVideo();
        video.Reset();
        video.CyclesPerFrame.Should().Be(262 * CocoTiming.CyclesPerLine);
        bus.Tick((216 * CocoTiming.UnitsPerLine) - 1);
        video.FieldSync.Should().BeTrue();
        bus.Tick(1);
        video.FieldSync.Should().BeFalse();
        bus.Tick((46 * CocoTiming.UnitsPerLine) - 1);
        video.FieldSync.Should().BeFalse();
        video.Fields.Should().Be(0);
        bus.Tick(1);
        video.FieldSync.Should().BeTrue();
        video.Fields.Should().Be(1);
    }

    /// <summary>
    ///  The keyboard interrupt fires as PIA 0's seven rows, seen as one line, first go low: a key in a strobed column,
    ///  or a joystick button. Another key while one is down does not fire it again, nor does a key in a column not
    ///  strobed until its column is.
    /// </summary>
    [TestMethod]
    public void KeyboardFiresAsTheRowsFirstGoLow()
    {
        CocoMachine machine = Blank();
        CocoBus bus = machine.Bus;
        CocoGime gime = Gime(bus);
        gime.Write(0xFF92, CocoGime.KeyboardInterrupt);

        // Port B drives the columns: all of them low.
        bus.Write(0xFF03, 0x00);
        bus.Write(0xFF02, 0xFF);
        bus.Write(0xFF03, 0x04);
        bus.Write(0xFF02, 0x00);
        bus.Tick(2);
        gime.Read(0xFF92, Floating).Should().Be(0, "no key is down");

        bus.Keyboard.Set(CocoKey.A, pressed: true);
        bus.Tick(2);
        gime.Read(0xFF92, Floating).Should().Be(CocoGime.KeyboardInterrupt, "A's row went low");
        bus.Keyboard.Set(CocoKey.H, pressed: true);
        bus.Tick(2);
        gime.Read(0xFF92, Floating).Should().Be(0, "H's row fell while A's was low");
        bus.Keyboard.Set(CocoKey.A, pressed: false);
        bus.Keyboard.Set(CocoKey.H, pressed: false);
        bus.Tick(2);
        gime.Read(0xFF92, Floating).Should().Be(0, "releasing raises nothing");
        bus.Keyboard.Set(CocoKey.H, pressed: true);
        bus.Tick(2);
        gime.Read(0xFF92, Floating).Should().Be(CocoGime.KeyboardInterrupt);
        bus.Keyboard.Set(CocoKey.H, pressed: false);

        // A, in column 1, with only column 0 strobed, then column 1.
        bus.Write(0xFF02, 0xFE);
        bus.Keyboard.Set(CocoKey.A, pressed: true);
        bus.Tick(2);
        gime.Read(0xFF92, Floating).Should().Be(0, "A's column is not strobed");
        bus.Write(0xFF02, 0xFD);
        gime.Read(0xFF92, Floating).Should().Be(CocoGime.KeyboardInterrupt, "strobing A's column");
        bus.Keyboard.Set(CocoKey.A, pressed: false);
        bus.Tick(2);

        bus.Joysticks.SetButton(left: false, second: false, pressed: true);
        bus.Tick(2);
        gime.Read(0xFF92, Floating).Should().Be(CocoGime.KeyboardInterrupt, "a joystick button pulls a row low");
    }

    /// <summary>
    ///  A ROM pack ties CART to Q, which raises the cartridge interrupt; the serial input's bit is ready for a device
    ///  to raise.
    /// </summary>
    [TestMethod]
    public void CartridgeAndSerialSources()
    {
        CocoMachine machine = Blank();
        CocoBus bus = machine.Bus;
        CocoGime gime = Gime(bus);
        gime.Write(0xFF93, CocoGime.CartridgeInterrupt | CocoGime.SerialInterrupt);
        bus.Tick(2);
        bus.Tick(2);
        gime.PendingFirq.Should().Be(0, "no cartridge");

        bus.Cartridge = new([0x12], autostart: false);
        bus.Tick(2);
        bus.Tick(2);
        gime.PendingFirq.Should().Be(0, "this pack leaves CART alone");
        bus.Cartridge = new([0x12]);
        bus.Tick(2);
        bus.Tick(2);
        gime.Read(0xFF93, Floating).Should().Be(CocoGime.CartridgeInterrupt);
        bus.Cartridge = null;

        gime.Raise(CocoGime.SerialInterrupt);
        gime.Read(0xFF93, Floating).Should().Be(CocoGime.SerialInterrupt);
    }

    /// <summary>
    ///  Only <c>$FF92</c> and <c>$FF93</c> read back of <c>$FF90-$FF9F</c>; the MMU's and palette's registers read their
    ///  six bits under the floating bus's top two; and <c>$FFC0-$FFDF</c> reads the floating bus.
    /// </summary>
    [TestMethod]
    public void UnreadableRegistersAndBitsReadTheFloatingBus()
    {
        CocoMachine machine = Blank();
        CocoBus bus = machine.Bus;
        CocoGime gime = Gime(bus);
        byte floating = bus.Read(0xFF91);
        for (ushort address = 0xFF90; address < 0xFFA0; address++)
        {
            if (address is 0xFF92 or 0xFF93) { continue; }
            gime.Write(address, 0x5A);
            gime.Read(address, Floating).Should().Be(Floating, $"${address:X4}");
            bus.Read(address).Should().Be(floating, $"${address:X4}");
        }

        gime.Write(0xFFA3, 0xFF);
        gime.Read(0xFFA3, 0x00).Should().Be(0x3F);
        gime.Read(0xFFA3, 0xC0).Should().Be(0xFF);
        gime.Write(0xFFB1, 0xFF);
        gime.Read(0xFFB1, 0x40).Should().Be(0x7F, "as POKE &HFFB1,255:PRINT PEEK(&HFFB1) shows 127");
        gime.Write(0xFFB1, 0x00);
        gime.Read(0xFFB1, 0x40).Should().Be(0x40);
        bus.Read(0xFFC5).Should().Be(floating);
        bus.Read(0xFFDF).Should().Be(floating);
    }

    /// <summary>
    ///  With the MMU off the address space is blocks <c>$38-$3F</c>; on, each task's eight registers map it, and
    ///  INIT1 bit 0 picks the task; the constant page keeps <c>$FE00-$FEFF</c> in block <c>$3F</c> whatever is mapped;
    ///  and blocks <c>$3C-$3F</c> are ROM, by the ROM map, until the SAM's TY selects all RAM.
    /// </summary>
    [TestMethod]
    public void MmuConstantPageAndRomMap()
    {
        byte[] rom = new byte[CocoRoms.Coco3Size];
        for (int page = 0; page < 4; page++) { rom[page * 0x2000] = (byte)(0xC0 + page); }
        CocoMachine machine = new(new() { Model = CocoModel.Coco3 }, CocoRoms.ForCoco3(rom));
        CocoBus bus = machine.Bus;
        CocoGime gime = Gime(bus);
        for (int block = 0; block < 64; block++) { bus.Ram[(block * 0x2000) & (bus.Ram.Length - 1)] = (byte)block; }

        // 128 KB: blocks $30-$3F are its RAM, and lower blocks repeat it.
        gime.Write(0xFF90, 0x02);
        bus.Read(0x0000).Should().Be(0x38);
        bus.Read(0x8000).Should().Be(0xC0, "the 32 KB internal ROM");
        bus.Read(0xC000).Should().Be(0xC2);
        gime.Write(0xFF90, 0x00);
        bus.Read(0x8000).Should().Be(0xC0, "the 16 KB internal ROM");
        bus.Read(0xC000).Should().NotBe(0xC2, "the cartridge's half, and no cartridge");
        bus.Sam.Write(0xFFDF);
        bus.Read(0x8000).Should().Be(0x3C, "TY selects all RAM");
        bus.Sam.Write(0xFFDE);

        gime.Write(0xFF90, 0x42);
        gime.Write(0xFFA0, 0x31);
        gime.Write(0xFFA8, 0x32);
        gime.Write(0xFFA4, 0x3E);
        bus.Read(0x0000).Should().Be(0x31, "task 0's first register");
        bus.Read(0x8000).Should().Be(0xC0, "block $3E is ROM; the address's page, not the block, picks its 8 KB");
        gime.Write(0xFF91, 0x01);
        bus.Read(0x0000).Should().Be(0x32, "task 1's");
        gime.Write(0xFF91, 0x00);

        gime.Write(0xFFA7, 0x30);
        bus.Write(0xFE00, 0x77);
        bus.Read(0xFE00).Should().Be(0x77, "block $30 is mapped there");
        bus.Ram[0x1E00].Should().Be(0x77);
        gime.Write(0xFF90, 0x4A);
        bus.Write(0xFE00, 0x99);
        bus.Ram[0x1E00 + (0x0F * 0x2000)].Should().Be(0x99, "the constant page is block $3F's");
        bus.Read(0xFE00).Should().Be(0x99);
        bus.Write(0xFD00, 0x55);
        bus.Ram[0x1D00].Should().Be(0x55, "below it, still block $30");
    }

    /// <summary>
    ///  End to end, a 6809 program takes the GIME's timer on IRQ and its horizontal border on FIRQ, acknowledging each
    ///  by reading its register: a FIRQ every line, and an IRQ every five lines plus the revision's offset.
    /// </summary>
    /// <param name="revision">The GIME.</param>
    [TestMethod]
    [DataRow(CocoGimeRevision.Gime1986)]
    [DataRow(CocoGimeRevision.Gime1987)]
    public void ProgramTakesTheTimerOnIrqAndTheBorderOnFirq(CocoGimeRevision revision)
    {
        byte[] rom = new byte[CocoRoms.Coco3Size];
        byte[] program =
        [
            0x10, 0xCE, 0x40, 0x00,     // LDS #$4000
            0x86, 0x32,                 // LDA #$32: IEN, FEN, 32 KB internal ROM, the MMU off
            0xB7, 0xFF, 0x90,           // STA $FF90
            0x86, 0x05,                 // LDA #5
            0xB7, 0xFF, 0x95,           // STA $FF95
            0x7F, 0xFF, 0x94,           // CLR $FF94: loads 5
            0x86, 0x20,                 // LDA #$20
            0xB7, 0xFF, 0x92,           // STA $FF92: the timer on IRQ
            0x86, 0x10,                 // LDA #$10
            0xB7, 0xFF, 0x93,           // STA $FF93: the horizontal border on FIRQ
            0xB6, 0xFF, 0x92,           // LDA $FF92
            0xB6, 0xFF, 0x93,           // LDA $FF93
            0x1C, 0xAF,                 // ANDCC #$AF
            0x20, 0xFE                  // BRA *
        ];

        program.CopyTo(rom, 0);
        byte[] irq = [0xB6, 0xFF, 0x92, 0x7C, 0x30, 0x00, 0x3B];    // LDA $FF92, INC $3000, RTI
        byte[] firq = [0xB6, 0xFF, 0x93, 0x7C, 0x30, 0x01, 0x3B];   // LDA $FF93, INC $3001, RTI
        irq.CopyTo(rom, 0x100);
        firq.CopyTo(rom, 0x200);
        rom[0x7FF6] = 0x82;
        rom[0x7FF7] = 0x00;
        rom[0x7FF8] = 0x81;
        rom[0x7FF9] = 0x00;
        rom[0x7FFE] = 0x80;
        rom[0x7FFF] = 0x00;

        CocoMachine machine = new(new() { Model = CocoModel.Coco3, GimeRevision = revision }, CocoRoms.ForCoco3(rom));
        machine.Bus.Write(0x3000, 0);
        machine.Bus.Write(0x3001, 0);
        ulong lines = 255;
        machine.Run(lines * CocoTiming.CyclesPerLine);
        int period = 5 + (revision == CocoGimeRevision.Gime1986 ? 2 : 1);
        int timer = machine.Bus.Peek(0x3000);
        int border = machine.Bus.Peek(0x3001);
        timer.Should().BeInRange((int)(lines / (ulong)period) - 1, (int)(lines / (ulong)period));
        border.Should().BeInRange((int)lines - 2, (int)lines);
    }

    /// <summary>
    ///  The launch's gime and monitor options set up a CoCo 3, which the hardware row shows; on a CoCo 1 or 2 their
    ///  defaults are accepted and anything else is refused.
    /// </summary>
    [TestMethod]
    public void GimeAndMonitorAreCoco3LaunchOptions()
    {
        CocoDebugTarget coco3 = CocoDebugTarget.Launch(new()
        {
            ["model"] = "coco3",
            ["gime"] = "1987",
            ["monitor"] = "rgb"
        });

        coco3.Machine.Configuration.GimeRevision.Should().Be(CocoGimeRevision.Gime1987);
        coco3.Machine.Configuration.RgbMonitor.Should().BeTrue();
        coco3.Hardware().Single(row => row.Id == "video").Value.Should().Be("1987 GIME, RGB monitor");

        CocoDebugTarget coco2 = CocoDebugTarget.Launch(new()
        {
            ["model"] = "coco2",
            ["gime"] = "1986",
            ["monitor"] = "composite"
        });

        coco2.Machine.Configuration.RgbMonitor.Should().BeFalse();

        foreach (string model in (string[])["coco1", "coco2"])
        {
            JsonObject gime = new() { ["model"] = model, ["gime"] = "1987" };
            JsonObject rgb = new() { ["model"] = model, ["monitor"] = "rgb" };
            Action launchGime = () => CocoDebugTarget.Launch(gime);
            Action launchRgb = () => CocoDebugTarget.Launch(rgb);
            launchGime.Should().Throw<ArgumentException>().WithMessage("gime is a CoCo 3 option.");
            launchRgb.Should().Throw<ArgumentException>().WithMessage("monitor is a CoCo 3 option.");
        }
    }

    private static void Load(CocoGime gime, int value)
    {
        gime.Write(0xFF95, (byte)value);
        gime.Write(0xFF94, (byte)(value >> 8));
    }

    private static CocoMachine Blank() =>
        new(new() { Model = CocoModel.Coco3 }, CocoRoms.ForCoco3(new byte[CocoRoms.Coco3Size]));

    private static CocoGime Gime(CocoBus bus) => bus.Gime ?? throw new AssertFailedException("A CoCo 3 has a GIME.");
}
