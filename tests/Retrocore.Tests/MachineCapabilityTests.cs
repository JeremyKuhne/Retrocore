// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines;
using Retrocore.Machines.Acorn;
using Retrocore.Machines.Altair;
using Retrocore.Machines.Apple1;
using Retrocore.Machines.Apple2;
using Retrocore.Machines.Apple3;
using Retrocore.Machines.Atari;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Vic20;
using Retrocore.Machines.Imsai;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Osi;
using Retrocore.Machines.Sol;
using Retrocore.Machines.Trs80;
using Retrocore.Machines.Trs80Model100;

namespace Retrocore.Tests;

/// <summary>
///  The contracts of the machine capabilities, <see cref="IMachineClock"/>, <see cref="IMachineLifecycle"/>,
///  <see cref="IAudioSource"/>, <see cref="IKeyboard"/>, <see cref="IKeyMatrix"/>, <see cref="IMemoryInspection"/> and
///  <see cref="IPortInspection"/>, on every machine, built with blank ROMs.
/// </summary>
/// <remarks>
///  <para>
///   Blank ROMs make every 6502, 6800 and 6809 vector zero, but for the Commodore 64's reset and IRQ vectors, $0200,
///   as its $0000 is the processor port, and give the Z80s and the 8080 a ROM of NOPs; the 6800 Model 400 starts with
///   a <c>BRA *</c> at $0000, as its core refuses opcode $00. The reset tests put NOPs in RAM where the 6502s, the 6800
///   and the 6809 start, so no firmware is needed.
///  </para>
/// </remarks>
[TestClass]
public class MachineCapabilityTests
{
    /// <summary>
    ///  Every machine, by its identifier, with the capabilities it supports.
    /// </summary>
    public static IEnumerable<object[]> Machines => s_machines.Keys.Select(id => new object[] { id });

    private static readonly Dictionary<string, Func<IMachine>> s_machines = new()
    {
        ["altair"] = () => new AltairMachine(new AltairConfiguration()),
        ["imsai"] = Imsai,
        ["apple1"] = () => new Apple1Machine(
            new Apple1Configuration(),
            new Apple1Roms(new byte[Apple1Roms.MonitorSize], new byte[Apple1Roms.CharacterGeneratorSize], new byte[Apple1Roms.CassetteSize])),
        ["apple2"] = () => Apple2(),
        ["apple2-mockingboard"] = () =>
        {
            Apple2Machine machine = Apple2();
            machine.Bus.InstallMockingboard();
            return machine;
        },
        ["apple3"] = () => new Apple3Machine(new Apple3Roms(new byte[0x1000], new byte[256])),
        ["atari800"] = () => new AtariMachine(new AtariRoms(new byte[AtariRoms.Size])),
        ["bbc"] = () => new BbcMachine(Bbc()),
        ["c64"] = () => new C64Machine(new C64Roms(new byte[0x2000], C64Kernal(), new byte[0x1000])),
        ["coco"] = () => new CocoMachine(
            new CocoConfiguration(),
            CocoRoms.ForCoco12(new byte[CocoRoms.BasicSize], new byte[CocoRoms.BasicSize])),
        ["kaypro2"] = () => new KayproMachine(
            new KayproRoms(new byte[KayproRoms.MonitorSize], new byte[KayproRoms.CharacterGeneratorSize])),
        ["osi400-6502"] = () => new Osi400M6502Machine(new Osi400Configuration(), new Osi400Roms(new byte[Osi400Roms.PromSize])),
        ["osi400-6800"] = () => Osi400M6800(),
        ["pet"] = () => new PetMachine(new PetRoms(new byte[0x7000], new byte[0x800])),
        ["sol20"] = () => new SolMachine(
            new SolConfiguration(),
            new SolRoms { Personality = new byte[SolRoms.MaximumPersonalitySize] }),
        ["sol10"] = () => new SolMachine(
            new SolConfiguration { Model = SolModel.Sol10 },
            new SolRoms { Personality = new byte[SolRoms.MaximumPersonalitySize] }),
        ["trs80-model1"] = () => new Trs80Machine(
            new Trs80Configuration(),
            new Trs80Roms(new byte[0x3000], new byte[Trs80Roms.CharacterGeneratorSize])),
        ["trs80-model2"] = () => new Trs80Model2Machine(
            new Trs80Model2Configuration(),
            new Trs80Model2Roms(new byte[Trs80Model2Roms.BootSize], new byte[Trs80Model2Roms.CharacterGeneratorSize])),
        ["trs80-model3"] = () => new Trs80Model3Machine(
            new Trs80Model3Configuration(),
            new Trs80Model3Roms(new byte[Trs80Model3Roms.SystemSize], new byte[Trs80Model3Roms.CharacterGeneratorSize])),
        ["trs80-model100"] = () => new Trs80Model100Machine(
            new Trs80Model100Configuration(),
            new Trs80Model100Roms(new byte[Trs80Model100Roms.RomSize])),
        ["vic20"] = () => new Vic20Machine(new Vic20Roms(new byte[0x2000], new byte[0x2000], new byte[0x1000]))
    };

