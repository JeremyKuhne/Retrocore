// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  Tapes with no files, made outside a machine for each one.
/// </summary>
[TestClass]
public class BlankTapeTests
{
    // Programs in the form that each machine's volume has them.
    private static readonly byte[] s_level2 = [0xFF, 0x00, 0x43, 0x0A, 0x00, 0x80, 0x00, 0x00, 0x00];
    private static readonly byte[] s_altair = [0x07, 0x19, 0x0A, 0x00, 0x80, 0x00, 0x00, 0x00];

    /// <summary>
    ///  Gets a kind of tape, its extension, a file's name and its bytes.
    /// </summary>
    public static IEnumerable<object[]> Kinds =>
    [
        ["tape-ti99", ".wav", "DATA", new byte[64], "TI-99/4A tape"],
        ["tape-apple1", ".wav", "DATA", (byte[])[1, 2, 3], "Apple-1 tape"],
        ["tape-altair", ".tap", "P", s_altair, "Altair tape"],
        ["tape-trs80", ".cas", "P", s_level2, "TRS-80 tape"],
        ["tape-coco", ".cas", "TEXT", "HELLO\r"u8.ToArray(), "Color Computer tape"],
        ["tape-coco", ".wav", "TEXT", "HELLO\r"u8.ToArray(), "Color Computer tape"],
        ["tape-model100", ".wav", "NOTE.DO", "HELLO\r\n"u8.ToArray(), "Model 100 tape"]
    ];

    /// <summary>
    ///  A blank tape is known for its machine's, takes a file, and is known again after its last file is deleted.
    /// </summary>
    /// <param name="id">The kind.</param>
    /// <param name="extension">The image's extension.</param>
    /// <param name="name">A file's name.</param>
    /// <param name="contents">Its contents.</param>
    /// <param name="fileSystem">What the tape is of.</param>
    [TestMethod]
    [DynamicData(nameof(Kinds))]
    public void ABlankTapeTakesFiles(string id, string extension, string name, byte[] contents, string fileSystem)
    {
        NewImageKind kind = NewImage.Tapes.Single(each => each.Id == id);
        byte[] blank = NewImage.Create(kind, extension);
        ITapeVolume tape = Open(blank, extension);
        tape.FileSystem.Should().Be(fileSystem);
        tape.List().Should().BeEmpty();
        tape.Problems.Should().BeEmpty();
        ImageConverter.All(blank, extension, MediaRecognizer.Read(blank, extension)[0]).Should().BeEmpty();

        // Its next file goes after the first.
        byte[] one = tape.Write(name, contents);
        tape = Open(one, extension);
        MediaFile file = tape.List().Should().ContainSingle().Subject;
        file.Problem.Should().BeNull();
        tape.Read(file.Path).Should().Equal(contents);
        tape = Open(tape.Write("B" + name, contents), extension);
        tape.List().Should().HaveCount(2);
        tape.Problems.Should().BeEmpty();
        tape = Open(tape.Delete(tape.List()[1].Path), extension);
        Open(tape.Delete(tape.List()[0].Path), extension).List().Should().BeEmpty();
        tape.FileSystem.Should().Be(fileSystem);
    }

    /// <summary>
    ///  A machine's recorder takes the blank tape that is made for it, and nothing plays.
    /// </summary>
    /// <param name="id">The kind.</param>
    [TestMethod]
    [DataRow("tape-ti99")]
    [DataRow("tape-apple1")]
    [DataRow("tape-model100")]
    public void ARecorderTakesABlankRecording(string id)
    {
        byte[] wave = NewImage.Create(NewImage.Tapes.Single(each => each.Id == id), ".wav");
        switch (id)
        {
            case "tape-ti99":
                Machines.Ti99.Ti99Tape.FromWave(wave).Frames.Should().Be(0);
                break;
            case "tape-apple1":
                Machines.Apple1.Apple1Tape.FromWave(wave).HalfCycles.Should().BeEmpty();
                break;
            default:
                Media.Trs80.Trs80Model100Tape.FromWave(wave).HalfCycles.Should().BeEmpty();
                break;
        }
    }

    /// <summary>
    ///  A recording whose last chunk lacks its odd length's padding still says what it is of.
    /// </summary>
    [TestMethod]
    public void AMarkFollowsAnOddChunk()
    {
        byte[] odd = [.. WaveFile.Create(0, 44_100), .. "odd "u8, 1, 0, 0, 0, 7];
        Open(TapeMark.Add(odd, "Apple-1 tape"), ".wav").FileSystem.Should().Be("Apple-1 tape");
    }

    /// <summary>
    ///  Opens a tape.
    /// </summary>
    /// <param name="image">The image.</param>
    /// <param name="extension">Its extension.</param>
    /// <returns>The tape.</returns>
    internal static ITapeVolume Open(byte[] image, string extension) =>
        MediaRecognizer.Read(image, extension).Should().ContainSingle().Subject.Volumes.Should().ContainSingle().Which.Should().BeAssignableTo<ITapeVolume>().Subject;
}
