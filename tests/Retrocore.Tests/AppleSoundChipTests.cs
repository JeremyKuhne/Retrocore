// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;

namespace Retrocore.Tests;

/// <summary>
///  The original Apple Sound Chip: its buffers, its waves and its registers.
/// </summary>
[TestClass]
public sealed class AppleSoundChipTests
{
    private const uint Mode = 0x801;
    private const uint Control = 0x802;
    private const uint BufferControl = 0x803;
    private const uint Status = 0x804;
    private const uint Volume = 0x806;
    private const uint Rate = 0x807;
    private const uint SecondBuffer = 0x400;
    private const byte Buffers = 1;
    private const byte Waves = 2;
    private const byte Stereo = 2;

    // A sample of the Macintosh's rate at its 15.6672 MHz.
    private const ulong Clock = 15_667_200;
    private const ulong Sample = 704;

    private readonly AppleSoundChip _chip = new(Clock);
    private ulong _now;

    /// <summary>
    ///  A buffer's samples play in order, one a period, in both channels without stereo, and the last one stays.
    /// </summary>
    [TestMethod]
    public void BufferPlaysInOrder()
    {
        _chip.Write(Mode, Buffers);
        foreach (byte value in (ReadOnlySpan<byte>)[0xC0, 0x40, 0xA0]) { _chip.Write(0x123, value); }
        _chip.Write(SecondBuffer, 0xFF);
        _chip.Waiting(second: false).Should().Be(3);
        _chip.Waiting(second: true).Should().Be(0, "one buffer is used");

        List<float> levels = [];
        for (int i = 0; i < 4; i++)
        {
            Play(samples: 1);
            levels.Add(_chip.Left);
            _chip.Right.Should().Be(_chip.Left);
        }

        levels.Should().Equal(0.5f, -0.5f, 0.25f, 0.25f);
        _chip.RunTo(_now - 1);
        _chip.Waiting(second: false).Should().Be(0);
    }

    /// <summary>
    ///  In stereo each channel has its buffer, and bit 7 of the buffers' control empties both.
    /// </summary>
    [TestMethod]
    public void StereoHasTwoBuffers()
    {
        _chip.Write(Mode, Buffers);
        _chip.Write(Control, Stereo);
        for (int i = 0; i < 2; i++)
        {
            _chip.Write(0, 0xC0);
            _chip.Write(SecondBuffer, 0x40);
        }

        Play(samples: 1);
        _chip.Left.Should().Be(0.5f);
        _chip.Right.Should().Be(-0.5f);
        _chip.Waiting(second: true).Should().Be(1);
        _chip.Write(BufferControl, 0x80);
        _chip.InterruptRequest.Should().BeFalse();
        _chip.Read(Status).Should().Be(0x0A, "both are empty");
        _chip.Waiting(second: false).Should().Be(0);
        _chip.Waiting(second: true).Should().Be(0);
    }

    /// <summary>
    ///  A buffer interrupts as it gets full, half empty and empty; a read of the status clears it and the interrupt,
    ///  and a debugger's look doesn't. A sample for a full buffer is lost.
    /// </summary>
    /// <param name="second">Whether it is the second buffer.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void StatusAndInterrupts(bool second)
    {
        int shift = second ? 2 : 0;
        uint buffer = second ? SecondBuffer : 0;
        _chip.Write(Mode, Buffers);
        _chip.Write(Control, Stereo);
        for (int i = 0; i < 1023; i++) { _chip.Write(buffer, 0x80); }
        _chip.InterruptRequest.Should().BeFalse();
        _chip.Write(buffer, 0x80);
        ExpectInterrupt(2 << shift);
        _chip.Write(buffer, 0x80);
        _chip.Waiting(second).Should().Be(1024);

        Play(samples: 512);
        _chip.InterruptRequest.Should().BeFalse("half is left");
        Play(samples: 1);
        ExpectInterrupt(1 << shift);
        Play(samples: 510);
        _chip.InterruptRequest.Should().BeFalse();
        Play(samples: 1);
        ExpectInterrupt(2 << shift);
        Play(samples: 10);
        _chip.InterruptRequest.Should().BeFalse("it reports being empty once");
    }