    // The sound each machine has; the others have none the capability reports.
    private static readonly Dictionary<string, int> s_channels = new()
    {
        ["apple2"] = 1, ["apple2-mockingboard"] = 2, ["apple3"] = 1, ["atari800"] = 1, ["bbc"] = 1,
        ["c64"] = 1, ["coco"] = 1, ["kaypro2"] = 1, ["pet"] = 1, ["trs80-model100"] = 1, ["vic20"] = 1
    };

    // The largest key code each machine types; the others type ASCII.
    private static readonly Dictionary<string, int> s_maximumCodes = new()
    {
        ["bbc"] = 0xFF, ["c64"] = 0xFF, ["kaypro2"] = 0xFF, ["pet"] = 0xFF,
        ["sol20"] = 0xFF, ["sol10"] = 0xFF,
        ["trs80-model2"] = 0xFF, ["trs80-model100"] = 143, ["vic20"] = 0xFF
    };

    // The machines with a Z80, an 8080 or an 8085, whose NOP is zero.
    private static readonly HashSet<string> s_z80s =
        ["altair", "imsai", "kaypro2", "sol20", "sol10", "trs80-model1", "trs80-model2", "trs80-model3", "trs80-model100"];

    // The machines whose reset takes no cycles, so the CPU is at its handler at once.
    private static readonly HashSet<string> s_immediateResets =
        ["altair", "imsai", "kaypro2", "sol20", "sol10", "trs80-model2", "trs80-model100"];

    // The resets each machine has.
    private static readonly Dictionary<string, ResetKind> s_resets = new()
    {
        ["atari800"] = ResetKind.PowerOn, ["bbc"] = ResetKind.Warm | ResetKind.Alternate,
        ["trs80-model100"] = ResetKind.PowerOn | ResetKind.Warm
    };

    /// <summary>
    ///  Every machine has every capability but sound, which only the machines with a speaker or a sound chip the
    ///  debugger plays have, the key matrix, which only the Atari, the VIC-20 and the 64 have, and port inspection,
    ///  which only the CPUs with an I/O space whose devices can be read without side effects have.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DynamicData(nameof(Machines))]
    public void MachinesHaveTheirCapabilities(string id)
    {
        IMachine machine = s_machines[id]();
        machine.Should().BeAssignableTo<IMachineClock>();
        machine.Should().BeAssignableTo<IMachineLifecycle>();
        machine.Should().BeAssignableTo<IKeyboard>();
        machine.Should().BeAssignableTo<IMemoryInspection>();
        (machine is IAudioSource).Should().Be(s_channels.ContainsKey(id));
        (machine is IKeyMatrix).Should().Be(id is "atari800" or "vic20" or "c64" or "sol20" or "sol10" or "trs80-model2");
        (machine is IPortInspection).Should().Be(id is "altair" or "imsai" or "sol20" or "sol10" or "trs80-model100");
        ((IMachineLifecycle)machine).Supported.Should().Be(s_resets.GetValueOrDefault(id, ResetKind.Warm));
    }

