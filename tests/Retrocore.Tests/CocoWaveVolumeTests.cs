// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Coco;
using Retrocore.Media;
using Retrocore.Media.Trs80;
using Retrocore.Media.Volumes;

namespace Retrocore.Tests;

/// <summary>
///  The files on a recording of a Color Computer's tape, read and changed.
/// </summary>
[TestClass]
public class CocoWaveVolumeTests
{
    private static readonly byte[] s_code = [.. Enumerable.Range(0, 600).Select(index => (byte)((index * 37) ^ (index >> 3)))];
    private static readonly byte[] s_text = Encoding.ASCII.GetBytes("MILK\rEGGS\r");

    // CODE from $3000 and NOTE, a text file with a leader before every block.
    private static byte[] Tape()
    {
        MediaReading first = MediaRecognizer.Read(CocoTape.Write("CODE", 0x3000, s_code, 0x3001), "cas").Single();
        return ((IEditableVolume)first.Volumes.Single()).Write("NOTE", s_text);
    }

    private static CocoWaveFaults Faults(double stretch, double noise, bool inverted, double volume, int rate, int bits, int channels) => new()
    {
        Stretch = stretch,
        Noise = noise,
        Inverted = inverted,
        Volume = volume,
        Rate = rate,
        Bits = bits,
        Channels = channels
    };

    /// <summary>
    ///  A recording has the files of the tape's bytes, through the faults of real ones, and they are added, replaced,
    ///  renamed, moved and deleted while the others keep their sound.
    /// </summary>
    /// <param name="stretch">How much longer the tape takes than it should.</param>
    /// <param name="noise">The noise's peak, as a fraction of the signal's.</param>
    /// <param name="inverted">Whether the signal is upside down.</param>
    /// <param name="volume">The signal's peak, as a fraction of full scale.</param>
    /// <param name="rate">The samples a second.</param>
    /// <param name="bits">The bits of a sample.</param>
    /// <param name="channels">The channels.</param>
    [TestMethod]
    [DataRow(1.0, 0.0, false, 0.6, 44100, 16, 1)]
    [DataRow(1.0, 0.0, true, 0.6, 44100, 16, 1)]
    [DataRow(1.06, 0.2, false, 0.6, 22050, 8, 2)]
    [DataRow(0.94, 0.1, true, 0.1, 48000, 16, 2)]
    [DataRow(1.0, 0.0, false, 0.6, 11025, 8, 1)]
    public void ARecordingChanges(double stretch, double noise, bool inverted, double volume, int rate, int bits, int channels)
    {
        byte[] wave = CocoWaveTapeTests.Recording(new(Tape()), Faults(stretch, noise, inverted, volume, rate, bits, channels));
        ITapeVolume tape = Open(wave);
        tape.FileSystem.Should().Be("Color Computer tape");
        tape.Problems.Should().BeEmpty();
        tape.List().Select(file => (file.Name, file.Type, file.Problem)).Should().Equal(("CODE", "machine", null), ("NOTE", "data ASCII", null));
        byte[] code = tape.Read("CODE");
        code.AsSpan(5, s_code.Length).SequenceEqual(s_code).Should().BeTrue();
        tape.Read("NOTE").Should().Equal(s_text);
        tape.Parts.Sum(part => part.Length.TotalSeconds).Should().BeApproximately(new WaveTape(wave).Seconds, 0.001);

        byte[] added = tape.Write("MORE", [.. s_text, .. s_text]);
        added.AsSpan(44, wave.Length - 44).SequenceEqual(wave.AsSpan(44)).Should().BeTrue("what was there is as it was recorded");
        tape = Open(added);
        Names(tape).Should().Equal("CODE", "NOTE", "MORE");
        tape = Open(tape.Move("MORE", 0));
        Names(tape).Should().Equal("MORE", "CODE", "NOTE");
        tape = Open(tape.Rename("CODE", "GAME"));
        tape = Open(tape.Write("MORE", s_text, overwrite: true));
        Names(tape).Should().Equal("MORE", "GAME", "NOTE");
        tape.Read("GAME").Should().Equal(code);
        tape.Read("MORE").Should().Equal(s_text);
        tape.Read("NOTE").Should().Equal(s_text);
        tape = Open(tape.Delete("NOTE"));
        tape = Open(tape.Delete("MORE"));
        Names(tape).Should().Equal("GAME");
        tape.Read("GAME").Should().Equal(code);
        tape.Problems.Should().BeEmpty();
        FluentActions.Invoking(() => tape.Delete("GAME")).Should().Throw<IOException>();
        FluentActions.Invoking(() => tape.Rename("GAME", "2BAD")).Should().Throw<ArgumentException>();
    }

