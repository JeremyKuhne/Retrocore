// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.IO.Compression;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Spectrum;
using Retrocore.Media;
using Retrocore.Media.Sinclair;

namespace Retrocore.Tests;

/// <summary>
///  The Spectrum's tapes: their files, the signal they play, what is made of one recorded, and the ROM's use of both.
/// </summary>
[TestClass]
public class SpectrumTapeTests
{
    private const int Millisecond = 3500;

    /// <summary>
    ///  A <c>.tap</c> file's blocks are standard ones, and it saves as it was.
    /// </summary>
    [TestMethod]
    public void TapRoundTrips()
    {
        byte[] file = [0x03, 0x00, 0x00, 0x12, 0x12, 0x02, 0x00, 0xFF, 0xFF];
        (SpectrumTape tape, SpectrumTapeCodec codec) = SpectrumTapeCodec.Load(file);
        codec.Format.Should().Be(SpectrumTapeCodec.Tap);
        tape.Blocks.Should().HaveCount(2);
        tape.Blocks[0].ToArray().Should().Equal(0x10, 0xE8, 0x03, 0x03, 0x00, 0x00, 0x12, 0x12);
        codec.Encode(tape.Snapshot()).Bytes.Should().Equal(file);

        ((Action)(() => SpectrumTape.FromTap([0x03, 0x00, 0x00]))).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A <c>.tzx</c> file saves as it was, blocks this doesn't know included, and one cut short is refused.
    /// </summary>
    [TestMethod]
    public void TzxRoundTrips()
    {
        byte[] text = [0x30, 2, (byte)'H', (byte)'i'];
        byte[] unknown = [0x99, 1, 0, 0, 0, 0x55];
        byte[] file = [.. "ZXTape!"u8, 0x1A, 1, 20, .. text, 0x10, 0, 0, 2, 0, 0xFF, 0xFF, .. unknown];
        (SpectrumTape tape, SpectrumTapeCodec codec) = SpectrumTapeCodec.Load(file);
        codec.Format.Should().Be(SpectrumTapeCodec.Tzx);
        tape.Blocks.Should().HaveCount(3);
        tape.ToTzx().Should().Equal(file);
        ((Action)(() => SpectrumTape.FromTzx(file.AsSpan(0, file.Length - 1)))).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  A standard block plays a pilot tone, two short pulses, two pulses to a bit and a pause that is low but for its
    ///  first millisecond, which ends the last bit.
    /// </summary>
    [TestMethod]
    public void StandardBlock()
    {
        List<(bool Level, int Length)> pulses = Play([0x10, 2, 0, 2, 0, 0x00, 0x80]);
        pulses.Take(8063).Should().OnlyContain(pulse => pulse.Length == 2168);
        pulses[0].Level.Should().BeFalse();
        pulses[1].Level.Should().BeTrue();
        (bool, int)[] pause = [(true, Millisecond), (false, Millisecond)];
        (bool, int)[] data = [.. Pairs(8, 855), .. Pairs(1, 1710), .. Pairs(7, 855)];
        pulses.Skip(8063).Should().Equal([(true, 667), (false, 735), .. data, .. pause, pause[1]]);
        Play([0x10, 0, 0, 2, 0, 0xFF, 0xFF])[3223].Length.Should().Be(667, "a data block's pilot tone is shorter");

        static IEnumerable<(bool, int)> Pairs(int count, int length) =>
            Enumerable.Range(0, count * 2).Select(index => (index % 2 == 0, length));
    }

    /// <summary>
    ///  A turbo block has its own timing and may use some bits of its last byte; tones, pulses and pure data have
    ///  parts of it.
    /// </summary>
    [TestMethod]
    public void OtherTimings()
    {
        (bool, int)[] pulses =
        [
            (false, 50), (true, 50),
            (false, 100), (true, 200),
            (false, 10), (true, 10), (false, 20), (true, 20),
            (false, Millisecond)
        ];

        Play([0x11, 50, 0, 100, 0, 200, 0, 10, 0, 20, 0, 2, 0, 2, 0, 0, 1, 0, 0, 0x40]).Should().Equal(pulses);
        byte[] tone = [0x12, 50, 0, 2, 0];
        byte[] syncs = [0x13, 2, 100, 0, 200, 0];
        Play(tone, syncs, [0x14, 10, 0, 20, 0, 2, 0, 0, 1, 0, 0, 0x40]).Should().Equal(pulses);
    }

    /// <summary>
    ///  Samples are levels, a level can be set, and a pause of nothing stops the tape after a
    ///  millisecond.
    /// </summary>
    [TestMethod]
    public void Levels()
    {
        Play([0x15, 79, 0, 0, 0, 3, 1, 0, 0, 0xA0], [0x12, 9, 0, 1, 0])
            .Should().Equal((true, 79), (false, 79), (true, 79), (true, 9), (false, Millisecond));

        Play([0x2B, 1, 0, 0, 0, 1], [0x20, 0, 0], [0x12, 9, 0, 1, 0])
            .Should().Equal((true, Millisecond), (true, 0), (true, 9), (false, Millisecond));

        Play([0x2A, 0, 0, 0, 0]).Should().Equal((false, Millisecond), (false, 0), (false, Millisecond));
    }

    /// <summary>
    ///  Loops, jumps and calls play blocks again, and jumps that play nothing end.
    /// </summary>
    [TestMethod]
    public void Flow()
    {
        byte[] tone = [0x12, 9, 0, 1, 0];
        Play([0x24, 3, 0], tone, [0x25]).Should().HaveCount(4);
        Play([0x23, 2, 0], tone, tone).Should().HaveCount(2);

        // Calls the last block twice, then goes on past it.
        Play([0x26, 2, 0, 3, 0, 3, 0], tone, [0x23, 4, 0], tone, [0x27], [0x22]).Should().HaveCount(4);
        Play([0x23, 0, 0], tone).Should().HaveCount(1);
        Play([0x24, 0xFF, 0xFF], [0x30, 1, 0x20], [0x25], tone).Should().HaveCount(2, "the loop ends");
        Play([0x12, 0, 0, 0xFF, 0xFF], [0x23, 0xFF, 0xFF], tone).Should().HaveCount(1);
        Play([0x23, 0x00, 0x80], tone).Should().HaveCount(1);
    }

    /// <summary>
    ///  A generalized block is runs of symbols and then a stream of them, each some pulses that start with an edge,
    ///  without one, low or high.
    /// </summary>
    [TestMethod]
    public void GeneralizedBlock()
    {
        byte[] block =
        [
            0x19, 31, 0, 0, 0, 0, 0,
            1, 0, 0, 0, 1, 1,
            3, 0, 0, 0, 2, 2,
            0, 50, 0, 0, 2, 0,
            3, 10, 0, 10, 0,
            2, 20, 0, 0, 0,
            0b0100_0000
        ];

        (bool, int)[] pulses =
        [
            (false, 50), (true, 50),
            (true, 10), (false, 10), (false, 20), (true, 10), (false, 10),
            (true, Millisecond)
        ];

        Play(block).Should().Equal(pulses);
    }

    /// <summary>
    ///  A symbol without a pulse only sets the level of the next.
    /// </summary>
    [TestMethod]
    public void SymbolWithoutPulse()
    {
        // Two symbols, high with no pulse and low with one, played as the first, the second and the first.
        byte[] block = [0x19, 21, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 1, 2, 3, 0, 0, 2, 9, 0, 0b0100_0000];
        Play(block, [0x12, 5, 0, 1, 0]).Should().Equal((false, 9), (true, 5), (false, Millisecond));
    }

    /// <summary>
    ///  Blocks too short for what they say they have, or that would repeat no pulse, are refused as the file is read.
    /// </summary>
    [TestMethod]
    public void DamagedBlocksAreRefused()
    {
        byte[][] blocks =
        [
            [0x2B, 0, 0, 0, 0],
            [0x19, 0, 0, 0, 0],
            [0x19, 14, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0],
            [0x19, 18, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 255, 255],
            [0x19, 20, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 9, 0, 1, 2, 0],
            [0x19, 15, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 255, 255, 255, 127, 0, 1, 0],
            [0x19, 20, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 0, 0, 0, 1, 2, 0, 9, 0, 0, 9, 0],
            [0x19, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 1, 3, 0, 9, 0, 0, 9, 0, 0, 9, 0, 0b0011_0000]
        ];

        foreach (byte[] block in blocks) { ((Action)(() => Tape(block))).Should().Throw<InvalidDataException>(); }
    }

    /// <summary>
    ///  A write-protected tape isn't recorded on, nor one locked while it is in, and a tone that breaks off is let go.
    /// </summary>
    [TestMethod]
    public void RecordingEnds()
    {
        SpectrumMachine machine = new(SpectrumModel.Spectrum48K, new(new byte[SpectrumRoms.RomSize]));
        SpectrumCassetteDrive drive = machine.Bus.CassetteDrive;
        SpectrumTape tape = new() { IsWriteProtected = true };
        ((Action)(() => drive.Record(tape, "a.tzx"))).Should().Throw<InvalidOperationException>();
        tape.IsWriteProtected = false;
        drive.Record(tape, "a.tzx");
        List<(bool Level, int Length)> pulses = Play([0x10, 0, 0, 2, 0, 0xFF, 0xFF]);
        foreach ((bool level, int length) in pulses.Take(1000)) { Hear(level, length); }
        drive.Activity.Should().Be(DeviceActivity.Writing);
        Hear(level: false, 3000);
        drive.Activity.Should().Be(DeviceActivity.Idle);

        foreach ((bool level, int length) in pulses.SkipLast(1)) { Hear(level, length); }
        tape.IsWriteProtected = true;
        Hear(level: true, 3000);
        drive.Eject().Should().BeSameAs(tape);
        tape.Blocks.Should().BeEmpty();

        void Hear(bool level, int length)
        {
            for (int i = 0; i < length; i++) { machine.Bus.Cassette.Tick(level); }
        }
    }

    /// <summary>
    ///  A tape with a CSW recording is refused.
    /// </summary>
    [TestMethod]
    public void CswIsRefused()
    {
        SpectrumTape tape = Tape([0x18, 10, 0, 0, 0, 0, 0, 0x44, 0xAC, 0, 1, 0, 0, 0, 0]);
        ((Action)(() => new SpectrumMachine(SpectrumModel.Spectrum48K, new(new byte[SpectrumRoms.RomSize]))
            .Bus.CassetteDrive.Play(tape, "a.tzx"))).Should().Throw<InvalidDataException>();
    }

    /// <summary>
    ///  What a tape plays is heard as the same blocks.
    /// </summary>
    [TestMethod]
    public void ListenerHearsBlocks()
    {
        byte[] file = [0x03, 0x00, 0x00, 0x12, 0x12, 0x05, 0x00, 0xFF, 0x00, 0xAA, 0x55, 0x01];
        SpectrumTape recorded = new();
        SpectrumTapeListener listener = new(recorded);
        foreach ((bool level, int length) in new SpectrumTapeSignal(SpectrumTape.FromTap(file)).Play())
        {
            for (int i = 0; i < length; i++) { listener.Tick(level); }
        }

        new SpectrumTapeCodec(SpectrumTapeCodec.Tap).Encode(recorded.Snapshot()).Bytes.Should().Equal(file);
        recorded.IsDirty.Should().BeTrue();
    }

    /// <summary>
    ///  The tape moves while a program with interrupts off reads the port in a loop, and stops soon after.
    /// </summary>
    [TestMethod]
    public void ListeningMovesTheTape()
    {
        // LOOP: IN A,($FE) / JR LOOP, with interrupts off.
        byte[] rom = new byte[SpectrumRoms.RomSize];
        ((byte[])[0xF3, 0xDB, 0xFE, 0x18, 0xFC]).CopyTo(rom, 0);
        SpectrumMachine machine = new(SpectrumModel.Spectrum48K, new(rom));
        SpectrumCassetteDrive drive = machine.Bus.CassetteDrive;
        drive.Play(Tape([0x12, 100, 0, 0xFF, 0xFF]), "a.tzx");
        drive.Activity.Should().Be(DeviceActivity.Idle);
        machine.Run(3_000);
        drive.Activity.Should().Be(DeviceActivity.Reading);

        // The same with interrupts on is a program waiting for a key.
        rom[0] = 0xFB;
        SpectrumMachine keys = new(SpectrumModel.Spectrum48K, new(rom));
        keys.Bus.CassetteDrive.Play(Tape([0x12, 100, 0, 0xFF, 0xFF]), "a.tzx");
        keys.Run(3_000);
        keys.Bus.CassetteDrive.Activity.Should().Be(DeviceActivity.Idle);

        machine.Bus.Cassette.Read(interrupts: true);
        for (int i = 0; i < 4_190_000; i++) { machine.Bus.Cassette.Tick(output: false); }
        drive.Activity.Should().Be(DeviceActivity.Reading);
        for (int i = 0; i < 20_000; i++) { machine.Bus.Cassette.Tick(output: false); }
        drive.Activity.Should().Be(DeviceActivity.Idle);
    }

    /// <summary>
    ///  The ROM's SAVE records a program that its LOAD reads back, from the tape and from its sound.
    /// </summary>
    /// <param name="sound">Whether it is loaded from a <c>.wav</c> recording.</param>
    [TestMethod]
    [DataRow(data: false)]
    [DataRow(data: true)]
    public void RomSavesAndLoads(bool sound)
    {
        SpectrumRoms roms = SpectrumMameTraces.LoadRoms();
        SpectrumMachine machine = Started(roms);
        SpectrumTape tape = new();
        machine.Bus.CassetteDrive.Record(tape, "new.tzx");
        Type(machine, text: "10p6*7\r");
        Type(machine, text: "s\"t\"\r");
        machine.Run(3_500_000);

        // "Start tape, then press any key."
        Type(machine, text: "\r");
        RunUntil(machine, () => tape.Blocks.Count == 2, seconds: 20);
        SpectrumTape.StandardData(tape.Blocks[0].Span)[..13].ToArray()
            .Should().Equal([0x00, 0x00, .. "t         "u8, 21]);

        machine = Started(roms);
        if (sound) { machine.Bus.CassetteDrive.Play(new WaveTape(Sound(tape)), "t.wav"); }
        else { machine.Bus.CassetteDrive.Play(tape, "new.tzx"); }
        Type(machine, text: "j\"\"\r");
        RunUntil(machine, () => machine.Bus.Cassette.AtEnd || !machine.Bus.Cassette.IsMoving, seconds: 30, after: 2);
        Type(machine, text: "r\r");
        machine.Run(1_000_000);
        SpectrumMachineTests.ScreenText(machine, 0).Should().Be("42");
    }

    /// <summary>
    ///  A published tape loads a program, whose last block a "stop the tape" follows at once, and it runs.
    /// </summary>
    [TestMethod]
    public void PublishedTapeLoads()
    {
        SpectrumMachine machine = Started(SpectrumMameTraces.LoadRoms());
        machine.Bus.CassetteDrive.Play(MediaOrSkip("brainst"), "brainst.tzx");
        Type(machine, "j\"\"\r");
        machine.Run(50UL * 3_500_000);
        machine.Bus.Cassette.IsMoving.Should().BeFalse();
        Enumerable.Range(0, 24).Select(row => SpectrumMachineTests.ScreenText(machine, row).Trim())
            .Should().Contain("Enter difficulty (1 - 5)");
    }

    /// <summary>
    ///  Reads the tapes of MAME's <c>spectrum_cass</c> list in <c>RETROCORE_SPECTRUM_MEDIA</c>, or ends the test
    ///  inconclusive without them.
    /// </summary>
    /// <returns>Each tape's file name and image.</returns>
    internal static IEnumerable<(string Name, byte[] Image)> TapesOrSkip()
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_SPECTRUM_MEDIA");
        string? folder = directory is null ? null : Path.Join(directory, "spectrum_cass", "spectrum_cass");
        if (!Directory.Exists(folder))
        {
            Assert.Inconclusive("Set RETROCORE_SPECTRUM_MEDIA to a folder with MAME's spectrum_cass list.");
        }

        foreach (string path in Directory.EnumerateFiles(folder, "*.zip").Order(StringComparer.Ordinal))
        {
            using ZipArchive archive = ZipFile.OpenRead(path);
            foreach (ZipArchiveEntry entry in archive.Entries)
            {
                using Stream stream = entry.Open();
                using MemoryStream bytes = new();
                stream.CopyTo(bytes);
                yield return ($"{Path.GetFileNameWithoutExtension(path)}/{entry.Name}", bytes.ToArray());
            }
        }
    }

    private static SpectrumTape MediaOrSkip(string name)
    {
        string? directory = Environment.GetEnvironmentVariable("RETROCORE_SPECTRUM_MEDIA");
        string? path = directory is null ? null : Path.Join(directory, "spectrum_cass", "spectrum_cass", $"{name}.zip");
        if (path is null || !File.Exists(path))
        {
            Assert.Inconclusive("Set RETROCORE_SPECTRUM_MEDIA to a folder with MAME's spectrum_cass list.");
        }

        using ZipArchive archive = ZipFile.OpenRead(path);
        using Stream stream = archive.Entries[0].Open();
        using MemoryStream bytes = new();
        stream.CopyTo(bytes);
        return SpectrumTapeCodec.Load(bytes.ToArray()).Tape;
    }

    /// <summary>
    ///  Makes a recording of 44.1 kHz of a tape's signal.
    /// </summary>
    /// <param name="tape">The tape.</param>
    /// <returns>The <c>.wav</c> file.</returns>
    internal static byte[] Sound(SpectrumTape tape)
    {
        const int Rate = 44_100;
        List<short> samples = [];
        double time = 0;
        foreach ((bool level, int length) in new SpectrumTapeSignal(tape).Play())
        {
            time += (double)length * Rate / SpectrumTapeSignal.UnitsPerSecond;
            while (samples.Count < time) { samples.Add((short)(level ? 16_000 : -16_000)); }
        }

        byte[] wave = WaveFile.Create(samples.Count, Rate);
        for (int i = 0; i < samples.Count; i++) { WaveFile.Put(wave, i, samples[i]); }
        return wave;
    }

    private static SpectrumMachine Started(SpectrumRoms roms)
    {
        SpectrumMachine machine = new(SpectrumModel.Spectrum48K, roms);
        machine.Run((ulong)machine.Bus.Ula.CyclesPerFrame * 120);
        return machine;
    }

    private static void Type(SpectrumMachine machine, string text)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.StepCycle(); }
    }

    private static void RunUntil(SpectrumMachine machine, Func<bool> done, int seconds, int after = 0)
    {
        machine.Run((ulong)after * 3_500_000);
        for (int tenth = 0; !done(); tenth++)
        {
            tenth.Should().BeLessThan(seconds * 10, "it is done by then");
            machine.Run(350_000);
        }
    }

    private static SpectrumTape Tape(params byte[][] blocks) => SpectrumTape.FromTzx(
        [.. "ZXTape!"u8, 0x1A, 1, 20, .. blocks.SelectMany(block => block)]);

    private static List<(bool Level, int Length)> Play(params byte[][] blocks) =>
        [.. new SpectrumTapeSignal(Tape(blocks)).Play()];
}