    /// <summary>
    ///  The clock runs at a positive rate, only goes up, and keeps its ticks through each reset; the cycles it
    ///  estimates fit in a budget are at least one and at most the most asked for.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DynamicData(nameof(Machines))]
    public void ClockOnlyGoesUpThroughResets(string id)
    {
        IMachine machine = s_machines[id]();
        IMachineClock clock = (IMachineClock)machine;
        IMachineLifecycle lifecycle = (IMachineLifecycle)machine;

        clock.TicksPerSecond.Denominator.Should().BeGreaterThan(0UL);
        clock.TicksPerSecond.Hertz.Should().BeGreaterThan(100_000);
        clock.ReferenceHertz.Should().BeGreaterThan(100_000);
        clock.CyclesWithin(0, 10).Should().Be(1);
        clock.CyclesWithin(ulong.MaxValue / 2, 10).Should().BeInRange(1, 10);
        clock.CyclesWithin(1000, 0).Should().Be(1);

        ulong ticks = clock.Ticks;
        foreach (ResetKind kind in Kinds(lifecycle.Supported))
        {
            Run(machine, 1000);
            clock.Ticks.Should().BeGreaterThan(ticks, "the clock runs with the machine");
            ticks = clock.Ticks;
            lifecycle.Reset(kind);
            clock.Ticks.Should().BeGreaterThanOrEqualTo(ticks, $"a {kind} reset keeps the clock's ticks");
            ticks = clock.Ticks;
        }
    }

    /// <summary>
    ///  The rates that are not whole numbers of hertz are exact ratios, and give the rates the debugger paced the
    ///  machines at before the capability.
    /// </summary>
    [TestMethod]
    public void ClockRatesAreExact()
    {
        IMachineClock apple3 = (IMachineClock)s_machines["apple3"]();
        apple3.TicksPerSecond.Should().Be(new ClockRate(11_250_000, 11));
        apple3.TicksPerSecond.Hertz.Should().Be(Apple3Machine.SlotClockHertz);
        apple3.ReferenceHertz.Should().Be(1_400_000);

        IMachineClock coco = (IMachineClock)s_machines["coco"]();
        coco.TicksPerSecond.Hertz.Should().Be(CocoTiming.CrystalHertz / 8);
        coco.ReferenceHertz.Should().Be((int)Math.Round(CocoTiming.ClockHertz));

        ((IMachineClock)s_machines["apple2"]()).TicksPerSecond.Should().Be(ClockRate.FromHertz(1_020_484));

        IMachineClock sol20 = (IMachineClock)s_machines["sol20"]();
        sol20.TicksPerSecond.Should().Be(new ClockRate(22_500_000, 11));
        sol20.ReferenceHertz.Should().Be(SolTiming.ClockHertz);
    }

