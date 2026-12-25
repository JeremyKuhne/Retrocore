// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files on an Altair's tape, read and changed.
/// </summary>
[TestClass]
public class AltairTapeVolumeTests
{
    // What 8K BASIC's CSAVE "P" recorded, as AltairBasicTests checks on the machine.
    private static readonly byte[] s_saved = Convert.FromHexString(AltairBasicTests.Tape);

    // The program alone, up to the zero link.
    private static readonly byte[] s_program = s_saved[4..];

    /// <summary>
    ///  A program that CSAVE recorded is a file, one made here is recorded the same, and programs change.
    /// </summary>
    [TestMethod]
    public void Programs()
    {
        ITapeVolume volume = Open(s_saved);
        volume.FileSystem.Should().Be("Altair tape");
        volume.Problems.Should().BeEmpty();
        volume.List().Should().ContainSingle().Which.Name.Should().Be("P");
        volume.Read("P").Should().Equal(s_program);
        Open([]).Write("PROGRAM.BAS", s_program).Should().Equal(s_saved);

        volume = Open(volume.Write("Q", s_program));
        volume = Open(volume.Move("Q", 0));
        volume = Open(volume.Rename("P", "z"));
        volume.List().Select(file => file.Name).Should().Equal("Q", "Z");
        volume.Read("Z").Should().Equal(s_program);
        Open(volume.Delete("Q")).List().Should().ContainSingle();
        volume.Invoking(tape => tape.Rename("Q", "LONG")).Should().Throw<ArgumentException>();
        volume.Invoking(tape => tape.Write("X", [1, 2, 3])).Should().Throw<ArgumentException>();
        volume.Invoking(tape => tape.Write("X", s_program, new(Address: 1))).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A tape for MITS's loaders is one file with its leader and loader, whose start address is its end record's.
    /// </summary>
    [TestMethod]
    public void AnAbsoluteTape()
    {
        // A leader and loader, two records to $0100 and $0103, and the end record. A checksum adds up the address and the bytes.
        byte[] tape =
        [
            .. Enumerable.Repeat((byte)0x02, 40), 0x3C, 0x11, 0x22,
            0x3C, 0x03, 0x00, 0x01, 0xC3, 0x00, 0x01, 0xC5,
            0x3C, 0x02, 0x03, 0x01, 0x10, 0x20, 0x34,
            0x78, 0x00, 0x01
        ];

        ITapeVolume volume = Open(tape);
        MediaFile file = volume.List().Should().ContainSingle().Subject;
        file.ExecutionAddress.Should().Be(0x0100);
        volume.Read(file.Path).Should().Equal(tape);
        volume.Problems.Should().BeEmpty();

        ITapeVolume both = Open(volume.Write("P", s_program));
        both.List().Should().HaveCount(2);
        both.Read(both.List()[0].Path).Should().Equal(tape);
        both.Read("P").Should().Equal(s_program);
        Open([]).Write("LOADER.TAP", tape).Should().Equal(tape);

        // An image can lack the leader and loader, and a count of 0 is 256 bytes.
        byte[] bare = [0x3C, 0x00, 0x00, 0x01, .. new byte[256], 0x01, 0x78, 0x00, 0x01];
        Open([]).Write("LOADER.TAP", bare).Should().Equal(bare);
        Open(bare).List().Should().ContainSingle();

        // A bad checksum leaves nothing that is known.
        tape[^4] ^= 1;
        MediaRecognizer.Read(tape, ".tap").Should().ContainSingle().Which.Volumes.Should().BeEmpty();
    }

    /// <summary>
    ///  Damage and other bytes are said.
    /// </summary>
    [TestMethod]
    public void DamageIsSaid()
    {
        Open(s_saved[..^4]).List().Should().ContainSingle().Which.Problem.Should().Contain("ends before");
        Open([.. s_saved, .. Enumerable.Repeat((byte)0x41, 100)]).Problems.Should().ContainSingle().Which.Should().Contain("beside 'P'");
    }

    /// <summary>
    ///  MITS's own tapes are each one file.
    /// </summary>
    /// <param name="tape">The tape in the external test data's <c>altair-basic/tapes</c> folder.</param>
    [TestMethod]
    [DataRow("4KBAS32.TAP")]
    [DataRow("8KBAS40.TAP")]
    [DataRow("EXTBAS41.TAP")]
    public void MitsTapes(string tape)
    {
        byte[] bytes = AltairBasicTests.Image($"tapes/{tape}");
        Open(bytes).List().Should().ContainSingle().Which.Type.Should().Be("machine");
    }

    private static ITapeVolume Open(byte[] image) => BlankTapeTests.Open(image, ".tap");
}