    /// <summary>
    ///  Each wave moves on by its step a sample, and the sample nearest to its place plays: two waves to a channel in
    ///  stereo, or all four in both.
    /// </summary>
    [TestMethod]
    public void WavesAreAdded()
    {
        _chip.Write(Mode, Waves);
        for (uint i = 0; i < 0x800; i++) { _chip.Write(i, 0x80); }
        _chip.Write(0x001, 0xC0);
        _chip.Write(0x3FF, 0x80);
        _chip.Write(0x400, 0x40);
        WriteLong(0x814, 0x4000);
        _chip.Peek(0x816).Should().Be(0x40);
        Play(samples: 1);
        _chip.Left.Should().Be((0.5f - 0.5f) / 4, "half a sample's step rounds up to the next");
        _chip.Write(0x400, 0x80);
        Play(samples: 1);
        _chip.Left.Should().Be(0.125f);
        _chip.Right.Should().Be(0.125f);

        _chip.Write(Control, Stereo);
        WriteLong(0x814, 0);
        Play(samples: 1);
        _chip.Left.Should().Be(0.25f);
        _chip.Right.Should().Be(0);

        // A place goes round after the 512th sample.
        WriteLong(0x810, 0xFF_8000);
        WriteLong(0x814, 0x1_0000);
        Play(samples: 1);
        _chip.Peek(0x812).Should().Be(0x80);
        _chip.Left.Should().Be(0.25f);
    }

    /// <summary>
    ///  The rate register has the samples of a second.
    /// </summary>
    /// <param name="rate">The register.</param>
    /// <param name="samples">The samples that play in a 50th of a second, rounded down.</param>
    [TestMethod]
    [DataRow(0, 445)]
    [DataRow(2, 441)]
    [DataRow(3, 882)]
    public void Rates(int rate, int samples)
    {
        _chip.Write(Mode, Buffers);
        _chip.Write(Rate, (byte)rate);
        for (int i = 0; i < 1024; i++) { _chip.Write(0, 0); }
        _chip.RunTo(Clock / 50);
        _chip.Waiting(second: false).Should().Be(1024 - samples);
    }

    /// <summary>
    ///  The volume is the top three bits of its register, a mode that changes empties the buffers, and a reset clears
    ///  the registers but not the memory.
    /// </summary>
    [TestMethod]
    public void RegistersAndReset()
    {
        _chip.Read(0x800).Should().Be(0, "the version");
        _chip.Write(0x800, 0x55);
        _chip.Read(0x800).Should().Be(0);
        _chip.Write(Volume, 0xA0);
        _chip.Volume.Should().Be(5);
        _chip.Write(0x10, 0x77);
        _chip.Read(0xF010).Should().Be(0x77, "only the low 12 address lines count");
        _chip.Write(Mode, Buffers);
        _chip.Write(0, 0);
        _chip.Write(Mode, Buffers);
        _chip.Waiting(second: false).Should().Be(1);
        _chip.Write(Mode, 0);
        _chip.Waiting(second: false).Should().Be(0);
        _chip.Read(0x900).Should().Be(0);

        _chip.Reset();
        _chip.Volume.Should().Be(0);
        _chip.Read(0x10).Should().Be(0x77);
        Action none = () => _ = new AppleSoundChip(0);
        none.Should().Throw<ArgumentOutOfRangeException>();
    }

    private void Play(ulong samples)
    {
        _now += samples * Sample;
        _chip.RunTo(_now);
    }

    private void ExpectInterrupt(int status)
    {
        _chip.InterruptRequest.Should().BeTrue();
        _chip.Peek(Status).Should().Be((byte)status);
        _chip.InterruptRequest.Should().BeTrue();
        _chip.Read(Status).Should().Be((byte)status);
        _chip.InterruptRequest.Should().BeFalse();
        _chip.Read(Status).Should().Be(0);
    }

    private void WriteLong(uint address, uint value)
    {
        for (int i = 0; i < 4; i++) { _chip.Write(address + (uint)i, (byte)(value >> (24 - (i * 8)))); }
    }
}
