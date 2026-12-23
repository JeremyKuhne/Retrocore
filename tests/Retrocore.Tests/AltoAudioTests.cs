// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Globalization;
using Retrocore.Cpu.Alto;
using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The Alto's music hardware: the digital-to-analog converter and the organ keyboard, and the Smalltalk-72 music
///  system, which plays with them.
/// </summary>
[TestClass]
public class AltoAudioTests
{
    /// <summary>
    ///  The converter holds each word stored until the next, as a level around 100000B: a square wave of
    ///  stores comes out as one.
    /// </summary>
    [TestMethod]
    public void HoldsEachWordStored()
    {
        AltoMachine alto = new(model: AltoModel.AltoI, musicHardware: true);
        AltoAudio audio = alto.Audio ?? throw new InvalidOperationException("No music hardware.");
        IAudioSource source = alto;
        CollectingAudioSink sink = new();
        source.Channels.Should().Be(1);
        source.SampleRate.Should().Be(48000);
        source.Attach(sink);
        audio.Value.Should().Be(0x8000);

        // 1 kHz: half a wave is 24 samples.
        int half = AltoMachine.CyclesPerSecond / 2000;
        for (int wave = 0; wave < 10; wave++)
        {
            Store(alto, 0xC000);
            AltoDisplayTests.RunFor(alto, half);
            Store(alto, 0x4000);
            AltoDisplayTests.RunFor(alto, half);
        }

        audio.Value.Should().Be(0x4000);
        source.Flush();
        float[] left = [.. sink.Samples.ToArray().Where((_, index) => index % 2 == 0)];
        left.Length.Should().BeInRange(479, 481, "10 ms at 48 kHz");
        left[12].Should().BeApproximately(0.5f, 0.05f);
        left[36].Should().BeApproximately(-0.5f, 0.05f);
        left[60].Should().BeApproximately(0.5f, 0.05f);
    }

    /// <summary>
    ///  The organ keyboard reads with no key held in each of its 16 words. Without the hardware the Alto I reads 0
    ///  there, the Alto II all ones, and there is no sound.
    /// </summary>
    [TestMethod]
    public void OrganKeyboardHasNoKeysHeld()
    {
        AltoMachine music = new(model: AltoModel.AltoI, musicHardware: true);
        AltoMachine altoI = new(model: AltoModel.AltoI);
        AltoMachine altoII = new();
        for (int word = 0; word < AltoAudio.OrganWords; word++)
        {
            ushort address = (ushort)(AltoAudio.OrganAddress + word);
            Read(music, address).Should().Be(AltoAudio.NoOrganKeys);
            Read(altoI, address).Should().Be(0);
            Read(altoII, address).Should().Be(0xFFFF);
        }

        altoI.Audio.Should().BeNull();
        IAudioSource silent = altoI;
        CollectingAudioSink sink = new();
        silent.Attach(sink);
        Store(altoI, 0xC000);
        AltoDisplayTests.RunFor(altoI, 10_000);
        silent.Flush();
        sink.Samples.Length.Should().Be(0);
    }

    /// <summary>
    ///  The launch fits the hardware when asked to, with its sound on unless the launch turns it off, and the panel's
    ///  Sound button turns it on and off; an Alto without it has no sound to turn off.
    /// </summary>
    [TestMethod]
    public void LaunchFitsTheMusicHardware()
    {
        using (AltoDebugTarget none = AltoDebugTarget.Launch(new() { ["model"] = "alto1" }))
        {
            none.Machine.Audio.Should().BeNull();
            none.Hardware().Single(row => row.Id == "music").Value.Should().Be("None");
            none.SoundState.Should().BeNull();
            none.Devices.Requests.Should().NotContainKey("retro/sound");
            none.TakeAudio().Should().BeNull();
        }

        using AltoDebugTarget target = AltoDebugTarget.Launch(new() { ["model"] = "alto1", ["musicHardware"] = true });
        target.Hardware().Single(row => row.Id == "music").Value.Should().Be("Fitted");
        Mode(target).Should().Be("speaker");
        AltoDisplayTests.RunFor(target.Machine, 1_000_000);
        target.TakeAudio().Should().NotBeNull();

        target.Devices.Requests["retro/sound"](new() { ["mode"] = "off" });
        Mode(target).Should().Be("off");
        target.Hardware().Single(row => row.Id == "music").Value.Should().Be("Fitted, sound off");
        target.TakeAudio().Should().BeNull();

        using AltoDebugTarget quiet = AltoDebugTarget.Launch(new() { ["musicHardware"] = true, ["sound"] = "off" });
        Mode(quiet).Should().Be("off");
        Action wrong = () => AltoDebugTarget.Launch(new() { ["musicHardware"] = true, ["sound"] = "loud" });
        wrong.Should().Throw<ArgumentException>().WithMessage("*off or speaker*");
    }

