// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Hosting;
using Retrocore.Machines.Ti99;
using Retrocore.Media;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

public partial class Ti99RomTests
{
    /// <summary>
    ///  TI BASIC's <c>SAVE CS1</c> records a program that is a file outside the machine, and its <c>OLD CS1</c> loads
    ///  one that is made there.
    /// </summary>
    [TestMethod]
    public void TiBasicSavesAndLoadsATapesFiles()
    {
        Ti99Machine machine = Start();
        Type(machine, "10 PRINT \"SAVED HERE\"\r20 FOR I=1 TO 3\r30 PRINT I*I\r40 NEXT I\r");
        LevelTape recording = new();
        machine.Console.Cassette.Cs1.Record(recording);
        Type(machine, "SAVE CS1\r");
        Answer(machine, "REWIND", "\r");
        Answer(machine, "RECORD", "\r");
        Answer(machine, "STOP", "\r", seconds: 60);
        Answer(machine, "CHECK TAPE", "N");

        ITapeVolume volume = BlankTapeTests.Open(recording.ToWave(), ".wav");
        volume.FileSystem.Should().Be("TI-99/4A tape");
        volume.Problems.Should().BeEmpty();
        MediaFile file = volume.List().Should().ContainSingle().Subject;
        file.Problem.Should().BeNull();
        file.Type.Should().Be("PROGRAM");
        byte[] saved = volume.Read(file.Path);
        FilePreview.Program(volume.FileSystem, file, saved)?.ToText().Should().Contain("10 PRINT \"SAVED HERE\"").And.Contain("40 NEXT I");

        // Another goes on a new tape, after which the machine's own is a second file.
        BasicProgram made = BasicProgram.Parse("10 PRINT \"MADE OUTSIDE\"\n20 PRINT 6*7\n", BasicDialect.TiBasic).Program
            ?? throw new InvalidOperationException("The program does not read.");

        ITapeVolume tape = BlankTapeTests.Open(NewImage.Create(NewImage.Tapes.Single(each => each.Id == "tape-ti99"), ".wav"), ".wav");
        tape = BlankTapeTests.Open(tape.Write("MADE", Ti99Programs.Write("PROGRAM", made, 0x37D7)), ".wav");
        byte[] both = tape.Write("MORE", saved);
        tape = BlankTapeTests.Open(both, ".wav");
        tape.Problems.Should().BeEmpty();
        tape.List().Should().HaveCount(2);
        tape.Read(tape.List()[1].Path).Should().Equal(saved);

        // The console leaves the motor on between commands, so the second file is played from a tape without the first.
        byte[] second = tape.Delete(tape.List()[0].Path);
        foreach ((byte[] played, string expected) in ((byte[], string)[])[(both, "MADE OUTSIDE"), (second, "SAVED HERE")])
        {
            machine.Console.Cassette.Cs1.Play(LevelTape.FromWave(played));
            Type(machine, "NEW\r");
            Type(machine, "OLD CS1\r");
            Answer(machine, "REWIND", "\r");
            Answer(machine, "PLAY", "\r");
            Answer(machine, "STOP", "\r", seconds: 60);
            Screen(machine).Should().Contain("DATA OK");
            Type(machine, "CALL CLEAR\rRUN\r");
            machine.Run(2 * Second);
            Screen(machine).Should().Contain(expected);
        }
    }

    /// <summary>
    ///  Waits for what the console says about the recorder, and answers it.
    /// </summary>
    private static void Answer(Ti99Machine machine, string text, string key, int seconds = 10)
    {
        for (int second = 0; !Screen(machine).TrimEnd()[^Math.Min(100, Screen(machine).TrimEnd().Length)..].Contains(text, StringComparison.Ordinal); second++)
        {
            second.Should().BeLessThan(seconds, $"the console says {text}: {Screen(machine)}");
            machine.Run(Second);
        }

        machine.Run(Second);
        Type(machine, key);
        machine.Run(Second);
    }
}
