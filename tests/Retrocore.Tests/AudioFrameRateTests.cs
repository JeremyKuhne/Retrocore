// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Acorn;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.Vic20;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Tests;

/// <summary>
///  Each second of a machine's clock, the clock hosts pace it by, gives exactly the sample rate's frames of sound.
/// </summary>
/// <remarks>
///  <para>
///   The machines are built with blank ROMs, and the sink is attached as the run starts. The run ends at the first
///   CPU step at or past the second's last tick, so it may run a few ticks over, which can end one more frame. The
///   Apple II is left out: its mixer runs at 1,020,500 Hz, 16 parts in a million off the 1,020,484 Hz it is paced at,
///   so it makes 47,999.25 frames a second of its clock.
///  </para>
/// </remarks>
[TestClass]
public sealed class AudioFrameRateTests
{
    /// <summary>
    ///  Every machine with sound on the shared integrator, by name.
    /// </summary>
    public static IEnumerable<object[]> Machines => s_machines.Keys.Select(name => new object[] { name });

    private static readonly Dictionary<string, Func<IMachine>> s_machines = new()
    {
        ["apple3"] = () => new Apple3Machine(new Apple3Roms(new byte[0x1000], new byte[256])),
        ["atari800-ntsc"] = () => new AtariMachine(new AtariRoms(new byte[AtariRoms.Size]), standard: AtariVideoStandard.Ntsc),
        ["atari800-pal"] = () => new AtariMachine(new AtariRoms(new byte[AtariRoms.Size]), standard: AtariVideoStandard.Pal),
        ["bbc"] = () =>
        {
            BbcRoms roms = new(new byte[16384], new byte[960]);
            roms.Fit(0, new byte[16384]);
            return new BbcMachine(roms);
        },
        ["kaypro2"] = () => new KayproMachine(
            new KayproRoms(new byte[KayproRoms.MonitorSize], new byte[KayproRoms.CharacterGeneratorSize])),
        ["pet"] = () => new PetMachine(new PetRoms(new byte[0x7000], new byte[0x800])),
        ["trs80-model100"] = () => new Trs80Model100Machine(
            new Trs80Model100Configuration(),
            new Trs80Model100Roms(new byte[Trs80Model100Roms.RomSize])),
        ["vic20-ntsc"] = () => new Vic20Machine(new Vic20Roms(new byte[0x2000], new byte[0x2000], new byte[0x1000]), VicVideoStandard.Ntsc),
        ["vic20-pal"] = () => new Vic20Machine(new Vic20Roms(new byte[0x2000], new byte[0x2000], new byte[0x1000]), VicVideoStandard.Pal)
    };

    /// <summary>
    ///  The seconds of one whole period of the clock's ratio, measured from where the sink is attached, give the sample
    ///  rate's frames for each, or one more.
    /// </summary>
    /// <param name="name">The machine.</param>
    [TestMethod]
    [DynamicData(nameof(Machines))]
    public void ClockSecondGivesExactFrames(string name)
    {
        IMachine machine = s_machines[name]();
        IMachineClock clock = (IMachineClock)machine;
        IAudioSource audio = (IAudioSource)machine;
        CountingAudioSink sink = new();

        // The clock's numerator of ticks takes its denominator of seconds: one second, but for the Apple III's eleven.
        ClockRate rate = clock.TicksPerSecond;
        ulong ticks = rate.Numerator;
        long expected = audio.SampleRate * (long)rate.Denominator;
        audio.Attach(sink);
        ulong start = clock.Ticks;
        while (clock.Ticks - start < ticks) { machine.StepCycle(); }
        audio.Flush();
        (sink.Samples / 2).Should().BeInRange((int)expected, (int)expected + 1);
    }
}
