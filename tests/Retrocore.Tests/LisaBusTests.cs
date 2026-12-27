// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Assembler;
using Retrocore.Cpu.M68000;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Lisa;
using NativeAssembler = Retrocore.Assembler.Assembler;

namespace Retrocore.Tests;

/// <summary>
///  The Lisa's processor board: special I/O, main memory and the I/O latches, driven by the bus directly and by
///  68000 programs that set the MMU up as a boot ROM does.
/// </summary>
[TestClass]
public class LisaBusTests
{
    private static readonly M68000BusAccess s_supervisorWord = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Word);
    private static readonly M68000BusAccess s_upperByte = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Upper);
    private static readonly M68000BusAccess s_lowerByte = new(M68000FunctionCode.SupervisorData, M68000DataStrobes.Lower);

    // The status register early in the synthetic PROM's first line: no interrupt requested (bit 2), out of composite
    // sync (bit 5), and a white pixel (bit 4 clear).
    private const ushort Status = LisaBus.StatusFixed | LisaBus.StatusNoHardError | 0x24;

    /// <summary>
    ///  A program in the boot ROM, run from reset in setup mode, moves to the ROM's address in segment 127, maps
    ///  memory and I/O as the boot ROM does, leaves setup mode through I/O, writes memory through the MMU, and reads
    ///  itself through segment 127.
    /// </summary>
    [TestMethod]
    public void BootProgramMapsMemoryAndLeavesSetup()
    {
        LisaBus bus = new(Rom("""
                    .cpu M68000
                    .org 0
                    .dbyt $0000, $8000          ; the stack, which is mapped by the time it is used
                    .dbyt $0000, Start
            Start:  JMP [Mapped + $FE0000].L     ; segment 0 is memory once setup mode ends
            Mapped: MOVE.W #$0700,[$008000].L    ; segment 0: read/write memory, 128K, origin 0
                    MOVE.W #$0000,[$008008].L
                    MOVE.W #$0900,[$FC8000].L    ; segment 126: I/O
                    MOVE.W #$0000,[$FC8008].L
                    MOVE.W #$0F00,[$FE8000].L    ; segment 127: special I/O
                    MOVE.W #$0000,[$FE8008].L
                    TST.W [$FCE012].L            ; leave setup mode
                    MOVE.L #$12345678,[$1000].L
                    MOVE.W [$FE0006].L,D0        ; the reset PC's low word, through segment 127
                    MOVE.W [$FCF800].L,D1        ; the status register
            Done:   BRA Done
            """), LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);

        M68000Processor<LisaBus> processor = new(bus);
        processor.Reset();
        Run(processor, instructions: 13);

        bus.Mmu.IsSetup.Should().BeFalse();
        bus.Ram[0x1000..0x1004].ToArray().Should().Equal(0x12, 0x34, 0x56, 0x78);
        M68000Registers registers = processor.Registers;
        (registers.D0 & 0xFFFF).Should().Be(0x0008u, "the reset PC is Start");
        (registers.D1 & 0xFFFF).Should().Be(Status, "no interrupt is requested, out of sync on the first line");
    }

    /// <summary>
    ///  A user program in another context that writes outside its segment takes the bus error vector.
    /// </summary>
    [TestMethod]
    public void UserAccessPastItsLimitIsABusError()
    {
        LisaBus bus = new(Rom("""
                    .cpu M68000
                    .org 0
                    .dbyt $0000, $8000
                    .dbyt $0000, Start
            Start:  JMP [Mapped + $FE0000].L
            Mapped: MOVE.W #$0700,[$008000].L    ; context 0, segment 0: memory 0-$1FFFF
                    MOVE.W #$0000,[$008008].L
                    MOVE.W #$0900,[$FC8000].L
                    MOVE.W #$0000,[$FC8008].L
                    MOVE.W #$0F00,[$FE8000].L
                    MOVE.W #$0000,[$FE8008].L
                    TST.W [$FCE00A].L            ; context 1
                    MOVE.W #$07FF,[$008000].L    ; context 1, segment 0: one page at $10000
                    MOVE.W #$0080,[$008008].L
                    MOVE.W #$0F00,[$FE8000].L    ; context 1, segment 127: the ROM, for the user program
                    MOVE.W #$0000,[$FE8008].L
                    TST.W [$FCE012].L
                    LEA [Fault + $FE0000].L,A0   ; the bus error vector, in memory
                    MOVE.L A0,[$0008].L
                    LEA [$1000].W,A0
                    MOVE A0,USP
                    MOVE #$0000,SR                ; user mode
                    MOVE.W #$5555,[$0100].L      ; inside the page
                    MOVE.W #$AAAA,[$0200].L      ; past it
            Done:   BRA Done
            Fault:  MOVEQ #-1,D7
                    BRA Fault
            """), LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);

        M68000Processor<LisaBus> processor = new(bus);
        processor.Reset();
        Run(processor, instructions: 24);

        bus.Ram[0x10100..0x10102].ToArray().Should().Equal(0x55, 0x55);
        bus.Ram[0x10200..0x10202].ToArray().Should().Equal(0x00, 0x00);
        processor.Registers.D7.Should().Be(0xFFFF_FFFFu);
    }

    /// <summary>
    ///  The MMU's registers are at bit 15 in special I/O, the segment in bits 17-23 and bit 3 picking the origin;
    ///  a byte write changes its half. Bit 16 set reaches nothing.
    /// </summary>
    [TestMethod]
    public void SpecialIoReachesTheRegisters()
    {
        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        bus.Write(0x0A_8008, s_supervisorWord, 0x0123).Should().Be(BusResponse.Acknowledged);
        bus.Write(0x0A_BFF0, s_supervisorWord, 0x0567).Should().Be(BusResponse.Acknowledged);
        bus.Write(0x0A_8000, s_lowerByte, 0x9999).Should().Be(BusResponse.Acknowledged);

        bus.Mmu.ReadOrigin(5).Should().Be(0x123);
        bus.Mmu.ReadLimit(5).Should().Be(0x599);
        bus.Read(0x0A_800E, s_supervisorWord, out ushort origin).Should().Be(BusResponse.Acknowledged);
        origin.Should().Be(0x123);
        bus.Read(0x0B_0000, s_supervisorWord, out _).Should().Be(BusResponse.BusError);
    }

    /// <summary>
    ///  Out of setup mode, a special I/O segment decodes the logical address, whatever its origin: segment 127
    ///  reaches its own registers.
    /// </summary>
    [TestMethod]
    public void SpecialSegmentsDecodeTheLogicalAddress()
    {
        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        Map(bus, segment: 127, origin: 0x123, limit: 0xF00);
        bus.Mmu.IsSetup = false;

        bus.Read(0xFE_8008, s_supervisorWord, out ushort origin).Should().Be(BusResponse.Acknowledged);
        origin.Should().Be(0x123);
    }

    /// <summary>
    ///  The boot ROM is at every special I/O address with bits 14-16 clear, and ignores writes.
    /// </summary>
    [TestMethod]
    public void BootRomMirrorsInSpecialIo()
    {
        byte[] rom = new byte[LisaBus.BootRomSize];
        rom[0x3FFE] = 0xAB;
        rom[0x3FFF] = 0xCD;
        LisaBus bus = new(rom, LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);

        bus.Read(0x00_3FFE, s_supervisorWord, out ushort value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(0xABCD);
        bus.Read(0xFE_3FFE, s_lowerByte, out value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(0xABCD);
        bus.Write(0xFE_3FFE, s_supervisorWord, 0).Should().Be(BusResponse.Acknowledged);
        bus.Read(0xFE_3FFE, s_supervisorWord, out value);
        value.Should().Be(0xABCD);

        Map(bus, segment: 127, origin: 0, limit: 0xF00);
        bus.Mmu.IsSetup = false;
        bus.Read(0xFE_7FFE, s_supervisorWord, out _).Should().Be(BusResponse.BusError, "bit 14 set is neither");
    }

    /// <summary>
    ///  Each pair of latch addresses resets then sets one latch, on a read or a write of either byte, through the
    ///  latches' 2K block.
    /// </summary>
    /// <param name="write">Whether to write rather than read.</param>
    /// <param name="strobes">The byte or word the access strobes.</param>
    [TestMethod]
    [DataRow(false, M68000DataStrobes.Word)]
    [DataRow(false, M68000DataStrobes.Upper)]
    [DataRow(false, M68000DataStrobes.Lower)]
    [DataRow(true, M68000DataStrobes.Lower)]
    [DataRow(true, M68000DataStrobes.Upper)]
    public void LatchesFollowTheirAddresses(bool write, M68000DataStrobes strobes)
    {
        LisaBus bus = MappedIo();
        M68000BusAccess access = new(M68000FunctionCode.SupervisorData, strobes);
        void Touch(uint offset)
        {
            BusResponse response = write
                ? bus.Write(0xFC_0000 | offset, access, 0)
                : bus.Read(0xFC_0000 | offset, access, out _);

            response.Should().Be(BusResponse.Acknowledged);
        }

        foreach (uint offset in (uint[])[0xE002, 0xE006, 0xE00A, 0xE00E, 0xE016, 0xE01A, 0xE01E])
        {
            Touch(offset);
        }

        bus.DiagnosticOne.Should().BeTrue();
        bus.DiagnosticTwo.Should().BeTrue();
        bus.Mmu.Context.Should().Be(3);
        bus.SoftErrorDetect.Should().BeTrue();
        bus.Video.InterruptEnabled.Should().BeTrue();
        bus.HardErrorDetect.Should().BeTrue();

        foreach (uint offset in (uint[])[0xE000, 0xE004, 0xE7E8, 0xE00C, 0xE014, 0xE018, 0xE01C])
        {
            Touch(offset);
        }

        bus.DiagnosticOne.Should().BeFalse();
        bus.DiagnosticTwo.Should().BeFalse();
        bus.Mmu.Context.Should().Be(0, "$E7E8 mirrors $E008");
        bus.SoftErrorDetect.Should().BeFalse();
        bus.Video.InterruptEnabled.Should().BeFalse();
        bus.HardErrorDetect.Should().BeFalse();

        Touch(0xE010);
        bus.Mmu.IsSetup.Should().BeTrue();
    }

    /// <summary>
    ///  The video address latch is the even byte of its block; the memory error latch reads $FFFF with no error; the
    ///  status register reads through its block; empty slots read $FFFF; and an address no device answers yet
    ///  ends in a bus error.
    /// </summary>
    [TestMethod]
    public void IoRegistersAnswer()
    {
        LisaBus bus = MappedIo();
        bus.Video.Page.Should().Be(LisaVideo.PageAtReset);
        bus.Write(0xFC_E800, s_upperByte, 0x2A2A).Should().Be(BusResponse.Acknowledged);
        bus.Video.Page.Should().Be(0x2A);
        bus.Write(0xFC_E800, s_lowerByte, 0x1515).Should().Be(BusResponse.Acknowledged);
        bus.Video.Page.Should().Be(0x2A);
        bus.Read(0xFC_EFFE, s_upperByte, out ushort value).Should().Be(BusResponse.Acknowledged);
        (value >> 8).Should().Be(0x2A);

        bus.Read(0xFC_F000, s_supervisorWord, out value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(0xFFFF);
        bus.Read(0xFC_FFFE, s_supervisorWord, out value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(Status);
        bus.Read(0xFC_2000, s_supervisorWord, out value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(0xFFFF);
        bus.Read(0xFC_D400, s_lowerByte, out _).Should().Be(BusResponse.BusError); // nothing answers here
    }

    /// <summary>
    ///  Reset enters setup mode in context 0 and clears the latches, and leaves memory and the MMU's registers.
    /// </summary>
    [TestMethod]
    public void ResetKeepsMemoryAndRegisters()
    {
        LisaBus bus = MappedIo();
        bus.Ram[0x100] = 0x42;
        foreach (uint offset in (uint[])[0xE002, 0xE006, 0xE00A, 0xE016, 0xE01A, 0xE01E])
        {
            bus.Read(0xFC_0000 | offset, s_supervisorWord, out _);
        }

        bus.Write(0xFC_E800, s_upperByte, 0x1000);
        bus.Reset();

        bus.Mmu.IsSetup.Should().BeTrue();
        bus.Mmu.Context.Should().Be(0);
        bus.DiagnosticOne.Should().BeFalse();
        bus.DiagnosticTwo.Should().BeFalse();
        bus.SoftErrorDetect.Should().BeFalse();
        bus.Video.InterruptEnabled.Should().BeFalse();
        bus.HardErrorDetect.Should().BeFalse();
        bus.Video.Page.Should().Be(LisaVideo.PageAtReset);
        bus.Ram[0x100].Should().Be(0x42);
        bus.Mmu.ReadLimit(126).Should().Be(0x900);
    }

    /// <summary>
    ///  Byte writes to memory change only the strobed half; above the installed memory, a read gives 0 and a write is
    ///  lost, with no bus error.
    /// </summary>
    [TestMethod]
    public void MemoryHonorsStrobesAndSize()
    {
        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState, ramSize: 0x2_0000);
        Map(bus, segment: 0, origin: 0, limit: 0x700);
        bus.Mmu.IsSetup = false;

        bus.Write(0x00_0100, s_upperByte, 0x1111).Should().Be(BusResponse.Acknowledged);
        bus.Write(0x00_0100, s_lowerByte, 0x2222).Should().Be(BusResponse.Acknowledged);
        bus.Read(0x00_0100, s_supervisorWord, out ushort value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(0x1122);

        Map(bus, segment: 1, origin: 0x100, limit: 0x700);
        bus.Write(0x02_0000, s_supervisorWord, 0x1234).Should().Be(BusResponse.Acknowledged);
        bus.Read(0x02_0000, s_supervisorWord, out value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(0);
    }

    /// <summary>
    ///  Interrupt acknowledges are autovectored.
    /// </summary>
    [TestMethod]
    public void InterruptsAreAutovectored()
    {
        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        M68000BusAccess acknowledge = new(M68000FunctionCode.CpuSpace, M68000DataStrobes.Lower);
        BusResponse response = bus.Read(0xFF_FFF4, acknowledge, out _);
        response.Ending.Should().Be(BusEnding.Peripheral);
        response.WaitClocks.Should().Be(6, "it ends with the E clock");
    }

    /// <summary>
    ///  A memory cycle starts on a clock that is a multiple of 4, the bus holding the 68000 until then; an interrupt
    ///  acknowledge doesn't wait.
    /// </summary>
    [TestMethod]
    public void MemoryCyclesKeepStepWithTheVideo()
    {
        LisaBus bus = MappedIo();
        M68000BusAccess acknowledge = new(M68000FunctionCode.CpuSpace, M68000DataStrobes.Lower);
        foreach ((ulong clock, int wait, int acknowledgeWait) in (ReadOnlySpan<(ulong, int, int)>)[(0, 0, 6), (1, 3, 15), (2, 2, 14), (3, 1, 13), (4, 0, 12), (7, 1, 9)])
        {
            bus.RunTo(clock);
            bus.Read(0xFC_F800, s_supervisorWord, out _).WaitClocks.Should().Be((byte)wait);
            bus.Write(0xFC_E800, s_upperByte, 0x3F00).WaitClocks.Should().Be((byte)wait);
            // The acknowledge waits for E alone, to the first fall at least ten clocks on.
            bus.Read(0xFF_FFF4, acknowledge, out _).WaitClocks.Should().Be((byte)acknowledgeWait);
        }
    }

    /// <summary>
    ///  The serial controller's ports are on the low byte at <c>$D241</c>-<c>$D247</c>: channel B's control and data,
    ///  then channel A's, two apart, repeating every eight bytes through <c>$D000</c>-<c>$D3FF</c>.
    /// </summary>
    [TestMethod]
    public void SerialControllerAnswersAtD241()
    {
        LisaBus bus = MappedIo();
        bus.Write(0xFC_D243, s_lowerByte, 0x02).Should().Be(BusResponse.Acknowledged);
        bus.Write(0xFC_D243, s_lowerByte, 0x5A).Should().Be(BusResponse.Acknowledged);
        bus.Write(0xFC_D241, s_lowerByte, 0x0C).Should().Be(BusResponse.Acknowledged);
        bus.Write(0xFC_D241, s_lowerByte, 0x34).Should().Be(BusResponse.Acknowledged);
        bus.Scc.WriteRegister(channelB: false, 2).Should().Be(0x5A);
        bus.Scc.WriteRegister(channelB: true, 12).Should().Be(0x34);

        bus.Write(0xFC_D243, s_lowerByte, 0x02);
        bus.Read(0xFC_D243, s_lowerByte, out ushort value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(0xFF5A);
        bus.Read(0xFC_D241, s_lowerByte, out value).Should().Be(BusResponse.Acknowledged);
        const int Ready = Scc8530.CarrierDetect | Scc8530.ClearToSend;
        const int Empty = Scc8530.TransmitBufferEmpty | Scc8530.TransmitUnderrun;
        value.Should().Be(0xFF00 | Empty | Ready, "the far end is ready");

        // Channel B in local loopback, its receiver and transmitter enabled, gets what its data port sends.
        foreach ((byte register, byte setting) in (ReadOnlySpan<(byte, byte)>)[(3, 0xC1), (5, 0x68), (14, 0x10)])
        {
            bus.Write(0xFC_D241, s_lowerByte, register);
            bus.Write(0xFC_D241, s_lowerByte, setting);
        }

        bus.Write(0xFC_D245, s_lowerByte, 0x77).Should().Be(BusResponse.Acknowledged);
        bus.Read(0xFC_D245, s_lowerByte, out value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(0xFF77);
        bus.Read(0xFC_D247, s_upperByte, out value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(0xFFFF, "the upper byte is not the controller's");
        bus.Write(0xFC_D203, s_lowerByte, 0x02);
        bus.Read(0xFC_D203, s_lowerByte, out value).Should().Be(BusResponse.Acknowledged);
        value.Should().Be(0xFF5A, "$D203 is channel A's control port again");
    }

    /// <summary>
    ///  The serial controller runs on the bus's clock with its 4 MHz PCLK: set up as the boot ROM's loopback test sets
    ///  channel B, a character takes 768 PCLK clocks, 979 68000 clocks rounded up, and with WR1's transmit and WR9's
    ///  master enables the emptied transmit buffer requests level 6.
    /// </summary>
    [TestMethod]
    public void SerialControllerTimesCharactersAndInterruptsAtLevel6()
    {
        LisaBus bus = MappedIo();
        ReadOnlySpan<(byte Register, byte Value)> settings =
        [
            (4, 0x4D), (11, 0x50), (12, 0), (13, 0), (14, 0x13), (3, 0xC1), (5, 0xEA), (1, 0x02), (9, 0x08)
        ];

        foreach ((byte register, byte setting) in settings)
        {
            bus.Write(0xFC_D241, s_lowerByte, register);
            bus.Write(0xFC_D241, s_lowerByte, setting);
        }

        bus.Scc.CharacterTicks(channelB: true).Should().Be(979);
        bus.InterruptLevel.Should().Be(0);
        bus.Write(0xFC_D245, s_lowerByte, 0x77);
        bus.InterruptLevel.Should().Be(6);

        bus.RunTo(978);
        bus.Read(0xFC_D241, s_lowerByte, out ushort value);
        (value & Scc8530.ReceiveCharacterAvailable).Should().Be(0);
        bus.RunTo(979);
        bus.Read(0xFC_D241, s_lowerByte, out value);
        (value & Scc8530.ReceiveCharacterAvailable).Should().Be(Scc8530.ReceiveCharacterAvailable);
    }

    /// <summary>
    ///  The serial ports are the controller's channels: what channel B sends reaches serial port B's output as its last
    ///  bit leaves, and the host's characters reach channel B's receiver at the line's rate, each once the receiver is
    ///  empty, and wait while it is disabled.
    /// </summary>
    [TestMethod]
    public void SerialPortsCarryTheHostsCharacters()
    {
        LisaBus bus = MappedIo();
        bus.SerialA.Device.Id.Should().Be("serialA");
        bus.SerialB.Device.Id.Should().Be("serialB");
        ReadOnlySpan<(byte Register, byte Value)> settings =
        [
            (4, 0x4D), (11, 0x50), (12, 0), (13, 0), (14, 0x03), (5, 0xEA)
        ];

        foreach ((byte register, byte setting) in settings)
        {
            bus.Write(0xFC_D241, s_lowerByte, register);
            bus.Write(0xFC_D241, s_lowerByte, setting);
        }

        bus.SerialB.CyclesPerCharacter.Should().Be(979);
        bus.Write(0xFC_D245, s_lowerByte, 'A');
        bus.RunTo(978);
        bus.SerialB.Device.Held.ToArray().Should().BeEmpty("the character's last bit hasn't left");
        bus.RunTo(979);
        bus.SerialB.Device.Held.ToArray().Should().Equal((byte)'A');
        bus.SerialA.Device.Held.ToArray().Should().BeEmpty();

        bus.SerialB.Device.Input.Should().BeSameAs(bus.SerialB.Sender);
        bus.SerialB.Sender.Send("hi"u8);
        bus.RunTo(990);
        bus.SerialB.Sender.Pending.Should().Be(2, "the receiver is disabled");

        bus.Write(0xFC_D241, s_lowerByte, 3);
        bus.Write(0xFC_D241, s_lowerByte, 0xC1);
        bus.RunTo(1000);
        bus.Read(0xFC_D241, s_lowerByte, out ushort value);
        (value & Scc8530.ReceiveCharacterAvailable).Should().Be(Scc8530.ReceiveCharacterAvailable);
        bus.Read(0xFC_D245, s_lowerByte, out value);
        (value & 0xFF).Should().Be('h');

        // 'h' went at the call that ran from 990, so the line is busy until 979 clocks after that.
        bus.RunTo(1968);
        bus.RunTo(1969);
        bus.Read(0xFC_D241, s_lowerByte, out value);
        (value & Scc8530.ReceiveCharacterAvailable).Should().Be(0, "the line is busy with 'h' for 979 clocks");
        bus.RunTo(1970);
        bus.Read(0xFC_D245, s_lowerByte, out value);
        (value & 0xFF).Should().Be('i');
        bus.SerialB.Sender.Pending.Should().Be(0);
    }

    /// <summary>
    ///  A serial port's far end is a ready device by default, asserting DCD and CTS; not ready, it asserts neither, and
    ///  with auto enables on the channel then holds what it would send and takes nothing from the host until it is.
    /// </summary>
    [TestMethod]
    public void ModemLinesHoldTheLine()
    {
        LisaBus bus = MappedIo();
        const int Ready = Scc8530.CarrierDetect | Scc8530.ClearToSend;
        bus.SerialB.FarEndReady.Should().BeTrue();
        bus.Read(0xFC_D241, s_lowerByte, out ushort value);
        (value & Ready).Should().Be(Ready);

        bus.SerialB.FarEndReady = false;
        bus.Read(0xFC_D241, s_lowerByte, out value);
        (value & Ready).Should().Be(0);
        bus.Read(0xFC_D243, s_lowerByte, out value);
        (value & Ready).Should().Be(Ready, "channel A's far end is still ready");

        // Auto enables, the receiver and the transmitter on, a character at once (the transmit clock has no rate).
        foreach ((byte register, byte setting) in (ReadOnlySpan<(byte, byte)>)[(3, 0xE1), (5, 0xEA)])
        {
            bus.Write(0xFC_D241, s_lowerByte, register);
            bus.Write(0xFC_D241, s_lowerByte, setting);
        }

        bus.SerialB.DataTerminalReady.Should().BeTrue();
        bus.SerialB.RequestToSend.Should().BeTrue();
        bus.Write(0xFC_D245, s_lowerByte, 'A');
        bus.SerialB.Sender.Send("h"u8);
        bus.RunTo(100);
        bus.SerialB.Device.Held.ToArray().Should().BeEmpty("CTS is off");
        bus.SerialB.Sender.Pending.Should().Be(1, "DCD is off");

        bus.SerialB.FarEndReady = true;
        bus.SerialB.Device.Held.ToArray().Should().Equal((byte)'A');
        bus.RunTo(200);
        bus.SerialB.Sender.Pending.Should().Be(0);
        bus.Read(0xFC_D245, s_lowerByte, out value);
        (value & 0xFF).Should().Be('h');
    }

    /// <summary>
    ///  A byte written while DIAG2 is set has bad parity: read back with hard error detection on, it latches a hard
    ///  error, which requests level 7, clears status bit 1 and holds the address over 32 in the error latch, until
    ///  detection is masked. Reading only the good byte of the word, or with detection masked, latches nothing.
    /// </summary>
    [TestMethod]
    public void BadParityLatchesAHardError()
    {
        LisaBus bus = MappedIo();
        Map(bus, segment: 0, origin: 0, limit: 0x700);

        bus.Read(0xFC_E006, s_supervisorWord, out _);
        bus.Write(0x00_0460, s_upperByte, 0x1234);
        bus.Read(0xFC_E004, s_supervisorWord, out _);
        bus.Write(0x00_0480, s_supervisorWord, 0x5678);

        bus.Read(0x00_0460, s_supervisorWord, out _);
        bus.HardError.Should().BeFalse("detection is masked");
        bus.Read(0xFC_E01E, s_supervisorWord, out _);
        bus.HardErrorDetect.Should().BeTrue();
        bus.Read(0x00_0460, s_lowerByte, out _);
        bus.Read(0x00_0480, s_supervisorWord, out _);
        bus.HardError.Should().BeFalse("the bad byte wasn't read");

        bus.Read(0x00_0460, s_supervisorWord, out ushort value);
        value.Should().Be(0x1200);
        bus.HardError.Should().BeTrue();
        bus.InterruptLevel.Should().Be(7);
        bus.Read(0xFC_F800, s_supervisorWord, out value);
        (value & LisaBus.StatusNoHardError).Should().Be(0);
        bus.Read(0xFC_F000, s_supervisorWord, out value);
        value.Should().Be((0x0460 >> 5) & 0xFFFE, "A6-A20, and bit 0 clear for a CPU access");

        bus.Read(0xFC_E01C, s_supervisorWord, out _);
        bus.HardError.Should().BeFalse();
        bus.InterruptLevel.Should().Be(0);

        // A good write clears the bad parity.
        bus.Write(0x00_0460, s_supervisorWord, 0x1234);
        bus.Read(0xFC_E01E, s_supervisorWord, out _);
        bus.Read(0x00_0460, s_supervisorWord, out _);
        bus.HardError.Should().BeFalse();
    }

    /// <summary>
    ///  The video checks the parity of the words it shows once a frame, as it ends the picture: a bad byte on screen
    ///  latches a hard error with bit 0 of the error latch set for a video access, again each frame after detection is
    ///  masked and unmasked, until the word is written again. A bad byte off screen latches nothing.
    /// </summary>
    [TestMethod]
    public void VideoLatchesBadParityOnScreen()
    {
        // Page $2B of 2 MB ($158000) mixes ones and zeros in A15-A20; segment 1 maps it at $020000.
        const int Screen = 0x15_8000;
        LisaBus bus = MappedIo(ramSize: 0x20_0000);
        Map(bus, segment: 0, origin: 0, limit: 0x700);
        Map(bus, segment: 1, origin: Screen >> 9, limit: 0x700);
        bus.Write(0xFC_E800, s_upperByte, 0x2B00);
        ulong picture = (ulong)(bus.Video.InterruptState * LisaVideo.ClocksPerState);
        ulong frame = (ulong)bus.Video.CyclesPerFrame;

        bus.Read(0xFC_E006, s_supervisorWord, out _);
        bus.Write(0x00_8000, s_lowerByte, 0x0012);
        bus.Read(0xFC_E004, s_supervisorWord, out _);
        bus.Read(0xFC_E01E, s_supervisorWord, out _);
        bus.RunTo(picture);
        bus.HardError.Should().BeFalse("the bad byte is off the screen's page");

        bus.Read(0xFC_E006, s_supervisorWord, out _);
        bus.Write(0x02_0400, s_upperByte, 0x3400);
        bus.Read(0xFC_E004, s_supervisorWord, out _);
        bus.RunTo(picture + frame - 1);
        bus.HardError.Should().BeFalse("the video hasn't ended the picture since");
        bus.RunTo(picture + frame);
        bus.HardError.Should().BeTrue();
        bus.InterruptLevel.Should().Be(7);
        bus.Read(0xFC_F000, s_supervisorWord, out ushort value);
        value.Should().Be(0xAC21, "A15-A20 ($2B) in bits 10-15, A6-A14 in bits 1-9 here, and bit 0 set for video");

        bus.Read(0xFC_E01C, s_supervisorWord, out _);
        bus.Read(0xFC_E01E, s_supervisorWord, out _);
        bus.HardError.Should().BeFalse();
        bus.RunTo(picture + (2 * frame));
        bus.HardError.Should().BeTrue("the word is still bad");

        bus.Read(0xFC_E01C, s_supervisorWord, out _);
        bus.Read(0xFC_E01E, s_supervisorWord, out _);
        bus.Write(0x02_0400, s_supervisorWord, 0x3400);
        bus.RunTo(picture + (3 * frame));
        bus.HardError.Should().BeFalse("writing the word again cleared its parity");
    }

    /// <summary>
    ///  Peek reads what the 68000 would, byte by byte, without side effects: memory, the boot ROM and the MMU's
    ///  registers, the floppy disk controller's shared RAM and a VIA's registers on the odd bytes, the status register
    ///  and the error latch; a latch is not set by it, and the serial controller, the empty slots and what ends in a bus
    ///  error read <c>$FF</c>.
    /// </summary>
    [TestMethod]
    public void PeekReadsWithoutSideEffects()
    {
        byte[] rom = new byte[LisaBus.BootRomSize];
        rom[0x0102] = 0x4E;
        rom[0x0103] = 0x71;
        LisaBus bus = new(rom, LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        Map(bus, segment: 0, origin: 0, limit: 0x700);
        Map(bus, segment: 1, origin: 0x800, limit: 0x700);
        Map(bus, segment: 126, origin: 0, limit: 0x900);
        Map(bus, segment: 127, origin: 0, limit: 0xF00);
        bus.Mmu.IsSetup = false;
        bus.Ram[0x0123] = 0x5A;
        bus.Floppy.Ram[3] = 0x77;
        bus.KeyboardVia.Write(3, 0x3C);

        bus.Peek(0x00_0123, supervisor: true).Should().Be(0x5A);
        bus.Area(0x00_0123, supervisor: true, write: false).Should().Be(LisaMemoryArea.Ram);
        bus.Peek(0x02_0000, supervisor: true).Should().Be(0, "segment 1 is above the 1 MB of memory");
        bus.Area(0x02_0000, supervisor: true, write: false).Should().Be(LisaMemoryArea.None);
        bus.Peek(0xFE_0102, supervisor: true).Should().Be(0x4E);
        bus.Peek(0xFE_0103, supervisor: true).Should().Be(0x71);
        bus.Area(0xFE_0103, supervisor: true, write: false).Should().Be(LisaMemoryArea.Rom);
        bus.Peek(0xFC_8000, supervisor: true).Should().Be(0xFF, "an empty slot");
        bus.Peek(0xFE_8000, supervisor: true).Should().Be(0x0F, "segment 127's limit's high byte");
        bus.Peek(0xFE_8001, supervisor: true).Should().Be(0x00);
        bus.Area(0xFC_E001, supervisor: true, write: false).Should().Be(LisaMemoryArea.Board);
        bus.Area(0xFE_8001, supervisor: true, write: false).Should().Be(LisaMemoryArea.MmuRegisters);

        bus.Peek(0xFC_C007, supervisor: true).Should().Be(0x77);
        bus.Area(0xFC_C007, supervisor: true, write: false).Should().Be(LisaMemoryArea.FloppyRam);
        bus.Peek(0xFC_C006, supervisor: true).Should().Be(0xFF);
        bus.Area(0xFC_C006, supervisor: true, write: false).Should().Be(LisaMemoryArea.None);
        bus.Peek(0xFC_DD87, supervisor: true).Should().Be(0x3C, "the keyboard VIA's DDRA");
        bus.Area(0xFC_DD87, supervisor: true, write: false).Should().Be(LisaMemoryArea.Devices);
        bus.Peek(0xFC_D241, supervisor: true).Should().Be(0xFF);
        bus.Peek(0xFC_0001, supervisor: true).Should().Be(0xFF);
        bus.Area(0xFC_0001, supervisor: true, write: false).Should().Be(LisaMemoryArea.Slots);
        bus.Peek(0x04_0000, supervisor: true).Should().Be(0xFF, "segment 2 is invalid");
        bus.Area(0x04_0000, supervisor: true, write: false).Should().Be(LisaMemoryArea.None);

        bus.Read(0xFC_F800, s_supervisorWord, out ushort status);
        bus.Peek(0xFC_F800, supervisor: true).Should().Be((byte)(status >> 8));
        bus.Peek(0xFC_F801, supervisor: true).Should().Be((byte)status);
        bus.Peek(0xFC_F001, supervisor: true).Should().Be(0xFF, "the error latch holds $FFFF");
        bus.Peek(0xFC_E002, supervisor: true).Should().Be(0);
        bus.DiagnosticOne.Should().BeFalse("a peek sets no latch");
    }

    /// <summary>
    ///  TryPoke writes main memory and the floppy disk controller's shared RAM where the 68000 reads them, a read-only
    ///  segment's too, with good parity even while DIAG2 is set, and nothing else: not the boot ROM, nor the shared RAM
    ///  while DIS is set.
    /// </summary>
    [TestMethod]
    public void TryPokeWritesOnlyRam()
    {
        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        Map(bus, segment: 0, origin: 0, limit: 0x700);
        Map(bus, segment: 1, origin: 0, limit: 0x500);
        Map(bus, segment: 126, origin: 0, limit: 0x900);
        Map(bus, segment: 127, origin: 0, limit: 0xF00);
        bus.Mmu.IsSetup = false;

        bus.Read(0xFC_E006, s_supervisorWord, out _);
        bus.DiagnosticTwo.Should().BeTrue();
        bus.TryPoke(0x00_0042, supervisor: true, 0x99).Should().BeTrue();
        bus.Ram[0x42].Should().Be(0x99);
        bus.Read(0xFC_E01E, s_supervisorWord, out _);
        bus.Read(0x00_0042, s_supervisorWord, out _);
        bus.HardError.Should().BeFalse("the poke stored good parity");

        bus.TryPoke(0xFC_C003, supervisor: true, 0x11).Should().BeTrue();
        bus.Floppy.Ram[1].Should().Be(0x11);
        bus.TryPoke(0x02_0043, supervisor: true, 0x22).Should().BeTrue("segment 1 is read-only, but the 68000 reads it");
        bus.Ram[0x43].Should().Be(0x22);
        bus.Area(0x02_0043, supervisor: true, write: true).Should().Be(LisaMemoryArea.None);
        bus.TryPoke(0xFE_0000, supervisor: true, 0).Should().BeFalse();
        bus.TryPoke(0xFC_C002, supervisor: true, 0).Should().BeFalse("the shared RAM is on the odd bytes");

        bus.Floppy.SetLatch(LisaFloppyController.DisableLatch, value: true);
        bus.Area(0xFC_C003, supervisor: true, write: false).Should().Be(LisaMemoryArea.None);
        bus.TryPoke(0xFC_C003, supervisor: true, 0x33).Should().BeFalse("the controller doesn't answer while DIS is set");
        bus.Floppy.Ram[1].Should().Be(0x11);
    }

    /// <summary>
    ///  The bus records its last cycle for the machine's <see cref="LisaMachine.LastCycle"/>: the address, the word,
    ///  and whether it read program space, until cleared.
    /// </summary>
    [TestMethod]
    public void RecordsTheLastAccess()
    {
        byte[] rom = new byte[LisaBus.BootRomSize];
        rom[0x0100] = 0x4E;
        rom[0x0101] = 0x75;
        LisaBus bus = new(rom, LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState);
        Map(bus, segment: 126, origin: 0, limit: 0x900);
        Map(bus, segment: 127, origin: 0, limit: 0xF00);
        bus.Mmu.IsSetup = false;
        M68000BusAccess program = new(M68000FunctionCode.SupervisorProgram, M68000DataStrobes.Word);
        bus.Read(0xFE_0100, program, out ushort value);
        value.Should().Be(0x4E75);
        bus.LastOperation.Should().Be(Retrocore.Cpu.BusOperation.Read);
        bus.LastAddress.Should().Be(0xFE_0100u);
        bus.LastValue.Should().Be(value);
        bus.LastWasProgram.Should().BeTrue();

        bus.Write(0xFC_C001, s_lowerByte, 0x1234);
        bus.LastOperation.Should().Be(Retrocore.Cpu.BusOperation.Write);
        bus.LastValue.Should().Be(0x1234);
        bus.LastWasProgram.Should().BeFalse();

        bus.ClearLastAccess();
        bus.LastOperation.Should().Be(Retrocore.Cpu.BusOperation.None);
    }

    private static LisaBus MappedIo(int ramSize = 0x10_0000)
    {
        LisaBus bus = new(new byte[LisaBus.BootRomSize], LisaVideoProms.Synthetic, LisaVideoProms.IdleCop, LisaVideoProms.IdleFloppy, LisaVideoProms.IdleFloppyState, ramSize);
        Map(bus, segment: 126, origin: 0, limit: 0x900);
        bus.Mmu.IsSetup = false;
        return bus;
    }

    private static void Map(LisaBus bus, int segment, ushort origin, ushort limit)
    {
        bus.Mmu.WriteOrigin(segment, origin);
        bus.Mmu.WriteLimit(segment, limit);
    }

    /// <summary>
    ///  Assembles a 68000 program into a 16K boot ROM image, at offset 0.
    /// </summary>
    /// <param name="source">The source.</param>
    /// <returns>The ROM image.</returns>
    internal static byte[] Rom(string source)
    {
        AssemblyResult result = new NativeAssembler().Assemble(
            new AssemblySource(source),
            new AssemblyOptions(M68000Isa.Name, 0, LisaBus.BootRomSize));

        result.Diagnostics.Should().BeEmpty();
        byte[] rom = new byte[LisaBus.BootRomSize];
        result.Sections[0].Bytes.Span.CopyTo(rom);
        return rom;
    }

    private static void Run(M68000Processor<LisaBus> processor, int instructions)
    {
        for (int count = 0; count < instructions; count++)
        {
            do
            {
                processor.Step();
            }
            while (!processor.IsInstructionBoundary);
        }
    }
}