    /// <summary>
    ///  After each reset a machine supports, the CPU reaches the reset's handler within a few cycles, from a slide of
    ///  NOPs that has taken it elsewhere; one it does not support is refused.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DynamicData(nameof(Machines))]
    public void EachResetReachesItsEntry(string id)
    {
        IMachine machine = s_machines[id]();
        IMachineLifecycle lifecycle = (IMachineLifecycle)machine;

        // Every blank vector is $0000, but for the Commodore 64's reset vector, $0200, as its $0000 is the processor
        // port; on the Z80s and the 8080 the reset starts at $0000 too. NOPs from there take the CPU away, where it
        // would take thousands of cycles to come back but for a reset.
        IMemoryInspection memory = (IMemoryInspection)machine;
        byte nop = Nop(id);
        for (int address = 0; address < 0x1000; address++)
        {
            ushort at = (ushort)address;
            if (memory.KindAt(at) == MemoryKind.Ram) { memory.Poke(at, nop); }
        }

        foreach (ResetKind kind in Kinds(lifecycle.Supported))
        {
            Run(machine, 1000);
            machine.Cpu.ProgramCounter.Should().BeInRange(0x0010, 0x0FFF, "the CPU has run on through the NOPs");
            lifecycle.AtResetEntry.Should().BeFalse();

            lifecycle.Reset(kind);
            int cycles = 0;
            while (!lifecycle.AtResetEntry)
            {
                machine.StepCycle();
                (++cycles).Should().BeLessThan(100, $"a {kind} reset reaches its handler");
            }

            machine.Cpu.IsInstructionBoundary.Should().BeTrue();
            if (s_immediateResets.Contains(id)) { cycles.Should().Be(0, $"a {kind} reset takes no cycles"); }
        }

        foreach (ResetKind kind in Kinds(~lifecycle.Supported & (ResetKind.PowerOn | ResetKind.Warm | ResetKind.Alternate)))
        {
            Action reset = () => lifecycle.Reset(kind);
            reset.Should().Throw<NotSupportedException>();
        }

        Action both = () => lifecycle.Reset(ResetKind.PowerOn | ResetKind.Warm);
        both.Should().Throw<NotSupportedException>();
    }

    /// <summary>
    ///  Where a 6502's handler starts is its reset vector, and only there.
    /// </summary>
    [TestMethod]
    public void ResetEntryIsTheVector()
    {
        // The IIe's 16K ROM is $C000-$FFFF: reset to $0300, and the BRK there to $0400 through the IRQ vector.
        byte[] system = new byte[16384];
        system[0x3FFD] = 0x03;
        system[0x3FFF] = 0x04;
        Apple2Machine apple = new(Apple2Model.IIeEnhanced, new Apple2Roms(system, new byte[4096]));
        IMachineLifecycle lifecycle = apple;
        lifecycle.Reset(ResetKind.Warm);
        while (!apple.Processor.IsInstructionBoundary) { apple.StepCycle(); }
        apple.Processor.Registers.ProgramCounter.Should().Be(0x0300);
        lifecycle.AtResetEntry.Should().BeTrue();

        apple.StepInstruction(32);
        apple.Processor.Registers.ProgramCounter.Should().Be(0x0400);
        lifecycle.AtResetEntry.Should().BeFalse();
    }

    /// <summary>
    ///  The Apple III's alternate reset is there only in Apple II emulation with RESET's NMI enabled, where it is its
    ///  only reset; it interrupts, and its handler is the NMI vector's.
    /// </summary>
    [TestMethod]
    public void Apple3AlternateResetIsTheNmi()
    {
        byte[] boot = new byte[0x1000];
        boot[0xFFB] = 0x05;
        Apple3Machine apple3 = new(new Apple3Roms(boot, new byte[256]));
        IMachineLifecycle lifecycle = apple3;
        lifecycle.Supported.Should().Be(ResetKind.Warm);

        // I/O, the ROM and NMI on, and VIA 1's port A, the bank register, driven; then its bit 6 low, Apple II mode,
        // which hides the VIAs.
        apple3.Bus.Write(0xFFDF, Apple3Bus.IoEnable | Apple3Bus.RomEnable | Apple3Bus.NmiEnable | 0x02);
        apple3.Bus.Write(0xFFD3, 0xFF);
        apple3.Bus.Write(0xFFEF, 0x40);
        apple3.Bus.Write(0xFFE3, 0xFF);
        apple3.Bus.AppleIIMode.Should().BeFalse();
        lifecycle.Supported.Should().Be(ResetKind.Warm, "the alternate reset is Apple II emulation's");
        apple3.Bus.Write(0xFFEF, 0x00);
        apple3.Bus.AppleIIMode.Should().BeTrue();
        lifecycle.Supported.Should().Be(ResetKind.Alternate, "the processor cannot be reset in Apple II emulation");
        Action warm = () => lifecycle.Reset(ResetKind.Warm);
        warm.Should().Throw<NotSupportedException>();

        Run(apple3, 100);
        lifecycle.Reset(ResetKind.Alternate);
        int cycles = 0;
        while (!lifecycle.AtResetEntry)
        {
            apple3.StepCycle();
            (++cycles).Should().BeLessThan(1000, "the NMI is taken at the next instruction");
        }

        apple3.Processor.Registers.ProgramCounter.Should().Be(0x0500);
    }

