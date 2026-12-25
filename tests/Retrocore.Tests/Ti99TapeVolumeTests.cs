// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files on a TI-99/4A's tape, read and changed. <see cref="Ti99RomTests"/> has the console load them.
/// </summary>
[TestClass]
public class Ti99TapeVolumeTests
{
    // The Editor/Assembler's program, whose header is the mark for more files, the length and the address.
    private static readonly byte[] s_machine = [0x00, 0x00, 0x00, 0x56, 0xA0, 0x00, .. Enumerable.Range(1, 80).Select(value => (byte)value)];

    private static readonly byte[] s_data = [.. Enumerable.Range(0, 192).Select(value => (byte)(value * 7))];

    /// <summary>
    ///  Files change in a recording of any format, and keep their contents.
    /// </summary>
    /// <param name="rate">The samples a second.</param>
    /// <param name="bits">The bits of a sample.</param>
    [TestMethod]
    [DataRow(44_100, 16)]
    [DataRow(22_050, 8)]
    [DataRow(8_000, 8)]
    public void ATapeChanges(int rate, int bits)
    {
        ITapeVolume volume = Open(Blank(rate, bits));
        volume = Open(volume.Write("GAME", s_machine));
        volume = Open(volume.Write("X", s_data));
        volume.Problems.Should().BeEmpty();
        volume.List().Select(file => (file.Path, file.Type, file.Address, file.Problem))
            .Should()
            .Equal(("PROGRAM", "PROGRAM", 0xA000, null), ("DATA", "data", null, null));

        volume.Read("PROGRAM").Should().Equal(s_machine);
        volume = Open(volume.Move("DATA", 0));
        volume = Open(volume.Write("DATA", s_data[..64], overwrite: true));
        volume.List().Select(file => file.Path).Should().Equal("DATA", "PROGRAM");
        volume.Read("DATA").Should().Equal(s_data[..64]);
        volume.Read("PROGRAM").Should().Equal(s_machine);
        volume.Parts[1].Length.TotalSeconds.Should().BeGreaterThan(5);
    }

    /// <summary>
    ///  A record's second copy stands in for its first, and one that lost both is said.
    /// </summary>
    [TestMethod]
    public void DamageIsSaid()
    {
        byte[] wave = Open(Blank(44_100, 16)).Write("X", s_data);

        // A record has 74 bytes, twice, after 771; a byte has 5.8 ms, and a tenth of a second is before them all.
        const double Byte = 8 * 2 * 17 * 64 / 3e6;
        Mute(771 + 40, 10);
        ITapeVolume volume = Open(wave);
        volume.List()[0].Problem.Should().BeNull();
        volume.Read("DATA").Should().Equal(s_data);

        Mute(771 + 74 + 40, 10);
        volume = Open(wave);
        volume.List().Should().ContainSingle().Which.Problem.Should().StartWith("Record 1 of its 3 ");
        volume.Read("DATA").Should().Equal([.. new byte[64], .. s_data[64..]]);

        // The last ones too, whose sound is still the file's.
        Mute(771 + (4 * 74) + 40, 10);
        Mute(771 + (5 * 74) + 40, 10);
        volume = Open(wave);
        volume.List().Should().ContainSingle().Which.Problem.Should().StartWith("2 of its 3 ");
        volume.Problems.Should().BeEmpty();

        // Zeros after a lost copy are no leader of another file.
        wave = Open(Blank(44_100, 16)).Write("X", [.. new byte[64], .. s_data[64..]]);
        Mute(771 + 74 + 40, 10);
        volume = Open(wave);
        volume.List().Should().ContainSingle().Which.Problem.Should().BeNull();
        volume.Read("DATA").Should().Equal([.. new byte[64], .. s_data[64..]]);

        void Mute(double at, double length) =>
            wave.AsSpan((int)((0.1 + (at * Byte)) * 44_100) * 2 + 44, (int)(length * Byte * 44_100) * 2).Clear();
    }

    /// <summary>
    ///  What the tape cannot have is refused.
    /// </summary>
    [TestMethod]
    public void WhatATapeLacksIsRefused()
    {
        ITapeVolume volume = Open(Blank(44_100, 16));
        volume.Invoking(tape => tape.Write("X", s_data, new("DIS/VAR 80"))).Should().Throw<ArgumentException>().WithMessage("*records*");
        volume.Invoking(tape => tape.Write("X", s_data, new("PROGRAM"))).Should().Throw<ArgumentException>();
        volume.Invoking(tape => tape.Write("X", new byte[255 * 64 + 1])).Should().Throw<ArgumentException>();
        byte[] longer = [0x00, 0x00, 0x00, 0x40, 0xA0, 0x00, .. Enumerable.Repeat((byte)1, 94)];
        volume.Invoking(tape => tape.Write("X", longer)).Should().Throw<ArgumentException>().WithMessage("*more after*");
        volume.Invoking(tape => tape.Write("X", s_data, new(Address: 1))).Should().Throw<ArgumentException>();
        Open(volume.Write("X", s_data)).Invoking(tape => tape.Rename("DATA", "X")).Should().Throw<IOException>();
        Open(Blank(2_000, 16)).Invoking(tape => tape.Write("X", s_data)).Should().Throw<IOException>().WithMessage("*samples a second*");
    }

    /// <summary>
    ///  A program goes from a disk to a tape and back with its type, and data goes to a disk.
    /// </summary>
    [TestMethod]
    public void FilesGoBetweenADiskAndATape()
    {
        NewImageKind kind = NewImage.Kinds.First(each => each.Id == "ti99");
        VolumeEditor disk = new(new ImageEdit("work.dsk", NewImage.Create(kind, ".dsk", "WORK")), 1);
        VolumeEditor tape = new(new ImageEdit("work.wav", Blank(44_100, 16)), 1);
        disk.Change(volume => volume.Write("GAME", s_machine, new("PROGRAM")));
        VolumeImport import = new(tape, _ => NameTaken.Refuse);
        import.Files(disk.Volume, disk.Volume.List(), "");
        import.Problems.Should().BeEmpty();
        tape.Volume.List().Should().ContainSingle().Which.Type.Should().Be("PROGRAM");
        tape.Change(volume => volume.Write("X", s_data));
        import = new(disk, _ => NameTaken.Refuse);
        import.Files(tape.Volume, tape.Volume.List(), "");
        import.Problems.Should().BeEmpty();
        disk.Volume.Read("PROGRAM").Should().Equal(s_machine);
        disk.Volume.List().Should().HaveCount(3).And.Contain(file => file.Name == "PROGRAM" && file.Type == "PROGRAM");
    }

    private static byte[] Blank(int rate, int bits)
    {
        byte[] wave = WaveFile.Create(0, rate);
        wave[34] = (byte)bits;
        wave[32] = (byte)(bits / 8);
        BitConverter.TryWriteBytes(wave.AsSpan(28), rate * bits / 8);
        return TapeMark.Add(wave, "TI-99/4A tape");
    }

    private static ITapeVolume Open(byte[] image) => BlankTapeTests.Open(image, ".wav");
}
