// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Cpu.M68000;
using Retrocore.Machines;
using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  What the Atari STE adds to the ST: its decoding, colors, scrolling, sampled sound, volume control and controller
///  ports, as Atari's <em>STE Developer Addendum</em> describes them.
/// </summary>
[TestClass]
public class SteTests
{
    private const uint Palette = 0xFF_8240;
    private const uint Scroll = 0xFF_8265;
    private const uint LineOffset = 0xFF_820F;
    private const uint Resolution = 0xFF_8260;
    private const uint Screen = 0x1_0000;
    private const uint SoundControl = 0xFF_8901;
    private const uint SoundMode = 0xFF_8921;
    private const uint MicrowireData = 0xFF_8922;
    private const uint MicrowireMask = 0xFF_8924;
    private const uint Buttons = 0xFF_9200;
    private const uint Directions = 0xFF_9202;
    private const uint MfpLines = 0xFF_FA01;
    private const uint TimerAControl = 0xFF_FA19;
    private const uint TimerAData = 0xFF_FA1F;
    private const uint Samples = 0x2_0000;
    private const int MonochromeLine = 0x80;
    private const int Mono = 0x80;

    // The first display line at 60 Hz, and the clocks in one.
    private const int FirstLine = 34;
    private const int LineClocks = 508;

    // The clocks in a sample at 50,066 Hz.
    private const int ShortestSample = 160;

    /// <summary>
    ///  In the first sound slot after the display, DMA fetches the old sample before the CPU's waited write.
    /// </summary>
    [TestMethod]
    public void OffSlotRamWriteFollowsTheSampledSoundFetch()
    {
        StBus bus = StBoard.CreateSte();
        SetFrame(bus, Samples, [0x10, 0xF0]);
        bus.WriteByte(SoundMode, 3);
        bus.RunToBeam(FirstLine, 368);
        ulong start = bus.Glue.LineStart;
        bus.WriteByte(SoundControl, 1);
        bus.RunTo(start + 370);
        bus.WriteWord(Samples, 0x20E0);
        bus.RunTo(start + 376);
        bus.ReadWord(Samples).Should().Be(0x20E0);
        (int left, int right, _) = Listen(bus, 2 * ShortestSample)[0];
        (left, right).Should().Be((0x10, -0x10));
    }

    /// <summary>
    ///  The ROM is at <c>$E00000</c>, with its first words at 0, and the sound and the controllers have registers that
    ///  the ST doesn't.
    /// </summary>
    [TestMethod]
    public void Decoding()
    {
        StBus bus = StBoard.CreateSte();
        bus.ReadWord(0).Should().Be(0);
        bus.ReadWord(6).Should().Be(3);
        bus.ReadWord(0xE0_1000).Should().Be(0x800);
        bus.ReadWord(0xE3_FFFE).Should().Be(0xFFFF);
        bus.Area(0xE4_0000).Should().Be(StMemoryArea.None);
        bus.Area(0xFC_0000).Should().Be(StMemoryArea.None);
        bus.Area(0xFA_0000).Should().Be(StMemoryArea.Cartridge);
        bus.Area(SoundControl).Should().Be(StMemoryArea.SampledSound);
        bus.Area(MicrowireMask).Should().Be(StMemoryArea.SampledSound);
        bus.Area(Buttons).Should().Be(StMemoryArea.Controllers);
        bus.Area(0xFF_8A00).Should().Be(StMemoryArea.Blitter);
        bus.Area(0xFF_FC21).Should().Be(StMemoryArea.Acia, "it has no clock");
        bus.Write(0xE0_1000, new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word), 1).Ending
            .Should().Be(BusEnding.BusError);

        bus.Read(SoundControl, new(M68000FunctionCode.UserData, M68000DataStrobes.Lower), out _).Ending
            .Should().Be(BusEnding.BusError);

        StBus st = StBoard.Create();
        st.Area(SoundControl).Should().Be(StMemoryArea.None);
        st.Area(Buttons).Should().Be(StMemoryArea.None);
        Action small = () => _ = new StBus(StModel.Ste, StBoard.Rom(), new byte[StKeyboard.RomSize]);
        small.Should().Throw<ArgumentException>();
        Action large = () => _ = new StBus(
            StModel.St,
            StBoard.Rom(StModel.SteRomSize),
            new byte[StKeyboard.RomSize]);