    /// <summary>
    ///  The Altair's disk and multi-boot loaders are PROMs, and read as ROM.
    /// </summary>
    [TestMethod]
    public void AltairLoadersAreRom()
    {
        IMachine altair = s_machines["altair"]();
        altair.AreaKind((int)AltairMemoryArea.Dbl).Should().Be(MemoryKind.Rom);
        altair.AreaKind((int)AltairMemoryArea.Mbl).Should().Be(MemoryKind.Rom);
        altair.AreaKind((int)AltairMemoryArea.Ram).Should().Be(MemoryKind.Ram);
    }

    /// <summary>
    ///  Exactly the addresses whose memory is RAM or the video's own can be poked; a byte poked into RAM reads back,
    ///  and poking every byte leaves every device register reading as it did, so no flag, latch or switch changed.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DynamicData(nameof(Machines))]
    public void PokesWriteMemoryAndNoDevice(string id)
    {
        IMachine machine = s_machines[id]();
        Run(machine, 1000);
        IMemoryInspection memory = (IMemoryInspection)machine;
        byte[] devices = new byte[0x10000];
        int poked = 0;
        for (int address = 0; address < 0x10000; address++)
        {
            ushort at = (ushort)address;
            if (memory.KindAt(at) == MemoryKind.Io) { devices[address] = machine.Peek(at); }
        }

        for (int address = 0; address < 0x10000; address++)
        {
            ushort at = (ushort)address;
            bool pokeable = memory.KindAt(at) == MemoryKind.Ram || memory.IsVideo(memory.ReadArea(at));
            memory.CanPoke(at).Should().Be(pokeable, $"${address:X4} is {memory.KindAt(at)} in {memory.ReadArea(at)}");

            // An area's kind is what it holds wherever it is mapped, but for holes in it, as past the Kaypro's ROM.
            if (memory.KindAt(at) != MemoryKind.None)
            {
                memory.KindOf(memory.ReadArea(at)).Should().Be(memory.KindAt(at), $"${address:X4} is {memory.ReadArea(at)}");
            }

            if (!pokeable)
            {
                Action poke = () => memory.Poke(at, 0);
                poke.Should().Throw<ArgumentException>();
                continue;
            }

            byte before = machine.Peek(at);
            byte value = (byte)(before ^ 0x5A);
            memory.Poke(at, value);
            if (memory.KindAt(at) == MemoryKind.Ram) { machine.Peek(at).Should().Be(value, $"${address:X4} is RAM"); }
            memory.Poke(at, before);
            poked++;
        }

        poked.Should().BeGreaterThan(0);
        for (int address = 0; address < 0x10000; address++)
        {
            ushort at = (ushort)address;
            if (memory.KindAt(at) == MemoryKind.Io)
            {
                machine.Peek(at).Should().Be(devices[address], $"poking memory leaves the device at ${address:X4} alone");
            }
        }

        memory.KindOf(DayOfWeek.Monday).Should().Be(MemoryKind.None);
        memory.IsVideo(DayOfWeek.Monday).Should().BeFalse();
    }

