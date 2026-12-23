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
    // With as many $55 bytes in a row as a leader could have.
    private static readonly byte[] s_code =
    [
        .. Enumerable.Range(0, 600).Select(index => index is >= 100 and < 160 ? (byte)0x55 : (byte)((index * 37) ^ (index >> 3)))
    ];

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

        // In the end of CODE, a second before NOTE's leader, half of which is silence.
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
        byte[] wave = CocoTapeCodec.ToWave(new(tape));
        Open(wave).List().Single().Problem.Should().Contain("something that is no block");

        // Nor does a click in the silence before a quiet tape hide it.
        int frames = (wave.Length - 44) / 2;
        byte[] quiet = WaveFile.Create(CocoTapeCodec.SampleRate + frames, CocoTapeCodec.SampleRate);
        WaveFile source = WaveFile.Read(wave);
        for (int frame = 0; frame < frames; frame++)
        {
            WaveFile.Put(quiet, CocoTapeCodec.SampleRate + frame, (short)(Math.Sign(source.Sample(frame)) * 3000));
        }

        for (int frame = 0; frame < 30; frame++)
        {
            WaveFile.Put(quiet, 1000 + frame, (short)(frame / 10 == 1 ? -30_000 : 30_000));
        }

        Open(quiet).List().Single().Problem.Should().Contain("something that is no block");
    }

    /// <summary>
    ///  A tape on which no block is whole takes another file.
    /// </summary>
    [TestMethod]
    public void ATapeWithoutAGoodBlockChanges()
    {
        byte[] tape = CocoTape.Write("CODE", 0x3000, [1, 2, 3], 0x3001);
        int name = tape.AsSpan().IndexOf((byte)0x3C);
        tape[name + 18] ^= 1;
        ITapeVolume volume = Open(CocoTapeCodec.ToWave(new(tape[..(name + 20)])));
        volume.List().Single().Problem.Should().NotBeNull();
        Open(volume.Write("MORE", s_text)).Read("MORE").Should().Equal(s_text);
    }

    /// <summary>
    ///  Lost sound that is as long as many of a block's bytes takes nothing of the next file with it.
    /// </summary>
    [TestMethod]
    public void ALongDropoutLeavesTheNextFile()
    {
        byte[] wave = CocoTapeCodec.ToWave(new(Tape()));
        ITapeVolume whole = Open(wave);
        int note = 44 + ((int)(whole.Parts[1].Start.TotalSeconds * CocoTapeCodec.SampleRate) * 2);

        // CODE's last block is 90 bytes, half a second, and is before the end block and half a second of silence.
        wave.AsSpan(note - 44100 - 100_000, 60_000).Clear();
        ITapeVolume tape = Open(wave);
        Names(tape).Should().Equal("CODE", "NOTE");
        tape.List()[0].Problem.Should().NotBeNull();
        tape.Read("NOTE").Should().Equal(s_text);
    }

    /// <summary>
    ///  A recording that lost sound, or has more, anywhere either refuses a change or keeps the other files as they read.
    /// </summary>
    [TestMethod]
    public void DamagedRecordingsKeepTheirOtherFiles()
    {
        byte[] sound = CocoTapeCodec.ToWave(new([.. Tape(), .. CocoTape.Write("LAST", 0x4000, [1, 2, 3], 0x4000)]));
        Random random = new(1);
        for (int round = 0; round < 40; round++)
        {
            List<byte> bytes = [.. sound];
            int at = 44 + (random.Next((sound.Length - 44) / 2) * 2);
            int length = Math.Min(random.Next(1, 40_000) * 2, bytes.Count - at);
            switch (random.Next(3))
            {
                case 0:
                    bytes.RemoveRange(at, length);
                    break;
                case 1:
                    bytes.InsertRange(at, new byte[length]);
                    break;
                default:
                    bytes.InsertRange(at, bytes[^length..]);
                    break;
            }

            byte[] wave = WaveFile.Replace(sound, bytes.ToArray().AsSpan(44));
            if (MediaRecognizer.Read(wave, "wav").Single().Volumes is not [ITapeVolume tape])
            {
                continue;
            }

            string[] paths = [.. tape.List().Select(file => file.Path)];
            int index = random.Next(paths.Length);
            int place = random.Next(paths.Length);
            string[] kept = [.. paths.Where((_, each) => each != index).Select(path => Contents(tape, path))];
            List<string> moved = [.. kept];
            moved.Insert(place, Contents(tape, paths[index]));
            Changed(() => tape.Delete(paths[index]), kept);
            Changed(() => tape.Move(paths[index], place), [.. moved]);
        }

        static void Changed(Func<byte[]> change, string[] contents)
        {
            byte[] wave;
            try
            {
                wave = change();
            }
            catch (IOException)
            {
                return;
            }

            ITapeVolume tape = Open(wave);
            tape.List().Select(file => Contents(tape, file.Path)).Should().Equal(contents);
        }

        static string Contents(ITapeVolume tape, string path) =>
            tape.List().Single(file => file.Path == path).Length is null ? "none" : Convert.ToHexString(tape.Read(path));
    }

    /// <summary>
    ///  Hiss far from the tape's sound is not taken for bytes, and a click does not make a new file loud.
    /// </summary>
    [TestMethod]
    public void NoiseIsNotTheTapes()
    {
        const int Rate = 44100;
        const int Volume = 3000;
        byte[] sound = CocoTapeCodec.ToWave(new(Tape()));
        int hiss = Rate * 20;
        int frames = (sound.Length - 44) / 2;
        byte[] wave = WaveFile.Create(hiss + frames, Rate);
        Random random = new(1);
        for (int frame = 0; frame < hiss; frame++)
        {
            WaveFile.Put(wave, frame, (short)random.Next(-500, 500));
        }

        WaveFile source = WaveFile.Read(sound);
        for (int frame = 0; frame < frames; frame++)
        {
            WaveFile.Put(wave, hiss + frame, (short)(Math.Sign(source.Sample(frame)) * Volume));
        }

        WaveFile.Put(wave, Rate, short.MaxValue);
        ITapeVolume tape = Open(wave);
        tape.Problems.Should().BeEmpty();
        byte[] added = tape.Write("MORE", s_text);
        Open(added).Problems.Should().BeEmpty();
        WaveFile changed = WaveFile.Read(added);
        Enumerable.Range(hiss + frames, changed.Frames - hiss - frames).Max(frame => WaveFile.Read(added).Sample(frame)).Should().BeInRange(2800, 3200);
    }

    /// <summary>
    ///  Sound before the first file that lists stays when that file is renamed or replaced.
    /// </summary>
    [TestMethod]
    public void WhatIsBeforeTheFirstFileStays()
    {
        // The first name block has a wrong type, so its data are of no file.
        byte[] tape = [.. CocoTape.Write("LOST", 0x3000, [1, 2, 3], 0x3000), .. CocoTape.Write("CODE", 0x3000, s_code, 0x3001)];
        tape[tape.AsSpan().IndexOf((byte)0x3C) + 1] = 0x20;
        byte[] wave = CocoTapeCodec.ToWave(new(tape));
        ITapeVolume volume = Open(wave);
        Names(volume).Should().Equal("CODE");
        int kept = (int)(CocoTapeCodec.SampleRate * 2.5) * 2;
        foreach (byte[] changed in (byte[][])[volume.Rename("CODE", "GAME"), volume.Write("CODE", volume.Read("CODE"), overwrite: true)])
        {
            changed.AsSpan(44, kept).SequenceEqual(wave.AsSpan(44, kept)).Should().BeTrue();
        }
    }

    /// <summary>
    ///  A recording of many damaged blocks opens in the time that its length takes.
    /// </summary>
    [TestMethod]
    [Timeout(60_000, CooperativeCancellation = false)]
    public void ManyBadBlocksAreRead()
    {
        byte[] name = CocoTape.Write("CODE", 0x3000, s_code, 0x3001);
        byte[] bad = [0x55, 0x3C, 0x01, 0x00, 0x00];
        byte[] tape = [.. name, .. Enumerable.Repeat(bad, 24_000).SelectMany(block => block)];
        Names(Open(CocoTapeCodec.ToWave(new(tape)))).Should().Equal("CODE");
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
