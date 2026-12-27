// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Runtime.InteropServices;
using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Lisa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa's video: the frame its state PROM makes, the page it shows, the vertical retrace interrupt, and what the
///  status register and the MMU's registers read of it.
/// </summary>
[TestClass]
public class LisaVideoTests
{
    private const uint White = 0xFFFF_FFFF;
    private const uint Black = 0xFF00_0000;

    private static readonly M68000BusAccess s_supervisorWord = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word);
    private static readonly M68000BusAccess s_upperByte = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Upper);
    private static readonly M68000BusAccess s_lowerByte = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Lower);

    /// <summary>
    ///  The synthetic PROM's frame: 720 by 364 shown, 56 states (896 pixel clocks) a line, 370 lines, and the
    ///  interrupt from line 364's fifth state, where video address bit 14 sets.
    /// </summary>
    [TestMethod]
    public void SyntheticPromMakesTheLisaPicture()
    {
        LisaVideo video = Bus().Video;
        video.Width.Should().Be(720);
        video.Height.Should().Be(364);
        video.ScanWidth.Should().Be(896);
        video.ScanLines.Should().Be(370);
        video.StatesPerFrame.Should().Be(20720);
        video.CyclesPerFrame.Should().Be(20720 * LisaVideo.ClocksPerState);
        video.InterruptState.Should().Be((364 * 56) + 4);
    }

    /// <summary>
    ///  Apple's PROMs make the frames MAME finds: the Lisa's 720 by 364 in 896 by 371 (its PROM the dump, or the SDK's
    ///  byte-identical build), the Macintosh XL's 608 by 431 in 768 by 437.
    /// </summary>
    /// <param name="set">MAME's set.</param>
    /// <param name="file">The PROM's name in the set.</param>
    /// <param name="width">The picture's width.</param>
    /// <param name="height">The picture's height.</param>
    /// <param name="scanWidth">A line's width in pixel clocks.</param>
    /// <param name="scanLines">The frame's lines.</param>
    /// <param name="states">The frame's states.</param>
    /// <param name="interruptState">The state that requests the interrupt.</param>
    [TestMethod]
    [DataRow("lisavideo", "341-0229-a.rom", 720, 364, 896, 371, 20776, 20388)]
    [DataRow("macxlvideo", "341-0348-a", 608, 431, 768, 437, 20976, 20694)]
    public void ApplePromsMakeTheirPictures(
        string set,
        string file,
        int width,
        int height,
        int scanWidth,
        int scanLines,
        int states,
        int interruptState)
    {
        LisaBus bus = new(new byte[LisaBus.BootRomSize], set == "lisavideo" ? LisaRoms.Chip(LisaRoms.VideoProm) : LisaVideoProms.Load(set, file), LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        LisaVideo video = bus.Video;
        video.Width.Should().Be(width);
        video.Height.Should().Be(height);
        video.ScanWidth.Should().Be(scanWidth);
        video.ScanLines.Should().Be(scanLines);
        video.StatesPerFrame.Should().Be(states);
        video.InterruptState.Should().Be(interruptState);
    }

    /// <summary>
    ///  A PROM that isn't 256 bytes, never ends a frame, or shows nothing is refused.
    /// </summary>
    [TestMethod]
    public void BadPromsAreRefused()
    {
        byte[] rom = new byte[LisaBus.BootRomSize];
        Action wrongSize = () => _ = new LisaBus(rom, new byte[255], LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        wrongSize.Should().Throw<ArgumentException>().WithParameterName("videoProm");

        Action endless = () => _ = new LisaBus(rom, new byte[256], LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        endless.Should().Throw<ArgumentException>().WithMessage("*never ends a frame*");

        byte[] blank = new byte[256];
        blank.AsSpan().Fill(0x09);
        Action nothing = () => _ = new LisaBus(rom, blank, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        nothing.Should().Throw<ArgumentException>().WithMessage("*shows nothing*");
    }

    /// <summary>
    ///  The picture is the page the video address latch selects, 45 words a line, most significant bit first and
    ///  set for black; with 1 MB the page wraps within it, so the reset page is memory's top 32K.
    /// </summary>
    [TestMethod]
    public void ThePageIsThePicture()
    {
        LisaBus bus = Bus();
        Span<byte> top = bus.Ram[0xF_8000..];
        top[0] = 0x80;
        top[1] = 0x01;
        top[90] = 0x40;
        top[0x7FF7] = 0x01;

        uint[] pixels = Render(bus.Video, scanned: false);
        pixels[0].Should().Be(Black);
        pixels[1].Should().Be(White);
        pixels[15].Should().Be(Black);
        pixels[720 + 1].Should().Be(Black, "line 1 starts at word 45");
        pixels[(720 * 364) - 1].Should().Be(Black, "the picture ends at byte 32,759");
        pixels.Count(pixel => pixel == Black).Should().Be(4);

        bus.Video.Page.Should().Be(LisaVideo.PageAtReset);
        bus.Mmu.IsSetup = false;
        Map(bus, segment: 126, limit: 0x900);
        bus.Write(0xFC_E800, s_upperByte, 0x0100).Should().Be(BusResponse.Acknowledged);
        bus.Video.Page.Should().Be(1);
        bus.Ram[0x8000] = 0xFF;
        Render(bus.Video, scanned: false).Count(pixel => pixel == Black).Should().Be(8);
    }

    /// <summary>
    ///  The contrast latch loads the parallel port VIA's port A as its PB7 rises, as the boot ROM's SetContrast does
    ///  it: white is full up to the default, <c>$80</c>, dims above it and is black at <c>$FF</c>, off.
    /// </summary>
    [TestMethod]
    public void ContrastLatchSetsTheWhite()
    {
        LisaBus bus = Bus();
        bus.Mmu.IsSetup = false;
        Map(bus, segment: 126, limit: 0x900);
        Render(bus.Video, scanned: false)[0].Should().Be(White, "an unloaded latch shows as the default");

        SetContrast(bus, 0xC0);
        bus.Video.Contrast.Should().Be(0xC0);
        Render(bus.Video, scanned: false)[0].Should().Be(0xFF7E_7E7E, "(255 - 192) * 255 / 127 = 126");

        WriteParallelVia(bus, register: 15, 0x10);
        bus.Video.Contrast.Should().Be(0xC0, "port A alone doesn't load the latch");

        SetContrast(bus, 0xFF);
        Render(bus.Video, scanned: false)[0].Should().Be(Black, "$FF turns the screen off");
        SetContrast(bus, 0x00);
        Render(bus.Video, scanned: false)[0].Should().Be(White);
    }

    /// <summary>
    ///  The scanned picture is the page as it was when the beam left it, at the interrupt's state.
    /// </summary>
    [TestMethod]
    public void ScannedPictureIsTheLastFrame()
    {
        LisaBus bus = Bus();
        LisaVideo video = bus.Video;
        Span<byte> top = bus.Ram[0xF_8000..];
        top[0] = 0xFF;

        video.RunTo((ulong)(video.InterruptState * LisaVideo.ClocksPerState) - 1);
        Render(video, scanned: true)[0].Should().Be(White, "the beam hasn't finished the frame");
        video.RunTo((ulong)(video.InterruptState * LisaVideo.ClocksPerState));
        top[0] = 0x00;

        Render(video, scanned: true)[0].Should().Be(Black);
        Render(video, scanned: false)[0].Should().Be(White);
        video.Frames.Should().Be(0);
        video.RunTo((ulong)video.CyclesPerFrame);
        video.Frames.Should().Be(1);
        video.State.Should().Be(0);
    }

    /// <summary>
    ///  The interrupt is requested when the beam reaches the interrupt's state with the latch enabling it, shows in
    ///  status bit 2 (clear) and at level 1, and lasts until the latch disables it; enabling it later in the frame
    ///  waits for the next.
    /// </summary>
    [TestMethod]
    public void RetraceInterruptFollowsTheLatch()
    {
        LisaBus bus = MappedBus();
        LisaVideo video = bus.Video;
        ulong edge = (ulong)(video.InterruptState * LisaVideo.ClocksPerState);
        ulong frame = (ulong)video.CyclesPerFrame;

        video.RunTo(edge);
        video.InterruptRequest.Should().BeFalse("the latch disables it after reset");
        Touch(bus, 0xE01A);
        video.InterruptEnabled.Should().BeTrue();
        video.RunTo(frame - 1);
        video.InterruptRequest.Should().BeFalse("it was enabled after the edge");

        video.RunTo(frame + edge - 1);
        bus.InterruptLevel.Should().Be(0);
        (Status(bus) & 0x04).Should().Be(0x04);
        video.RunTo(frame + edge);
        video.InterruptRequest.Should().BeTrue();
        bus.InterruptLevel.Should().Be(1);
        (Status(bus) & 0x04).Should().Be(0);

        video.RunTo((3 * frame) + 1);
        video.InterruptRequest.Should().BeTrue("it lasts until the latch disables it");
        Touch(bus, 0xE018);
        video.InterruptRequest.Should().BeFalse();
        bus.InterruptLevel.Should().Be(0);
        (Status(bus) & 0x04).Should().Be(0x04);

        Action backwards = () => video.RunTo(frame);
        backwards.Should().Throw<ArgumentOutOfRangeException>();
    }

    /// <summary>
    ///  As the boot ROM's video test (<c>TestRetrace</c>) needs: it disables and enables the interrupt a few
    ///  microseconds after the bit reads clear, and fails unless the bit then reads set, within the manual's 90 µs of
    ///  the retrace's start. Disabling ends the request, and enabling it again in the same retrace waits for the next
    ///  frame's edge.
    /// </summary>
    [TestMethod]
    public void ClearingTheInterruptInTheRetraceSetsTheBit()
    {
        LisaBus bus = MappedBus();
        LisaVideo video = bus.Video;
        ulong edge = (ulong)(video.InterruptState * LisaVideo.ClocksPerState);
        Touch(bus, 0xE01A);
        video.RunTo(edge + 8);
        (Status(bus) & 0x04).Should().Be(0);

        Touch(bus, 0xE018);
        Touch(bus, 0xE01A);
        (Status(bus) & 0x04).Should().Be(0x04, "the boot ROM's video test fails if the bit still reads clear");
        video.RunTo(edge + (90 * LisaMachine.ClocksPerSecond / 1_000_000));
        (Status(bus) & 0x04).Should().Be(0x04, "only the next frame's edge requests it again");
        video.RunTo((ulong)video.CyclesPerFrame + edge);
        video.InterruptRequest.Should().BeTrue();
    }

    /// <summary>
    ///  Status bit 5 is clear in composite sync and bit 4 bit 8 of the word the state fetches; bit 15 of the MMU's
    ///  registers is the state's serial number bit.
    /// </summary>
    [TestMethod]
    public void StatusAndRegistersReadTheState()
    {
        LisaBus bus = MappedBus();
        LisaVideo video = bus.Video;
        bus.Ram[0xF_8000 + 96] = 0x01;

        (Status(bus) & 0x30).Should().Be(0x20, "line 0, state 0: out of sync, white");
        SegmentLimit(bus).Should().Be(0x0900);

        video.RunTo(9 * LisaVideo.ClocksPerState);
        SegmentLimit(bus).Should().Be(0x8900, "state 9 carries a serial number bit");
        video.RunTo(10 * LisaVideo.ClocksPerState);
        SegmentLimit(bus).Should().Be(0x0900);

        video.RunTo((56 + 3) * LisaVideo.ClocksPerState);
        (Status(bus) & 0x30).Should().Be(0x30, "line 1, state 3 fetches word 48");
        video.RunTo((56 + 45) * LisaVideo.ClocksPerState);
        (Status(bus) & 0x30).Should().Be(0x20, "horizontal retrace, which the synthetic PROM leaves out of sync");
        video.RunTo((ulong)(video.InterruptState + 1) * LisaVideo.ClocksPerState);
        (Status(bus) & 0x20).Should().Be(0, "vertical sync");
    }

    /// <summary>
    ///  A boot program maps memory, points the level 1 autovector at a handler, enables the interrupt and stops; the
    ///  handler counts each frame and acknowledges it through the latch, so three frames count three.
    /// </summary>
    [TestMethod]
    public void ProgramTakesTheRetraceInterrupt()
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource("""
                        .cpu M68000
                        .org 0
                        .dbyt $0000, $8000
                        .dbyt $0000, Start
                Start:  JMP [Mapped + $FE0000].L
                Mapped: MOVE.W #$0700,[$008000].L    ; segment 0: memory
                        MOVE.W #$0000,[$008008].L
                        MOVE.W #$0900,[$FC8000].L    ; segment 126: I/O
                        MOVE.W #$0000,[$FC8008].L
                        MOVE.W #$0F00,[$FE8000].L    ; segment 127: special I/O
                        MOVE.W #$0000,[$FE8008].L
                        TST.W [$FCE012].L            ; leave setup mode
                        LEA [Retrace + $FE0000].L,A0
                        MOVE.L A0,[$0064].L          ; the level 1 autovector
                        TST.W [$FCE01A].L            ; enable the vertical retrace interrupt
                Wait:   STOP #$2000
                        BRA Wait
                Retrace: ADDQ.L #1,D7
                        TST.W [$FCE018].L            ; acknowledge: disable, then enable
                        TST.W [$FCE01A].L
                        RTE
                """),
            new AssemblyOptions(M68000Isa.Name, 0, LisaBus.BootRomSize));

        result.Diagnostics.Should().BeEmpty();
        byte[] rom = new byte[LisaBus.BootRomSize];
        result.Sections[0].Bytes.Span.CopyTo(rom);

        LisaBus bus = new(rom, LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        M68000Processor<LisaBus> processor = new(bus);
        processor.Reset();
        while (processor.Clocks < (ulong)(3 * bus.Video.CyclesPerFrame))
        {
            bus.Video.RunTo(processor.Clocks);
            processor.InterruptLevel = bus.InterruptLevel;
            processor.Step();
        }

        processor.Registers.D7.Should().Be(3u);
        processor.IsStopped.Should().BeTrue();
    }

    /// <summary>
    ///  <see cref="LisaVideo.RunTo"/> triggers vertical retrace at the exact interrupt state clock, ignores repeated
    ///  clocks within the same state, and resynchronizes the next interrupt state after single- and multi-frame jumps.
    /// </summary>
    [TestMethod]
    public void RunToTracksRetraceAcrossSingleAndMultiFrameJumps()
    {
        LisaBus bus = MappedBus();
        LisaVideo video = bus.Video;
        video.InterruptEnabled = true;
        ulong edge = (ulong)(video.InterruptState * LisaVideo.ClocksPerState);
        ulong frame = (ulong)video.CyclesPerFrame;

        video.RunTo(edge - 1);
        video.InterruptRequest.Should().BeFalse();
        video.Scans.Should().Be(0UL);

        video.RunTo(edge);
        video.InterruptRequest.Should().BeTrue();
        video.Scans.Should().Be(1UL);

        // Clearing and re-enabling within the same 4-clock state must not re-fire on clocks in that state.
        video.InterruptEnabled = false;
        video.InterruptEnabled = true;
        video.RunTo(edge + (LisaVideo.ClocksPerState - 1));
        video.InterruptRequest.Should().BeFalse();
        video.Scans.Should().Be(1UL);

        // Single-frame step fires at the exact next frame edge.
        video.RunTo(edge + frame - 1);
        video.InterruptRequest.Should().BeFalse();
        video.RunTo(edge + frame);
        video.InterruptRequest.Should().BeTrue();
        video.Scans.Should().Be(2UL);

        // Multi-frame jump scans once and aligns _nextInterruptState to the next frame's edge.
        video.InterruptEnabled = false;
        video.InterruptEnabled = true;
        video.RunTo(edge + (4 * frame) + 20);
        video.InterruptRequest.Should().BeTrue();
        video.Scans.Should().Be(3UL);

        video.InterruptEnabled = false;
        video.InterruptEnabled = true;
        video.RunTo(edge + (5 * frame) - 1);
        video.InterruptRequest.Should().BeFalse();
        video.RunTo(edge + (5 * frame));
        video.InterruptRequest.Should().BeTrue();
        video.Scans.Should().Be(4UL);

        // PROM with no interrupt edge (_interruptState == -1) never fires.
        byte[] noInterruptProm = new byte[LisaVideo.StatePromSize];
        noInterruptProm[0] = 0x36;
        noInterruptProm[1] = 0x39;
        LisaVideo noInterrupt = new LisaBus(new byte[LisaBus.BootRomSize], noInterruptProm, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState).Video;
        noInterrupt.InterruptState.Should().Be(-1);
        noInterrupt.InterruptEnabled = true;
        noInterrupt.RunTo(1000);
        noInterrupt.InterruptRequest.Should().BeFalse();
        noInterrupt.Scans.Should().Be(0UL);

        // PROM whose interrupt edge is at state 0 (_interruptState == 0) fires when wrapping back to state 0.
        byte[] stateZeroProm = new byte[LisaVideo.StatePromSize];
        stateZeroProm[0] = 0x16;
        stateZeroProm[1] = 0x39;
        LisaVideo stateZero = new LisaBus(new byte[LisaBus.BootRomSize], stateZeroProm, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState).Video;
        stateZero.InterruptState.Should().Be(0);
        stateZero.InterruptEnabled = true;
        stateZero.RunTo(7);
        stateZero.InterruptRequest.Should().BeFalse();
        stateZero.RunTo(8);
        stateZero.InterruptRequest.Should().BeTrue();
        stateZero.Scans.Should().Be(1UL);
        stateZero.InterruptEnabled = false;
        stateZero.InterruptEnabled = true;
        stateZero.RunTo(15);
        stateZero.InterruptRequest.Should().BeFalse();
        stateZero.RunTo(16);
        stateZero.InterruptRequest.Should().BeTrue();
        stateZero.Scans.Should().Be(2UL);
    }

    private static LisaBus Bus() => new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);

    private static LisaBus MappedBus()
    {
        LisaBus bus = Bus();
        Map(bus, segment: 126, limit: 0x900);
        bus.Mmu.IsSetup = false;
        return bus;
    }

    private static void Map(LisaBus bus, int segment, ushort limit)
    {
        bus.Mmu.WriteOrigin(segment, 0);
        bus.Mmu.WriteLimit(segment, limit);
    }

    private static void Touch(LisaBus bus, uint offset) =>
        bus.Read(0xFC_0000 | offset, s_supervisorWord, out _).Should().Be(BusResponse.Acknowledged);

    private static ushort Status(LisaBus bus)
    {
        bus.Read(0xFC_F800, s_supervisorWord, out ushort value).Should().Be(BusResponse.Acknowledged);
        return value;
    }

    // Segment 126's limit register, through special I/O in setup mode.
    private static ushort SegmentLimit(LisaBus bus)
    {
        bus.Mmu.IsSetup = true;
        bus.Read(0xFC_8000, s_supervisorWord, out ushort value).Should().Be(BusResponse.Acknowledged);
        bus.Mmu.IsSetup = false;
        return value;
    }

    // The boot ROM's SetContrast: PB2 and PB7 outputs with PB7 low, port A out with the value, then PB7 high.
    private static void SetContrast(LisaBus bus, byte value)
    {
        WriteParallelVia(bus, register: 2, 0x84);
        WriteParallelVia(bus, register: 0, 0x04);
        WriteParallelVia(bus, register: 3, 0xFF);
        WriteParallelVia(bus, register: 1, value);
        WriteParallelVia(bus, register: 0, 0x84);
    }

    private static void WriteParallelVia(LisaBus bus, int register, byte value) =>
        bus.Write((uint)(0xFC_D901 + (register * 8)), s_lowerByte, value).Ending.Should().Be(BusEnding.Peripheral);

    private static uint[] Render(LisaVideo video, bool scanned)
    {
        byte[] pixels = new byte[video.Width * video.Height * 4];
        video.Render(pixels, scanned);
        return MemoryMarshal.Cast<byte, uint>(pixels).ToArray();
    }
}