        large.Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A color has 4 bits for each part, the least of them the highest in the register, so that an ST's colors are the
    ///  same but for their last step.
    /// </summary>
    [TestMethod]
    public void PaletteHasAFourthBit()
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteWord(Palette, 0xFFFF);
        bus.ReadWord(Palette).Should().Be(0xFFF);
        First(0xFFF).Should().Be(0xFFFF_FFFF);
        First(0x777).Should().Be(0xFFEE_EEEE);
        First(0x800).Should().Be(0xFF00_0011);
        First(0x181).Should().Be(0xFF22_1122);

        uint First(int color)
        {
            bus.WriteWord(Palette, color);
            return Picture(bus, scanned: false)[0];
        }
    }

    /// <summary>
    ///  The screen can start at any word. A write to the base's high bytes clears its low one, as programs for the ST
    ///  need; the address the video has reached can be written; and the ST has none of these.
    /// </summary>
    [TestMethod]
    public void VideoAddressIsWritten()
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteByte(0xFF_8201, 0x01);
        bus.WriteByte(0xFF_8203, 0x23);
        bus.WriteByte(0xFF_820D, 0x45);
        bus.ReadByte(0xFF_820D).Should().Be(0x44);
        bus.MemoryController.VideoBase.Should().Be(0x1_2344);
        bus.RunToBeam(0, 4);
        bus.MemoryController.VideoAddress.Should().Be(0x1_2344);
        bus.WriteByte(0xFF_8205, 0x02);
        bus.WriteByte(0xFF_8207, 0x46);
        bus.WriteByte(0xFF_8209, 0x8B);
        bus.MemoryController.VideoAddress.Should().Be(0x2_468A);
        bus.WriteByte(0xFF_8203, 0x24);
        bus.MemoryController.VideoBase.Should().Be(0x1_2400);

        StBus st = StBoard.Create();
        st.WriteByte(0xFF_820D, 0x44);
        st.WriteByte(0xFF_8207, 0x46);
        st.WriteByte(LineOffset, 4);
        st.ReadByte(0xFF_820D).Should().Be(0xFF);
        (st.MemoryController.VideoBase, st.MemoryController.VideoAddress).Should().Be((0u, 0u));
        st.MemoryController.LineOffset.Should().Be(0);
    }

    /// <summary>
    ///  Scrolling reads one more word of each plane in a line, and the line offset skips words after it. The display's
    ///  first pixel is then the one the scroll says, and its last comes from those words, as the beam draws it and as
    ///  memory has it.
    /// </summary>
    /// <param name="resolution">The resolution.</param>
    /// <param name="planes">Its planes.</param>
    /// <param name="scroll">The pixels scrolled.</param>
    [TestMethod]
    [DataRow(0, 4, 0)]
    [DataRow(0, 4, 1)]
    [DataRow(0, 4, 15)]
    [DataRow(1, 2, 5)]
    [DataRow(2, 1, 9)]
    public void LinesScroll(int resolution, int planes, int scroll)
    {
        const int Skipped = 6;
        bool isMonochrome = resolution == 2;
        StBus bus = StBoard.CreateSte(isMonochrome ? StMonitor.Monochrome : StMonitor.Color);
        bus.WriteByte(0xFF_8201, (int)(Screen >> 16));
        bus.WriteByte(Resolution, resolution);
        bus.WriteByte(Scroll, scroll);
        bus.ReadByte(Scroll).Should().Be(scroll);
        bus.WriteByte(LineOffset, Skipped);
        bus.WriteWord(Palette, 0);
        bus.WriteWord(Palette + 2, 0x700);

        // In the first plane alone, a pixel at each end of the first two lines.
        int words = (isMonochrome ? 40 : 80) + (scroll == 0 ? 0 : planes);
        int pixels = isMonochrome || resolution == 1 ? 640 : 320;
        uint second = Screen + (uint)(2 * (words + Skipped));
        SetPixel(Screen, scroll);
        SetPixel(Screen, scroll + pixels - 1);
        SetPixel(second, scroll + 1);
        bus.RunToBeam(0);
        bus.RunToBeam(FirstLine + 1);
        bus.MemoryController.VideoAddress.Should().Be(second);
        bus.RunToBeam(0, 4);

        uint[] picture = Picture(bus, scanned: true);
        int width = bus.Shifter.Width;
        int dot = isMonochrome || resolution == 1 ? 1 : 2;
        int left = isMonochrome ? 0 : 96;
        int top = isMonochrome ? 0 : 76;
        int[] lit = [.. Lit(top)];
        int last = 640 - dot;
        int[] ends = [.. Enumerable.Range(0, dot), .. Enumerable.Range(last, dot)];
        lit.AsSpan().SequenceEqual(ends).Should().BeTrue();
        lit = [.. Lit(top + (isMonochrome ? 1 : 2))];
        int[] next = [.. Enumerable.Range(dot, dot)];
        lit.AsSpan().SequenceEqual(next).Should().BeTrue();

        // Without the lines above the display, which the beam leaves black at 60 Hz.
        int start = top * width;
        int length = 400 * width;
        picture.AsSpan(start, length).SequenceEqual(Picture(bus, scanned: false).AsSpan(start, length))
            .Should().BeTrue();

        void SetPixel(uint line, int pixel)
        {
            uint address = line + (uint)(2 * planes * (pixel / 16));
            bus.WriteWord(address, bus.ReadWord(address) | (0x8000 >> (pixel % 16)));
        }

        IEnumerable<int> Lit(int row)
        {
            for (int i = 0; i < width; i++)
            {
                if (picture[(row * width) + i] != 0xFF00_0000) { yield return i - left; }
            }
        }
    }

    /// <summary>
    ///  Shifter Inside's word 1 and even-byte 0 preserve the fetch request, exposing a group in low but not medium.
    /// </summary>
    /// <param name="resolution">The Shifter mode.</param>
    /// <param name="bytes">The fetched bytes per line.</param>
    /// <param name="firstDot">The first lit output dot.</param>
    [TestMethod]
    [DataRow(0, 168, 64)]
    [DataRow(1, 160, 96)]
    public void ShifterInsideExposesAnExtraLowResolutionGroup(int resolution, int bytes, int firstDot)
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteByte(0xFF_8201, (int)(Screen >> 16));
        bus.WriteByte(Resolution, resolution);
        bus.WriteWord(Palette + 2, 0x700);
        bus.WriteWord(Screen, 0x8000);
        bus.WriteWord(Screen + (uint)bytes, 0x8000);
        bus.RunToBeam(FirstLine - 1, 188);
        bus.WriteWord(Scroll - 1, 1);
        bus.RunToBeam(FirstLine - 1, 208);
        bus.WriteByte(Scroll - 1, 0);

        bus.RunToBeam(FirstLine + 1);
        bus.MemoryController.VideoAddress.Should().Be(Screen + (uint)bytes);
        bus.RunToBeam(0, 4);

        uint[] picture = Picture(bus, scanned: true);
        int width = bus.Shifter.Width;
        const uint Red = 0xFF00_00EE;
        picture.AsSpan(76 * width, width).IndexOf(Red).Should().Be(firstDot);
        picture.AsSpan(78 * width, width).IndexOf(Red).Should().Be(firstDot);
        Picture(bus, scanned: false).AsSpan(78 * width, width).IndexOf(Red).Should().Be(firstDot);
    }

    /// <summary>
    ///  A scroll set too late for a line to read its extra words doesn't lose the line.
    /// </summary>
    [TestMethod]
    public void LateScrollKeepsTheLine()
    {
        StBus bus = StBoard.CreateSte();
        bus.RunToBeam(FirstLine, 44);
        uint start = bus.MemoryController.VideoAddress;
        bus.WriteByte(Scroll, 4);
        bus.RunToBeam(FirstLine + 1);
        bus.MemoryController.VideoAddress.Should().Be(start + 160);
        bus.RunToBeam(FirstLine + 2);
        bus.MemoryController.VideoAddress.Should().Be(start + 160 + 168);
        bus.WriteByte(Resolution, 0);
        bus.Reset();
        bus.ReadByte(Scroll).Should().Be(0);
        bus.Glue.FetchesAhead.Should().BeFalse();
    }

    /// <summary>
    ///  A line that read no extra words shows from its first pixel, though the scroll is set before it shows.
    /// </summary>
    [TestMethod]
    public void LateScrollShowsFromTheNextLine()
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteByte(0xFF_8201, (int)(Screen >> 16));
        bus.WriteWord(Palette + 2, 0x700);
        for (uint i = 0; i < 400; i += 8) { bus.WriteWord(Screen + i, 0xFFFF); }
        bus.RunToBeam(0);
        bus.RunToBeam(FirstLine, 44);
        bus.WriteByte(Scroll, 4);
        bus.RunToBeam(0, 4);
        uint[] picture = Picture(bus, scanned: true);
        ReadOnlySpan<uint> line = picture.AsSpan((76 * bus.Shifter.Width) + 96, 640);
        line.IndexOfAnyExcept(line[0]).Should().Be(-1);
        line[0].Should().Be(0xFF00_00EE);
    }

    /// <summary>
    ///  Lines whose display a mode change keeps on to their end still start afresh: on the STE's monochrome screen, a
    ///  scrolled line's display starts in the line's first clocks.
    /// </summary>
    [TestMethod]
    public void OpenedLinesStartAfresh()
    {
        StBus bus = StBoard.CreateSte(StMonitor.Monochrome);
        bus.WriteByte(0xFF_8201, (int)(Screen >> 16));
        bus.WriteByte(Resolution, 2);
        bus.WriteByte(Scroll, 1);
        bus.WriteWord(Palette, 0);
        bus.RunToBeam(0);
        for (int line = FirstLine; line < FirstLine + 8; line++)
        {
            bus.RunToBeam(line, 100);
            bus.WriteByte(Resolution, 0);
            bus.RunToBeam(line, 180);
            bus.WriteByte(Resolution, 2);
        }

        // The ninth line's second pixel, which the scroll makes its first.
        bus.RunToBeam(FirstLine + 7, 220);
        uint ninth = bus.MemoryController.VideoAddress + 2;
        bus.WriteWord(ninth, 0x4000);
        bus.RunToBeam(FirstLine + 9);
        bus.MemoryController.VideoAddress.Should().Be(ninth + 82);
        bus.RunToBeam(0, 4);
        ReadOnlySpan<uint> row = Picture(bus, scanned: true).AsSpan(8 * 640, 640);
        row.IndexOf(0xFFFF_FFFF).Should().Be(0);
        row.LastIndexOf(0xFFFF_FFFF).Should().Be(0);
    }

    /// <summary>
    ///  A frame plays once at its rate: its words are read while the display is off, four ahead, the sound is over for
    ///  the 68901 as the last is read, and the converters play what was read. Then the control register is 0.
    /// </summary>
    /// <param name="mode">The mode register.</param>
    /// <param name="clocks">The clocks in a sample.</param>
    [TestMethod]
    [DataRow(3, ShortestSample)]
    [DataRow(2, 2 * ShortestSample)]
    [DataRow(Mono | 1, 4 * ShortestSample)]
    [DataRow(Mono, 8 * ShortestSample)]
    public void FramePlaysOnce(int mode, int clocks)
    {
        StBus bus = StBoard.CreateSte();
        byte[] samples = [0x10, 0xF0, 0x20, 0xE0, 0x30, 0xD0, 0x40, 0xC0, 0x50, 0xB0, 0x60, 0xA0];
        SetFrame(bus, Samples, samples);
        bus.WriteByte(SoundMode, mode);
        bus.ReadByte(SoundMode).Should().Be(mode);
        bus.RunToBeam(FirstLine);
        bus.WriteByte(SoundControl, 1);
        Lines(bus).Should().Be(0, "a color monitor's line is inverted while the sound plays");
        bus.RunToBeam(FirstLine, 372);
        SoundAddress(bus).Should().Be(Samples, "the display has the memory");
        bus.RunToBeam(FirstLine + 1);
        SoundAddress(bus).Should().BeInRange(Samples + 8, Samples + 10);

        List<(int Left, int Right, int Clocks)> heard = Listen(bus, clocks * samples.Length * 2);
        bus.ReadByte(SoundControl).Should().Be(0);
        Lines(bus).Should().Be(MonochromeLine);
        SoundAddress(bus).Should().Be(Samples, "the next frame's address is ready");
        bool isMono = (mode & Mono) != 0;
        int count = isMono ? samples.Length : samples.Length / 2;
        heard.Count.Should().Be(count);
        for (int i = 0; i < count; i++)
        {
            int left = (sbyte)samples[isMono ? i : 2 * i];
            int right = (sbyte)samples[isMono ? i : (2 * i) + 1];
            (heard[i].Left, heard[i].Right).Should().Be((left, right));

            // The first had begun before the line's end.
            if (i > 0) { heard[i].Clocks.Should().BeInRange(clocks, clocks + StGlue.SlotClocks); }
        }
    }

    /// <summary>
    ///  The separate DMA sound oscillator keeps the developer addendum's 50,066 Hz sample rate on a PAL STE.
    /// </summary>
    [TestMethod]
    public void DmaSoundKeepsItsOwnPitch()
    {
        StBus bus = StBoard.CreateSte();
        byte[] samples = new byte[2048];
        for (int i = 0; i < samples.Length; i += 2)
        {
            samples[i] = (byte)(((i / 2) & 1) + 1);
        }

        SetFrame(bus, Samples, samples);
        bus.WriteByte(SoundMode, 3);
        bus.RunToBeam(FirstLine, 372);
        bus.WriteByte(SoundControl, 1);

        List<(int Left, int Right, int Clocks)> heard = Listen(bus, 200_000);
        Assert.HasCount(samples.Length / 2, heard);
        // A sample edge is observed on the next four-clock mixer tick. Compare elapsed time, not each edge's phase.
        int elapsed = heard.Skip(1).SkipLast(1).Sum(sample => sample.Clocks);
        double expected = (heard.Count - 2) * (8_021_247.0 / 50_066);
        Assert.AreEqual(expected, elapsed, 4.0);
    }

    /// <summary>
    ///  MPPView's Timer A wait uses the separate 2.4576 MHz crystal. Reload and pending are visible before
    ///  the delayed request can admit the 68000 to the handler that synchronizes with HBL.
    /// </summary>
    [TestMethod]
    public void MppViewTimerAReloadPrecedesInterruptAdmission()
    {
        StBus bus = StBoard.CreateSte();
        bus.WriteByte(0xFF_FA07, 0x20);
        bus.WriteByte(0xFF_FA13, 0x20);
        bus.WriteByte(TimerAData, 97);
        bus.WriteByte(TimerAControl, 4);

        // Mostek MK68901 delay mode: 97 counts with a divide-by-50 prescaler.
        // Whole-board-clock observation of 4850 crystal cycles on the modeled PAL STE.
        const ulong Expiry = ((4_850UL * 8_021_247) + 2_457_599) / 2_457_600;
        bus.RunTo(Expiry - 1);
        Assert.AreEqual(0, bus.ReadByte(0xFF_FA0B) & 0x20);
        bus.RunTo(Expiry);
        Assert.AreEqual(97, bus.ReadByte(TimerAData));
        Assert.AreEqual(0x20, bus.ReadByte(0xFF_FA0B) & 0x20);
        bus.RunTo(Expiry + 7);
        Assert.IsFalse(bus.Mfp.InterruptRequest, "MPPView's fullscreen pictures lose their borders with a request 7 clocks late or less.");
        bus.RunTo(Expiry + 14);
        Assert.IsTrue(bus.Mfp.InterruptRequest);
    }

    /// <summary>
    ///  A wall second at the PAL board rate contains one second of PCM, without changing the PAL raster's cycle count.
    /// </summary>
    /// <param name="mega">Whether to use the Mega STE's board.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void PalBoardSecondKeepsTheHostAndAudioInStep(bool mega)
    {
        StModel model = mega ? StModel.MegaSte : StModel.Ste;
        StMachine machine = new(model, StBoard.Rom(model.TosSize), new byte[StKeyboard.RomSize]);
        CollectingAudioSink sink = new();
        machine.Bus.Audio.Sink = sink;
        machine.Bus.WriteByte(0xFF_820A, 2);
        WritePsg(0, 32);
        WritePsg(7, 0x3E);
        WritePsg(8, 15);

        // Atari's PAL STE master oscillator divided by four; this is a board second, not 50 PAL frames.
        const ulong BoardSecond = 8_021_247;
        IMachineClock clock = machine;
        Assert.AreEqual(1.0, BoardSecond / clock.TicksPerSecond.Hertz, 0.000001);
        machine.Bus.RunTo(BoardSecond);
        machine.Bus.Audio.Flush();
        (sink.Samples.Length / 2).Should().BeInRange(47_999, 48_001);
        Assert.AreEqual(512 * 313, machine.Bus.Glue.FrameClocks);

        int rising = 0;
        bool high = false;
        for (int i = 0; i < sink.Samples.Length; i += 2)
        {
            bool next = sink.Samples[i] > 0;
            if (next && !high) { rising++; }
            high = next;
        }

        // The YM2149's tone period is 16 × 32 PSG clocks. The sound oscillator, not the board, sets its pitch.
        rising.Should().BeInRange(3_910, 3_913);

        void WritePsg(byte register, byte value)
        {
            machine.Bus.WriteByte(0xFF_8800, register);
            machine.Bus.WriteByte(0xFF_8802, value);
        }
    }

    /// <summary>
    ///  A repeated frame starts again at once, with the addresses written meanwhile, and each end counts on timer A and
    ///  shows on the monochrome monitor's line, until the sound is stopped.
    /// </summary>
    [TestMethod]
    public void FramesRepeat()
    {
        const uint Second = Samples + 0x100;
        StBus bus = StBoard.CreateSte();
        byte[] first = new byte[256];
        byte[] second = new byte[256];
        first.AsSpan().Fill(1);
        second.AsSpan().Fill(2);
        SetFrame(bus, Second, second);
        SetFrame(bus, Samples, first);

        // Timer A counts events, and line 7 interrupts as it rises, which a color monitor's does when a frame ends.
        bus.WriteByte(TimerAData, 100);
        bus.WriteByte(TimerAControl, 8);
        bus.WriteByte(0xFF_FA03, MonochromeLine);
        bus.WriteByte(0xFF_FA07, 0x80);
        bus.WriteByte(SoundMode, 3);
        bus.WriteByte(SoundControl, 3);
        SetFrame(bus, Second, second);
        SoundAddress(bus).Should().Be(Samples);
        bus.ReadByte(0xFF_8905).Should().Be(1, "the registers have the next frame");

        // A frame is 128 stereo samples.
        const int FrameClocks = 128 * ShortestSample;
        Listen(bus, FrameClocks / 2)[^1].Left.Should().Be(1);
        bus.ReadByte(0xFF_FA0B).Should().Be(0);
        Listen(bus, FrameClocks)[^1].Left.Should().Be(2);
        bus.ReadByte(0xFF_FA0B).Should().Be(0x80);
        bus.ReadByte(TimerAData).Should().Be(99);
        Listen(bus, 5 * FrameClocks);
        bus.ReadByte(TimerAData).Should().Be(94);
        bus.ReadByte(SoundControl).Should().Be(3);
        bus.WriteByte(SoundControl, 0);
        bus.SampledSound?.Left.Should().Be(0);
        Lines(bus).Should().Be(MonochromeLine);
        bus.ReadByte(TimerAData).Should().Be(93);
        Listen(bus, FrameClocks).Count.Should().Be(0);
    }

    /// <summary>
    ///  A monochrome monitor's line is low, and high while sound plays. Timer A's input rises 8 clocks of 2 MHz after a
    ///  frame starts, and reset ends the sound.
    /// </summary>
    [TestMethod]
    public void SoundReachesTheMfp()
    {
        StBus bus = StBoard.CreateSte(StMonitor.Monochrome);
        SetFrame(bus, Samples, new byte[64]);
        Lines(bus).Should().Be(0);
        bus.WriteByte(SoundControl, 1);
        Lines(bus).Should().Be(MonochromeLine);
        ulong start = bus.Glue.NextSlot;
        bus.RunTo(start + 24);
        bus.Mfp.TimerAInput.Should().BeFalse();
        bus.RunTo(start + 32);
        bus.Mfp.TimerAInput.Should().BeTrue();
        bus.Reset();
        Lines(bus).Should().Be(0);
        bus.Mfp.TimerAInput.Should().BeFalse();
        SoundAddress(bus).Should().Be(0);
    }

    /// <summary>
    ///  The Microwire port sends the bits its mask chooses, a bit in each microsecond, with writes lost until it is
    ///  done. The addendum's example sets the master volume.
    /// </summary>
    [TestMethod]
    public void MicrowireSends()
    {
        StBus bus = StBoard.CreateSte();
        StMicrowire port = bus.Microwire ?? throw new InvalidOperationException();
        ulong clock = bus.Glue.NextSlot;
        bus.RunTo(clock);
        bus.WriteWord(MicrowireMask, 0x07FF);
        bus.WriteWord(MicrowireData, 0x04D4);
        bus.RunTo(clock + 7);
        bus.ReadWord(MicrowireData).Should().Be(0x04D4);
        bus.RunTo(clock + 40);
        bus.ReadWord(MicrowireData).Should().Be(0x9A80);
        bus.ReadWord(MicrowireMask).Should().Be(0xFFE0);
        bus.WriteWord(MicrowireData, 0x04C0);
        bus.WriteWord(MicrowireMask, 0);
        bus.RunTo(clock + 127);
        port.Volume.MasterVolume.Should().Be(0);
        bus.RunTo(clock + 128);
        port.Volume.MasterVolume.Should().Be(-40);
        bus.ReadWord(MicrowireData).Should().Be(0);
        bus.ReadWord(MicrowireMask).Should().Be(0x07FF);

        // The same command in the highest bits, with one that counts for nothing before its data.
        bus.WriteWord(MicrowireMask, 0xFFF0);
        bus.WriteWord(MicrowireData, 0xAE80);
        bus.RunTo(clock + 400);
        port.Volume.MasterVolume.Should().Be(0);
    }

    /// <summary>
    ///  The volume control's commands, whose values above the highest are the highest, and one for another chip.
    /// </summary>
    [TestMethod]
    public void VolumeCommands()
    {
        Lmc1992 volume = new();
        (volume.MasterVolume, volume.LeftVolume, volume.RightVolume, volume.Bass, volume.Treble, volume.Mix)
            .Should().Be((0, 0, 0, 0, 0, 1));

        Send(0b011_000000);
        Send(0b101_001010);
        Send(0b100_000000);
        Send(0b010_000000);
        Send(0b001_001100);
        Send(0b000_000010);
        (volume.MasterVolume, volume.LeftVolume, volume.RightVolume, volume.Bass, volume.Treble, volume.Mix)
            .Should().Be((-80, -20, -40, 12, -12, 2));

        volume.Receive((1 << 9) | 0b011_101000, 11);
        volume.Receive(0b011_101000, 9);
        volume.MasterVolume.Should().Be(-80);
        Send(0b011_111111);
        Send(0b101_011111);
        Send(0b010_001111);
        Send(0b000_000000);
        (volume.MasterVolume, volume.LeftVolume, volume.Treble, volume.Mix).Should().Be((0, 0, 12, 0));

        void Send(int data) => volume.Receive((2 << 9) | data, 11);
    }

    /// <summary>
    ///  The output is in stereo, at the volumes set, with the sound chip in both channels unless it is not mixed in.
    /// </summary>
    [TestMethod]
    public void OutputIsStereo()
    {
        StBus bus = StBoard.CreateSte();
        bus.Audio.Channels.Should().Be(2);
        StBoard.Create().Audio.Channels.Should().Be(1);

        // A square wave of 3,129 Hz in the left channel alone.
        byte[] samples = new byte[256];
        for (int i = 0; i < samples.Length; i += 2) { samples[i] = (i & 16) == 0 ? (byte)100 : (byte)156; }
        SetFrame(bus, Samples, samples);
        bus.WriteByte(SoundMode, 3);
        bus.WriteByte(SoundControl, 3);
        (float left, float right) = Peaks(bus);
        left.Should().BeInRange(0.35f, 0.45f);
        right.Should().BeLessThan(0.01f);

        // The left at -20 dB, and a tone from the sound chip.
        bus.WriteWord(MicrowireMask, 0x07FF);
        bus.WriteWord(MicrowireData, 0x400 | 0b101_001010);
        bus.RunTo(bus.Glue.NextSlot + 1000);
        Peaks(bus).Left.Should().BeInRange(0.035f, 0.045f);
        SetRegister(0, 100);
        SetRegister(7, 0xFE);
        SetRegister(8, 15);
        Peaks(bus).Right.Should().BeGreaterThan(0.1f);
        bus.WriteWord(MicrowireData, 0x400 | 0b000_000010);
        bus.RunTo(bus.Glue.NextSlot + 1000);
        Peaks(bus);
        Peaks(bus).Right.Should().BeLessThan(0.01f);

        void SetRegister(int register, int value)
        {
            bus.WriteByte(0xFF_8800, register);
            bus.WriteByte(0xFF_8802, value);
        }
    }

    /// <summary>
    ///  Each joystick's switches pull its bits low, paddles give their positions, and the lines of joysticks 2 and 0
    ///  that a program drives stay so until it reads them.
    /// </summary>
    [TestMethod]
    public void ControllersAreRead()
    {
        StBus bus = StBoard.CreateSte();
        StControllerPorts ports = bus.Controllers ?? throw new InvalidOperationException();
        bus.ReadWord(Buttons).Should().Be(0xFFFF);
        bus.ReadWord(Directions).Should().Be(0xFFFF);
        ports.SetJoystick(0, StJoystick.Up);
        ports.SetJoystick(1, StJoystick.Down | StJoystick.Fire);
        ports.SetJoystick(2, StJoystick.Left | StJoystick.Fire);
        ports.SetJoystick(3, StJoystick.Right);
        bus.ReadWord(Buttons).Should().Be(0xFFF9);
        bus.ReadWord(Directions).Should().Be(0xEBD7);

        bus.WriteByte(Directions + 1, 0x3F);
        bus.Peek(Directions + 1).Should().Be(0x17);
        bus.ReadByte(Directions).Should().Be(0xEB);
        bus.ReadByte(Directions + 1).Should().Be(0x17);
        bus.ReadByte(Directions + 1).Should().Be(0xD7);

        bus.ReadWord(0xFF_9210).Should().Be(0xFFFF);
        ports.SetPaddle(3, 0x42);
        bus.ReadByte(0xFF_9217).Should().Be(0x42);
        bus.ReadWord(0xFF_9220).Should().Be(0);
    }

    private static int Lines(StBus bus) => bus.ReadByte(MfpLines) & MonochromeLine;

    private static uint SoundAddress(StBus bus) =>
        (uint)((bus.ReadByte(0xFF_8909) << 16) | (bus.ReadByte(0xFF_890B) << 8) | bus.ReadByte(0xFF_890D));

    // Puts samples in memory and their addresses in the registers.
    private static void SetFrame(StBus bus, uint address, byte[] samples)
    {
        samples.CopyTo(bus.MemoryController.Ram[(int)address..]);
        uint end = address + (uint)samples.Length;
        for (int i = 0; i < 3; i++)
        {
            bus.WriteByte((uint)(0xFF_8903 + (2 * i)), (byte)(address >> (16 - (8 * i))));
            bus.WriteByte((uint)(0xFF_890F + (2 * i)), (byte)(end >> (16 - (8 * i))));
        }
    }

    // Runs a slot at a time for some clocks: what the converters held other than silence, and for how many clocks.
    private static List<(int Left, int Right, int Clocks)> Listen(StBus bus, int clocks)
    {
        List<(int Left, int Right, int Clocks)> heard = [];
        StSampledSound sound = bus.SampledSound ?? throw new InvalidOperationException();
        for (int i = 0; i < clocks; i += StGlue.SlotClocks)
        {
            (int Left, int Right) now = (sound.Left, sound.Right);
            if (now == (0, 0)) { }
            else if (heard.Count > 0 && (heard[^1].Left, heard[^1].Right) == now)
            {
                heard[^1] = (now.Left, now.Right, heard[^1].Clocks + StGlue.SlotClocks);
            }
            else { heard.Add((now.Left, now.Right, StGlue.SlotClocks)); }

            bus.RunTo(bus.Glue.NextSlot);
        }

        return heard;
    }

    // The highest level of each channel in a tenth of a second, after what a change starts has settled.
    private static (float Left, float Right) Peaks(StBus bus)
    {
        ulong start = bus.Glue.NextSlot;
        Run(StMachine.ClocksPerSecond / 5);
        CollectingAudioSink sink = new();
        bus.Audio.Sink = sink;
        Run(StMachine.ClocksPerSecond / 5);
        int settled = sink.Samples.Length;
        Run(StMachine.ClocksPerSecond / 10);
        bus.Audio.Flush();
        bus.Audio.Sink = null;
        ReadOnlySpan<float> samples = sink.Samples[settled..];
        float left = 0;
        float right = 0;
        for (int i = 0; i < samples.Length; i += 2)
        {
            left = Math.Max(left, Math.Abs(samples[i]));
            right = Math.Max(right, Math.Abs(samples[i + 1]));
        }

        return (left, right);

        void Run(ulong clocks)
        {
            for (ulong end = start + clocks; start < end;)
            {
                start += LineClocks;
                bus.RunTo(start);
            }
        }
    }

    private static uint[] Picture(StBus bus, bool scanned)
    {
        StShifter video = bus.Shifter;
        uint[] pixels = new uint[video.Width * video.Height];
        video.Render(MemoryMarshal.AsBytes(pixels.AsSpan()), scanned);
        return pixels;
    }
}