    /// <summary>
    ///  Inspection takes addresses as wide as any CPU's, and a 16-bit machine uses the low 16 bits of one, as its CPU
    ///  does.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DynamicData(nameof(Machines))]
    public void WideAddressesUseTheBitsTheCpuDrives(string id)
    {
        IMachine machine = s_machines[id]();
        Run(machine, 1000);
        IMemoryInspection memory = (IMemoryInspection)machine;
        for (uint address = 0; address < 0x10000; address += 0x101)
        {
            foreach (uint wide in (uint[])[address | 0x1_0000, address | 0xFF_0000, address | 0xFFFF_0000])
            {
                machine.Peek(wide).Should().Be(machine.Peek(address), $"${wide:X8} is ${address:X4}");
                machine.MemoryArea(wide).Should().Be(machine.MemoryArea(address));
                memory.ReadArea(wide).Should().Be(memory.ReadArea(address));
                memory.WriteArea(wide).Should().Be(memory.WriteArea(address));
                memory.KindAt(wide).Should().Be(memory.KindAt(address));
                memory.CanPoke(wide).Should().Be(memory.CanPoke(address));
            }

            if (memory.KindAt(address) == MemoryKind.Ram)
            {
                byte before = machine.Peek(address);
                memory.Poke(address | 0x1_0000, (byte)(before ^ 0xA5));
                machine.Peek(address).Should().Be((byte)(before ^ 0xA5), $"${address | 0x1_0000:X5} pokes ${address:X4}");
                memory.Poke(address, before);
            }
        }
    }

    /// <summary>
    ///  The video's own memory is video wherever a machine has some apart from main RAM, and nowhere else.
    /// </summary>
    [TestMethod]
    public void VideoMemoryIsTheVideosOwn()
    {
        Video("pet").Should().Equal(nameof(PetMemoryArea.VideoRam));
        Video("sol20").Should().Equal(nameof(SolMemoryArea.DisplayRam));
        Video("sol10").Should().Equal(nameof(SolMemoryArea.DisplayRam));
        Video("vic20").Should().Equal(nameof(Vic20MemoryArea.ColourRam));
        Video("kaypro2").Should().Equal(nameof(KayproMemoryArea.Video));
        Video("trs80-model1").Should().Equal(nameof(Trs80MemoryArea.Video));
        Video("trs80-model2").Should().BeEmpty("the Model II's video memory is banked out at power-on");
        Video("trs80-model3").Should().Equal(nameof(Trs80Model3MemoryArea.Video));
        Video("apple2").Should().BeEmpty("the text and graphics pages are main RAM");

        // Without the lowercase modification the Model I keeps seven bits of video memory: it is the video's, and
        // poked, though a byte stored does not read back.
        IMemoryInspection model1 = (IMemoryInspection)s_machines["trs80-model1"]();
        model1.KindAt(0x3C00).Should().Be(MemoryKind.Io);
        model1.CanPoke(0x3C00).Should().BeTrue();

        // The Kaypro's ROM window past the 2K monitor reads nothing.
        IMemoryInspection kaypro = (IMemoryInspection)s_machines["kaypro2"]();
        kaypro.KindAt(KayproRoms.MonitorSize - 1).Should().Be(MemoryKind.Rom);
        kaypro.KindAt(KayproRoms.MonitorSize).Should().Be(MemoryKind.None);
    }

    /// <summary>
    ///  Each machine's sound has its channels, and samples go to the sink attached, in whole stereo frames, until it
    ///  is taken away; a machine without sound has nothing to check here.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DynamicData(nameof(Machines))]
    public void AudioGoesToTheSinkAttached(string id)
    {
        IMachine machine = s_machines[id]();
        if (machine is not IAudioSource audio) { return; }
        audio.Channels.Should().Be(s_channels[id]);
        audio.SampleRate.Should().BeGreaterThan(8000);

        CountingAudioSink sink = new();
        audio.Attach(sink);
        Run(machine, 200_000);
        audio.Flush();
        sink.Samples.Should().BeGreaterThan(0);
        (sink.Samples % 2).Should().Be(0);

        audio.Attach(sink: null);
        int samples = sink.Samples;
        Run(machine, 200_000);
        audio.Flush();
        sink.Samples.Should().Be(samples);
    }