    /// <summary>
    ///  The Smalltalk-72 music system plays its piece <c>hh</c> on an Alto I with the samples that ContrAlto 2's
    ///  converter gets, about 13,000 a second.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The oracle's file is <c>alto1-music.txt</c>, a line of the cycle and the word for each of ContrAlto's stores,
    ///   found as <see cref="AltoContraltoOracleTests"/> finds its suite. Each has a word left from before the piece, here
    ///   the eighth and there the first. After 2,712 words the two differ as
    ///   their speeds do: the music system changes each note's loudness 60 times a second, which then falls at another
    ///   sample.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void MusicSystemPlaysAsOnContralto()
    {
        ushort[] expected =
        [
            .. File.ReadLines(AltoContraltoOracleTests.OracleFile("alto1-music.txt"))
                .Take(2600)
                .Select(line => ushort.Parse(line.AsSpan(line.IndexOf(' ') + 1), NumberStyles.None, CultureInfo.InvariantCulture))
        ];

        AltoMachine alto = new(model: AltoModel.AltoI, hostAddress: 0x31, musicHardware: true);
        AltoAudio audio = alto.Audio ?? throw new InvalidOperationException("No music hardware.");
        PeakAudioSink sink = new();
        IAudioSource source = alto;
        source.Attach(sink);
        List<ushort> samples = [];
        ulong first = 0;
        ulong last = 0;
        alto.Memory.MapIo(AltoAudio.ConverterAddress, read: null, value =>
        {
            first = samples.Count == 0 ? alto.Engine.Cycles : first;
            last = alto.Engine.Cycles;
            samples.Add(value);
            audio.Store(last, value);
        });

        byte[] image = File.ReadAllBytes(AltoDiskTests.MediaFile("music.dsk"));
        alto.Disk.Drives[0].Insert(DiabloPack.FromImage(image), "music", DiabloPackCodec.Name);
        alto.Boot();
        AltoDisplayTests.RunFor(alto, 60_000_000);

        // The Executive asks for the date. The command file puts the music microcode in the control RAM and boots
        // again, which loses its last line, the one that starts Smalltalk.
        Type(alto, "12/22 1200\r", 40);
        Type(alto, "@hh@\r", 120);
        Type(alto, "resume hh.sv2\r", 60);
        Type(alto, "hh p\n", 0);
        ulong deadline = alto.Engine.Cycles + 60_000_000;
        while (samples.Count <= expected.Length && alto.Engine.Cycles < deadline)
        {
            alto.Step();
        }

        samples.Count.Should().BeGreaterThan(expected.Length, "the piece plays");
        samples.Skip(8).Take(expected.Length - 8).Should().Equal(expected.Skip(8));
        source.Flush();
        sink.Peak.Should().BeGreaterThan(0.01f, "the piece is heard");
        double rate = (samples.Count - 1) * (double)AltoMachine.CyclesPerSecond / (last - first);
        rate.Should().BeInRange(12_800, 13_400);
    }

    private static void Type(AltoMachine alto, string text, int millionCycles)
    {
        foreach (char character in text)
        {
            alto.Keyboard.Type(character).Should().BeTrue($"a key types '{character}'");
            while (alto.Keyboard.Pending != 0)
            {
                alto.Step();
            }

            AltoDisplayTests.RunFor(alto, AltoKeyboard.TypingCycles);
        }

        AltoDisplayTests.RunFor(alto, millionCycles * 1_000_000);
    }

    private static string? Mode(AltoDebugTarget target) => target.SoundState?.GetValue<string>();

    private static ushort Read(AltoMachine alto, ushort address) =>
        alto.Memory.Read(AltoTasks.Emulator, address, extended: false);

    private static void Store(AltoMachine alto, ushort value) =>
        alto.Memory.Write(AltoTasks.Emulator, AltoAudio.ConverterAddress, extended: false, value);
}
