// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Buffers.Binary;
using Retrocore.Cpu.Z80;
using Retrocore.Machines.Spectrum;

namespace Retrocore.Tests;

/// <summary>
///  The Spectrum's snapshots, <c>.sna</c> and each version of <c>.z80</c>, each made here by the formats' documents.
/// </summary>
[TestClass]
public class SpectrumSnapshotTests
{
    private const int RamSize = 0xC000;

    // The registers that every file here has.
    private static readonly Z80Registers s_registers = new()
    {
        AF = 0x1122,
        BC = 0x3344,
        DE = 0x5566,
        HL = 0x7788,
        AlternateAF = 0x99AA,
        AlternateBC = 0xBBCC,
        AlternateDE = 0xDDEE,
        AlternateHL = 0x1234,
        IX = 0x5678,
        IY = 0x9ABC,
        SP = 0x8002,
        PC = 0x6789,
        I = 0x3F,
        R = 0xA5,
        Iff1 = true,
        Iff2 = true,
        InterruptMode = 1
    };

    /// <summary>
    ///  A <c>.sna</c> file has its program counter on the stack, which reading takes off.
    /// </summary>
    [TestMethod]
    public void Sna()
    {
        byte[] file = new byte[27 + RamSize];
        file[0] = 0x3F;
        Words(file.AsSpan(1), 0x1234, 0xDDEE, 0xBBCC, 0x99AA, 0x7788, 0x5566, 0x3344, 0x9ABC, 0x5678);
        file[19] = 4;
        file[20] = 0xA5;
        Words(file.AsSpan(21), 0x1122, 0x8000);
        file[25] = 1;
        file[26] = 5;
        Pattern().CopyTo(file, 27);
        Words(file.AsSpan(27 + 0x4000), 0x6789);

        SpectrumSnapshot snapshot = SpectrumSnapshot.Read(file);
        snapshot.Registers.Should().Be(s_registers);
        snapshot.Border.Should().Be(5);
        Ram(snapshot).Should().Equal(file[27..]);

        SpectrumMachine machine = new(SpectrumModel.Spectrum48K, new(new byte[SpectrumRoms.RomSize]));
        machine.Bus.CartridgeSlot.Insert(new(new byte[0x4000]), "a.rom", "ROM");
        machine.Run(1000);
        machine.Load(snapshot);
        machine.Processor.Registers.Should().Be(s_registers);
        machine.Bus.Ula.Border.Should().Be(5);
        machine.Bus.AreaAt(0).Should().Be(SpectrumMemoryArea.Rom);
        machine.Bus.CartridgeSlot.ResetRequired.Should().BeTrue("the cartridge still waits for one");
        machine.Bus.Read(0x4001).Should().Be(file[28]);
        machine.Bus.Read(0xFFFF).Should().Be(file[^1]);
        SpectrumMachine small = new(SpectrumModel.Spectrum16K, new(new byte[SpectrumRoms.RomSize]));
        ((Action)(() => small.Load(snapshot))).Should().Throw<ArgumentException>();

        Words(file.AsSpan(23), 0x0000);
        ((Action)(() => SpectrumSnapshot.Read(file))).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A version 1 <c>.z80</c> file has all the RAM, with runs shortened or not.
    /// </summary>
    /// <param name="shorten">Whether they are.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void Z80Version1(bool shorten)
    {
        byte[] ram = Pattern();
        byte[] header = Z80Header(0x6789);
        header[12] = (byte)(1 | (5 << 1) | (shorten ? 0x20 : 0));
        byte[] file = shorten ? [.. header, .. Shorten(ram), 0x00, 0xED, 0xED, 0x00] : [.. header, .. ram];
        SpectrumSnapshot snapshot = SpectrumSnapshot.Read(file);
        snapshot.Registers.Should().Be(s_registers);
        snapshot.Border.Should().Be(5);
        snapshot.FrameCycle.Should().BeNull();
        Ram(snapshot).Should().Equal(ram);
        ((Action)(() => SpectrumSnapshot.Read(file.AsSpan(0, file.Length - 1)))).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  Versions 2 and 3 have the RAM in pages, and version 3 the place in the frame, which counts down in quarters.
    /// </summary>
    /// <param name="extra">The bytes the version adds to the header.</param>
    /// <param name="low">The low counter.</param>
    /// <param name="high">The high counter.</param>
    /// <param name="cycle">The T-state of the frame, or -1 for none.</param>
    [TestMethod]
    [DataRow(23, 0, 0, -1)]
    [DataRow(54, 17471, 3, 0)]
    [DataRow(54, 17470, 0, 17473)]
    [DataRow(55, 0, 2, 69887)]
    public void Z80Pages(int extra, int low, int high, int cycle)
    {
        byte[] ram = Pattern();
        byte[] added = new byte[2 + extra];
        Words(added, (ushort)extra, 0x6789);
        if (extra > 23)
        {
            Words(added.AsSpan(25), (ushort)low);
            added[27] = (byte)high;
        }

        byte[] header = Z80Header(0);
        header[12] = 1 | (5 << 1);
        byte[] file =
        [
            .. header, .. added,
            .. Page(4, Shorten(ram.AsSpan(0x4000, 0x4000))),
            .. Page(8, Shorten(ram.AsSpan(0, 0x4000))),
            0xFF, 0xFF, 5, .. ram.AsSpan(0x8000)
        ];

        SpectrumSnapshot snapshot = SpectrumSnapshot.Read(file);
        snapshot.Registers.Should().Be(s_registers);
        Ram(snapshot).Should().Equal(ram);
        snapshot.FrameCycle.Should().Be(cycle < 0 ? null : cycle);
        SpectrumMachine machine = new(SpectrumModel.Spectrum48K, new(new byte[SpectrumRoms.RomSize]));
        machine.Load(snapshot);
        if (cycle >= 0) { machine.Bus.Ula.Cycle.Should().Be(cycle); }

        // Without its last page it is damaged, and so is no more than the start of a header.
        ((Action)(() => SpectrumSnapshot.Read(file.AsSpan(0, file.Length - 0x4003)))).Should()
            .Throw<InvalidDataException>();

        ((Action)(() => SpectrumSnapshot.Read(Z80Header(0)))).Should().Throw<InvalidDataException>();
        ((Action)(() => SpectrumSnapshot.Read(new byte[31]))).Should().Throw<InvalidDataException>();

        // Hardware 3 is a 128 in version 2, and a 48K with an interface in version 3; 4 is a 128 in version 3.
        file[34] = (byte)(extra == 23 ? 3 : 4);
        ((Action)(() => SpectrumSnapshot.Read(file))).Should().Throw<InvalidDataException>();
    }

    private static byte[] Page(byte number, byte[] data) =>
        [(byte)data.Length, (byte)(data.Length >> 8), number, .. data];

    private static byte[] Z80Header(ushort pc)
    {
        byte[] header = new byte[30];
        header[0] = 0x11;
        header[1] = 0x22;
        Words(header.AsSpan(2), 0x3344, 0x7788, pc, 0x8002);
        header[10] = 0x3F;
        header[11] = 0x25;
        Words(header.AsSpan(13), 0x5566, 0xBBCC, 0xDDEE, 0x1234);
        header[21] = 0x99;
        header[22] = 0xAA;
        Words(header.AsSpan(23), 0x9ABC, 0x5678);
        header[27] = 1;
        header[28] = 1;
        header[29] = 1;
        return header;
    }

    // RAM with runs, single bytes, and $ED alone and in runs.
    private static byte[] Pattern()
    {
        byte[] ram = new byte[RamSize];
        for (int i = 0; i < ram.Length; i++) { ram[i] = (byte)((i & 0x400) != 0 ? 0x77 : i * 7); }
        ram.AsSpan(0x1000, 2).Fill(0xED);
        ram.AsSpan(0x1100, 300).Fill(0xED);
        ram[0x1200] = 0xED;
        ram.AsSpan(0x1300, 5).Fill(0);
        return ram;
    }

    // Runs of five or more, and of two or more of $ED, become ED ED count byte; the byte after a single $ED stays alone.
    private static byte[] Shorten(ReadOnlySpan<byte> ram)
    {
        List<byte> bytes = [];
        for (int i = 0; i < ram.Length;)
        {
            int run = 1;
            while (run < 255 && i + run < ram.Length && ram[i + run] == ram[i]) { run++; }
            if (run >= 5 || (run >= 2 && ram[i] == 0xED))
            {
                bytes.AddRange([0xED, 0xED, (byte)run, ram[i]]);
                i += run;
                continue;
            }

            bytes.Add(ram[i++]);
            if (ram[i - 1] == 0xED && i < ram.Length) { bytes.Add(ram[i++]); }
        }

        return [.. bytes];
    }

    private static void Words(Span<byte> bytes, params ReadOnlySpan<ushort> words)
    {
        for (int i = 0; i < words.Length; i++) { BinaryPrimitives.WriteUInt16LittleEndian(bytes[(i * 2)..], words[i]); }
    }

    // A 48K machine's RAM.
    private static byte[] Ram(SpectrumSnapshot snapshot) =>
        [.. snapshot.Page(5).Span, .. snapshot.Page(2).Span, .. snapshot.Page(0).Span];
}