    /// <summary>
    ///  The Apple II's sound is the speaker's alone, one channel, while the Mockingboard is in but not mixed.
    /// </summary>
    [TestMethod]
    public void UnmixedMockingboardLeavesOneChannel()
    {
        Apple2Machine apple = (Apple2Machine)s_machines["apple2-mockingboard"]();
        IAudioSource audio = apple;
        audio.Channels.Should().Be(2);
        apple.Bus.Audio.MixMockingboard = false;
        audio.Channels.Should().Be(1);
    }

    /// <summary>
    ///  A key in range types, and one out of range is left out; where the keyboard counts what waits, the key waits.
    /// </summary>
    /// <param name="id">The machine.</param>
    [TestMethod]
    [DynamicData(nameof(Machines))]
    public void KeysTypeInRange(string id)
    {
        IKeyboard keyboard = (IKeyboard)s_machines[id]();
        keyboard.MaximumCode.Should().Be(s_maximumCodes.GetValueOrDefault(id, 0x7F));
        keyboard.Type(-1).Should().BeFalse();
        keyboard.Type(keyboard.MaximumCode + 1).Should().BeFalse();
        int? before = keyboard.Pending;
        keyboard.Type('A').Should().BeTrue();
        if (before is { } count) { keyboard.Pending.Should().Be(count + 1); }
    }

    /// <summary>
    ///  The Apple-1's reset drops the keys typed before it, as the debugger's reset did.
    /// </summary>
    [TestMethod]
    public void Apple1ResetDropsTypedKeys()
    {
        IMachine apple1 = s_machines["apple1"]();
        IKeyboard keyboard = (IKeyboard)apple1;
        keyboard.Type('A').Should().BeTrue();
        keyboard.Type('B').Should().BeTrue();
        keyboard.Pending.Should().BeGreaterThan(0);
        ((IMachineLifecycle)apple1).Reset(ResetKind.Warm);
        keyboard.Pending.Should().Be(0);
    }

    /// <summary>
    ///  The Atari's console keys, the VIC-20's RESTORE and the Model II's matrix keys are held and let go; a code for
    ///  no key is refused.
    /// </summary>
    [TestMethod]
    public void KeyMatrixHoldsKeys()
    {
        AtariMachine atari = (AtariMachine)s_machines["atari800"]();
        IKeyMatrix atariKeys = atari;
        atariKeys.Press(AtariMachine.StartKey).Should().BeTrue();
        atari.Keyboard.ConsoleKeys.Should().HaveFlag(AtariConsoleKeys.Start);
        atariKeys.Release(AtariMachine.StartKey);
        atari.Keyboard.ConsoleKeys.Should().NotHaveFlag(AtariConsoleKeys.Start);
        atariKeys.Press(AtariMachine.BreakKey).Should().BeTrue();
        atari.Keyboard.Break.Should().BeTrue();
        atariKeys.Press(0x41).Should().BeFalse();

        Vic20Machine vic = (Vic20Machine)s_machines["vic20"]();
        IKeyMatrix vicKeys = vic;
        vicKeys.Press(Vic20Machine.RestoreKey).Should().BeTrue();
        vic.Keyboard.Restore.Should().BeTrue();
        vicKeys.Release(Vic20Machine.RestoreKey);
        vic.Keyboard.Restore.Should().BeFalse();
        vicKeys.Press(0x41).Should().BeFalse();

        IKeyMatrix model2Keys = (IKeyMatrix)s_machines["trs80-model2"]();
        model2Keys.Press(Trs80Model2Machine.FirstMatrixKey + Trs80Model2Keyboard.RepeatKey).Should().BeTrue();
        model2Keys.Press(Trs80Model2Machine.FirstMatrixKey + 0x4C).Should().BeTrue("A");
        model2Keys.Press(Trs80Model2Machine.FirstMatrixKey).Should().BeFalse("no key is at position 0");
        model2Keys.Press(0x41).Should().BeFalse("codes below the matrix's are typed");
        model2Keys.Release(Trs80Model2Machine.FirstMatrixKey + 0x4C);

        IKeyMatrix sol20Keys = (IKeyMatrix)s_machines["sol20"]();
        sol20Keys.Press((int)SolKey.A).Should().BeTrue();
        sol20Keys.Press((int)SolKey.Keypad7).Should().BeTrue();
        sol20Keys.Press(0x41).Should().BeFalse();
        sol20Keys.Release((int)SolKey.A);
        sol20Keys.Release((int)SolKey.Keypad7);

        IKeyMatrix sol10Keys = (IKeyMatrix)s_machines["sol10"]();
        sol10Keys.Press((int)SolKey.A).Should().BeTrue();
        sol10Keys.Press((int)SolKey.Keypad7).Should().BeFalse("the Sol-10 has no keypad");
        sol10Keys.Release((int)SolKey.A);
    }