    /// <summary>
    ///  A part that a recording lost leaves its file with a problem, and the files after it whole.
    /// </summary>
    [TestMethod]
    public void ADropoutIsSaid()
    {
        byte[] wave = CocoTapeCodec.ToWave(new(Tape()));
        ITapeVolume whole = Open(wave);
        int note = 44 + ((int)(whole.Parts[1].Start.TotalSeconds * CocoTapeCodec.SampleRate) * 2);

        // In the last block of CODE, two seconds or so of data before NOTE's silence.
        wave.AsSpan(note - 88200, 400).Clear();
        ITapeVolume tape = Open(wave);
        Names(tape).Should().Equal("CODE", "NOTE");
        tape.List()[0].Problem.Should().NotBeNull();
        tape.List()[1].Problem.Should().BeNull();
        tape.Read("NOTE").Should().Equal(s_text);
    }

    /// <summary>
    ///  A block that is lost between others is said, though the noise in silence is not.
    /// </summary>
    [TestMethod]
    public void ALostBlockIsSaid()
    {
        // The sync byte of the second data block, after the name block, a leader and a block of 255 bytes.
        byte[] tape = CocoTape.Write("CODE", 0x3000, s_code, 0x3001);
        int first = tape.AsSpan().IndexOf([(byte)0x55, (byte)0x3C, (byte)0x01]) + 1;
        tape[first + 255 + 6].Should().Be(0x3C);
        tape[first + 255 + 6] = 0xFF;
        ITapeVolume volume = Open(CocoTapeCodec.ToWave(new(tape)));
        volume.List().Single().Problem.Should().Contain("something that is no block");
    }

    /// <summary>
    ///  A recording with no tape's sound has no files.
    /// </summary>
    [TestMethod]
    public void SilenceHasNoFiles() =>
        MediaRecognizer.Read(WaveFile.Create(44100, 44100), "wav").Single().Volumes.Should().BeEmpty();

    /// <summary>
    ///  Color BASIC loads a program from a recording that was changed.
    /// </summary>
    [TestMethod]
    public void TheMachineLoadsAChangedTape()
    {
        byte[] wave = CocoWaveTapeTests.Recording(new(Tape()), Faults(1.0, 0.1, inverted: true, 0.3, 44100, 16, 1));
        ITapeVolume tape = Open(wave);
        byte[] code = tape.Read("CODE");
        byte[] other = [.. code];
        other.AsSpan(5, s_code.Length).Reverse();
        tape = Open(tape.Write("CODE", other, overwrite: true));
        tape = Open(tape.Write("LAST", code, new MediaFileOptions { Type = "machine" }));
        wave = tape.Rename("LAST", "GAME");

        CocoMachine machine = CocoWaveTapeTests.Boot(CocoModel.Coco2);
        machine.Cassette.Play(new WaveTape(wave), "test.wav");
        CocoMachineTests.Type(machine, "cloadm\"game\"\r");
        CocoWaveTapeTests.RunSeconds(machine, 30);
        CocoMachineTests.Screen(machine).Should().ContainEquivalentOf("F GAME").And.NotContain("ERROR");
        Enumerable.Range(0, s_code.Length).Select(offset => machine.Bus.Peek((ushort)(0x3000 + offset))).Should().Equal(s_code);
    }

    private static string[] Names(ITapeVolume volume) => [.. volume.List().Select(file => file.Name)];

    private static ITapeVolume Open(byte[] wave) =>
        MediaRecognizer.Read(wave, "wav").Single().Volumes.Single().Should().BeAssignableTo<ITapeVolume>().Subject;
}