    /// <summary>
    ///  Peeking every port again and again reads the same bytes. With nothing pending on the ports, it does not show
    ///  that a peek would leave a received byte or a status flag alone.
    /// </summary>
    [TestMethod]
    public void PortPeeksAreRepeatable()
    {
        foreach (string id in (string[])["altair", "imsai", "sol20", "sol10", "trs80-model100"])
        {
            IMachine machine = s_machines[id]();
            Run(machine, 10_000);
            IPortInspection ports = (IPortInspection)machine;
            byte[] first = Ports(ports);
            for (int pass = 0; pass < 3; pass++)
            {
                Ports(ports).Should().Equal(first, $"peeking {id}'s ports changes none of them");
            }
        }
    }

    // An IMSAI powers up stopped, until RUN.
    private static ImsaiMachine Imsai()
    {
        ImsaiMachine machine = new(new ImsaiConfiguration());
        machine.FrontPanel.Run();
        return machine;
    }

    private static byte[] Ports(IPortInspection ports) => [.. Enumerable.Range(0, 0x100).Select(port => ports.PeekPort((ushort)port))];

    private static List<string> Video(string id)
    {
        IMemoryInspection memory = (IMemoryInspection)s_machines[id]();
        return [.. Enumerable.Range(0, 0x10000).Select(address => memory.ReadArea((ushort)address))
            .Where(memory.IsVideo).Select(area => area.ToString()).Distinct()];
    }

    private static IEnumerable<ResetKind> Kinds(ResetKind kinds) =>
        new[] { ResetKind.PowerOn, ResetKind.Warm, ResetKind.Alternate }.Where(kind => (kinds & kind) != 0);

    private static void Run(IMachine machine, int cycles)
    {
        for (int cycle = 0; cycle < cycles; cycle++) { machine.StepCycle(); }
    }

    // The NOP of the machine's CPU.
    private static byte Nop(string id) => id switch
    {
        "coco" => 0x12,
        "osi400-6800" => 0x01,
        _ when s_z80s.Contains(id) => 0x00,
        _ => 0xEA
    };

    // A blank PROM, whose reset vector is $0000, where a BRA * holds the 6800, as it has no opcode $00 to run.
    private static Osi400M6800Machine Osi400M6800()
    {
        Osi400M6800Machine machine = new(new Osi400Configuration(), new Osi400Roms(new byte[Osi400Roms.PromSize]));
        machine.Bus.Write(0x0000, 0x20);
        machine.Bus.Write(0x0001, 0xFE);
        return machine;
    }

    private static Apple2Machine Apple2() => new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[16384], new byte[4096]));

    // A blank kernal whose reset and IRQ vectors are $0200.
    private static byte[] C64Kernal()
    {
        byte[] kernal = new byte[0x2000];
        kernal[0x1FFD] = 0x02;
        kernal[0x1FFF] = 0x02;
        return kernal;
    }

    private static BbcRoms Bbc()
    {
        BbcRoms roms = new(new byte[16384], new byte[960]);
        roms.Fit(0, new byte[16384]);
        return roms;
    }
}
