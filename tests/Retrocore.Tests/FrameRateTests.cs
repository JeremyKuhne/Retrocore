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
using Retrocore.Machines.Chips;
using Retrocore.Machines.Coco;
using Retrocore.Machines.Commodore;
using Retrocore.Machines.Commodore.C64;
using Retrocore.Machines.Commodore.Vic20;
using Retrocore.Machines.Imsai;
using Retrocore.Machines.Kaypro;
using Retrocore.Machines.Osi;
using Retrocore.Machines.Sol;
using Retrocore.Machines.Trs80;
using Case = (Retrocore.Machines.IMachine Machine, double FieldsPerSecond, System.Func<ulong> Fields, System.Action? Halfway);

namespace Retrocore.Tests;

/// <summary>
///  Each machine with a scanned display draws about 60 fields a second of its own time on NTSC, and 50 on PAL: time
///  measured by <see cref="IMachineClock"/>, the clock hosts pace by, and fields counted by the video itself (but for
///  the Apple II's, whose beam is its bus's cycles).
/// </summary>
/// <remarks>
///  <para>
///   A host that paced a machine by a clock other than the one its video runs on would show the wrong number of
///   fields a second, as the Atari did when ANTIC's DMA was left out of its clock and the Color Computer did at double
///   speed. The machines are built with blank ROMs and set up by the test, so no firmware is needed; the Model 100's
///   LCD keeps its image without scanning, so it has no fields to count.
///  </para>
/// </remarks>
[TestClass]
public class FrameRateTests
{
    // The emulated seconds each case runs.
    private const int Seconds = 2;

    /// <summary>
    ///  Every case, by name.
    /// </summary>
    public static IEnumerable<object[]> Cases => s_cases.Keys.Select(name => new object[] { name });

    // Each case's machine, the fields a second its standard draws, how to count the fields its video has drawn, and
    // what, if anything, to change halfway through the run.
    private static readonly Dictionary<string, Func<Case>> s_cases = new()
    {
        ["altair"] = () =>
        {
            AltairMachine machine = new(new AltairConfiguration());
            return (machine, (double)AltairTiming.ClockHertz / AltairTiming.CyclesPerFrame, () => machine.Terminal.Frames, null);
        },
        ["imsai"] = () =>
        {
            ImsaiMachine machine = new(new ImsaiConfiguration());
            return (machine, (double)ImsaiTiming.ClockHertz / ImsaiTiming.CyclesPerFrame, () => machine.Terminal.Frames, null);
        },
        ["osi400"] = () =>
        {
            Osi400M6502Machine machine = new(new Osi400Configuration(), new Osi400Roms(new byte[Osi400Roms.PromSize]));
            return (machine, (double)Osi400Timing.ClockHertz / Osi400Timing.CyclesPerFrame, () => machine.Terminal.Frames, null);
        },
        ["apple1"] = () =>
        {
            Apple1Machine machine = new(
                new Apple1Configuration(),
                new Apple1Roms(new byte[Apple1Roms.MonitorSize], new byte[Apple1Roms.CharacterGeneratorSize], new byte[Apple1Roms.CassetteSize]));

            return (machine, (double)Apple1Timing.ClockHertz / Apple1Timing.CyclesPerFrame, () => machine.Terminal.Frames, null);
        },
        ["apple2"] = () =>
        {
            // The Apple II's video keeps no count of its own: its beam is the bus's cycles, a field every 17,030, so
            // this case checks only that the clock's rate gives about 60 of them a second.
            Apple2Machine machine = new(Apple2Model.IIeEnhanced, new Apple2Roms(new byte[16384], new byte[4096]));
            return (machine, 1_020_484.0 / Apple2Video.CyclesPerFrame, () => machine.Bus.CycleCount / Apple2Video.CyclesPerFrame, null);
        },
        ["apple3-slow"] = () => Apple3(fast: false),
        ["apple3-fast"] = () => Apple3(fast: true),
        ["atari800-ntsc"] = () => Atari(AtariVideoStandard.Ntsc, dma: false),
        ["atari800-ntsc-dma"] = () => Atari(AtariVideoStandard.Ntsc, dma: true),
        ["atari800-pal"] = () => Atari(AtariVideoStandard.Pal, dma: false),
        ["atari800-pal-dma"] = () => Atari(AtariVideoStandard.Pal, dma: true),
        ["bbc"] = () =>
        {
            BbcRoms roms = new(new byte[16384], new byte[960]);
            roms.Fit(0, new byte[16384]);
            BbcMachine machine = new(roms);

            // MODE 4's registers with interlace sync off (R8 = 0), at the 1 MHz character clock: 64 characters of 1 µs
            // a line, 39 rows of 8 lines, 312 lines.
            Crtc6845 crtc = machine.Video.Crtc;
            byte[] registers = [63, 40, 49, 0x24, 38, 0, 32, 34, 0, 7];
            for (int register = 0; register < registers.Length; register++)
            {
                crtc.Write(0, (byte)register);
                crtc.Write(1, registers[register]);
            }

            return (machine, 1_000_000.0 / (64 * 312), () => (ulong)crtc.Fields, null);
        },
        ["c64-ntsc"] = () => C64(VicIIModel.Mos6567R8),
        ["c64-ntsc-old"] = () => C64(VicIIModel.Mos6567R56A),
        ["c64-pal"] = () => C64(VicIIModel.Mos6569),
        ["coco1-slow"] = () => Coco(CocoModel.Coco1, fast: false, mixed: false),
        ["coco1-fast"] = () => Coco(CocoModel.Coco1, fast: true, mixed: false),
        ["coco1-mixed"] = () => Coco(CocoModel.Coco1, fast: false, mixed: true),
        ["coco2-slow"] = () => Coco(CocoModel.Coco2, fast: false, mixed: false),
        ["coco2-fast"] = () => Coco(CocoModel.Coco2, fast: true, mixed: false),
        ["coco2-mixed"] = () => Coco(CocoModel.Coco2, fast: false, mixed: true),
        ["coco3-slow"] = () => Coco(CocoModel.Coco3, fast: false, mixed: false),
        ["coco3-fast"] = () => Coco(CocoModel.Coco3, fast: true, mixed: false),
        ["coco3-mixed"] = () => Coco(CocoModel.Coco3, fast: false, mixed: true),
        ["kaypro2"] = () =>
        {
            KayproMachine machine = new(new KayproRoms(new byte[KayproRoms.MonitorSize], new byte[KayproRoms.CharacterGeneratorSize]));
            return (machine, (double)KayproTiming.ClockHertz / KayproTiming.CyclesPerFrame, () => machine.Bus.Video.Frames, null);
        },
        ["pet"] = () =>
        {
            PetMachine machine = new(new PetRoms(new byte[0x7000], new byte[0x800]));
            return (machine, (double)PetTiming.CpuHertz / PetTiming.CyclesPerFrame, () => machine.Video.Frames, null);
        },
        ["sol"] = () =>
        {
            SolMachine machine = new(
                new SolConfiguration(),
                new SolRoms { Personality = new byte[SolRoms.MaximumPersonalitySize] });

            return (
                machine,
                SolTiming.CrystalRate.Hertz / SolTiming.DotsPerFrame,
                () => machine.Display.Frames,
                null);
        },
        ["trs80-model1"] = () =>
        {
            Trs80Machine machine = new(new Trs80Configuration(), new Trs80Roms(new byte[0x3000], new byte[Trs80Roms.CharacterGeneratorSize]));
            return (machine, (double)Trs80Timing.ClockHertz / Trs80Timing.CyclesPerFrame, () => machine.Bus.Video.Frames, null);
        },
        ["trs80-model2"] = () =>
        {
            Trs80Model2Machine machine = new(
                new Trs80Model2Configuration(),
                new Trs80Model2Roms(new byte[Trs80Model2Roms.BootSize], new byte[Trs80Model2Roms.CharacterGeneratorSize]));

            return (machine, (double)Trs80Model2Timing.ClockHertz / Trs80Model2Timing.CyclesPerFrame, () => machine.Bus.Video.Frames, null);
        },
        ["trs80-model3"] = () => Model3(Trs80Model3Variant.Model3, fast: false),
        ["trs80-model4-slow"] = () => Model3(Trs80Model3Variant.Model4, fast: false),
        ["trs80-model4-fast"] = () => Model3(Trs80Model3Variant.Model4, fast: true),
        ["vic20-ntsc"] = () => Vic20(VicVideoStandard.Ntsc),
        ["vic20-pal"] = () => Vic20(VicVideoStandard.Pal)
    };

    /// <summary>
    ///  A number of seconds of the machine's clock holds the fields its video's timing gives, to a field either way for
    ///  where the run starts and ends in a field, and a hundredth more for the few ticks the last step can run past
    ///  the end; that rate is within 2% of 60 or 50.
    /// </summary>
    /// <param name="name">The case.</param>
    [TestMethod]
    [DynamicData(nameof(Cases))]
    public void MachineSecondsHoldTheirFields(string name)
    {
        Case run = s_cases[name]();
        IMachineClock clock = (IMachineClock)run.Machine;
        ulong ticks = (ulong)Math.Round(Seconds * clock.TicksPerSecond.Hertz);
        ulong start = clock.Ticks;
        ulong fields = run.Fields();
        bool switched = false;
        while (clock.Ticks - start < ticks)
        {
            if (!switched && run.Halfway is { } halfway && clock.Ticks - start >= ticks / 2)
            {
                halfway();
                switched = true;
            }

            run.Machine.StepCycle();
        }

        double standard = run.FieldsPerSecond > 55 ? 60 : 50;
        run.FieldsPerSecond.Should().BeApproximately(standard, standard * 0.02, "the machine's video runs at its standard's rate");
        double expected = Seconds * run.FieldsPerSecond;
        double counted = run.Fields() - fields;
        counted.Should().BeInRange(
            expected - 1.01,
            expected + 1.01,
            $"{Seconds} s of the machine's clock, {ticks} ticks, should draw {expected:0.00} fields");
    }

    private static Case Apple3(bool fast)
    {
        Apple3Machine machine = new(new Apple3Roms(new byte[0x1000], new byte[256]));

        // The environment register is VIA 0's port A, once its direction register drives it: bit 7 slows the CPU to
        // 1 MHz; clear, it runs at 2 MHz, dropping to 1 MHz while the beam draws the visible part of a line.
        machine.Bus.Write(0xFFD3, 0xFF);
        machine.Bus.Write(0xFFDF, fast ? (byte)0x77 : (byte)0xF7);
        machine.Bus.IsSlow.Should().Be(!fast);
        // A field is 262 lines of 912 dots of the 14.318 MHz crystal.
        return (machine, 14_318_181.8 / (912 * 262), () => (ulong)machine.Video.Frames, null);
    }

    private static Case Atari(AtariVideoStandard standard, bool dma)
    {
        AtariMachine machine = new(new AtariRoms(new byte[AtariRoms.Size]), standard: standard);
        if (dma)
        {
            // A Graphics 0 screen of 24 text lines from $4000, with players and missiles at double-line resolution: on
            // its lines ANTIC takes about half the cycles from the CPU.
            ushort address = 0x3000;
            foreach (byte value in (byte[])[0x70, 0x70, 0x70, 0x42, 0x00, 0x40]) { machine.Bus.Poke(address++, value); }
            for (int i = 1; i < 24; i++) { machine.Bus.Poke(address++, 0x02); }
            foreach (byte value in (byte[])[0x41, 0x00, 0x30]) { machine.Bus.Poke(address++, value); }
            machine.Bus.Write(0xD402, 0x00);
            machine.Bus.Write(0xD403, 0x30);
            machine.Bus.Write(0xD407, 0x50);
            machine.Bus.Write(0xD400, 0x2E);
        }

        double rate = (double)AtariTiming.CpuHertz(standard) / AtariTiming.CyclesPerFrame(standard);
        return (machine, rate, () => machine.Frames, null);
    }

    private static Case C64(VicIIModel model)
    {
        // A blank kernal whose reset and IRQ vectors are $0200, as $0000 is the processor port.
        byte[] kernal = new byte[0x2000];
        kernal[0x1FFD] = 0x02;
        kernal[0x1FFF] = 0x02;
        C64Machine machine = new(new C64Roms(new byte[0x2000], kernal, new byte[0x1000]), model);
        return (machine, machine.Vic.CpuHertz / machine.Vic.CyclesPerFrame, () => machine.Vic.Frames, null);
    }

    private static Case Coco(CocoModel model, bool fast, bool mixed)
    {
        CocoConfiguration configuration = new() { Model = model, RamKilobytes = model == CocoModel.Coco3 ? 128 : 64 };
        CocoRoms roms = model == CocoModel.Coco3
            ? CocoRoms.ForCoco3(new byte[0x8000])
            : CocoRoms.ForCoco12(new byte[CocoRoms.BasicSize], new byte[CocoRoms.BasicSize]);

        CocoMachine machine = new(configuration, roms);

        // The SAM's R1 runs every cycle at the fast rate; the mixed run switches to it halfway.
        Action speedUp = () => machine.Bus.Sam.Write(0xFFD9);
        if (fast) { speedUp(); }

        Func<ulong> fields = model == CocoModel.Coco3
            ? () => (ulong)machine.Bus.RequireCoco3Video().Fields
            : () => (ulong)machine.Bus.RequireVideo().Fields;

        // A field is 262 lines of 114 time units on the VDG and 263 on the GIME, two units to a slow cycle, at either
        // speed.
        int frame = model == CocoModel.Coco3 ? CocoTiming.Coco3CyclesPerFrame : CocoTiming.CyclesPerFrame;
        return (machine, CocoTiming.ClockHertz / frame, fields, mixed ? speedUp : null);
    }

    private static Case Model3(Trs80Model3Variant variant, bool fast)
    {
        int ram = Trs80Model3Configuration.DefaultRam(variant);
        Trs80Model3Roms roms = new(new byte[Trs80Model3Roms.SystemSize], new byte[Trs80Model3Roms.CharacterGeneratorSize]);
        Trs80Model3Machine machine = new(new Trs80Model3Configuration { Variant = variant, RamKilobytes = ram }, roms);

        // The options port's bit 6 runs the Model 4's CPU at 4 MHz.
        if (fast) { machine.Bus.Out(0xEC, 0x40); }
        // At 4 MHz a field takes twice the cycles, so the rate is the same at either speed.
        double rate = (double)Trs80Model3Timing.ClockHertz / Trs80Model3Timing.CyclesPerFrame;
        return (machine, rate, () => machine.Bus.Video.Frames, null);
    }

    private static Case Vic20(VicVideoStandard standard)
    {
        Vic20Machine machine = new(new Vic20Roms(new byte[0x2000], new byte[0x2000], new byte[0x1000]), standard);
        return (machine, machine.Vic.CpuHertz / machine.Vic.CyclesPerFrame, () => machine.Vic.Frames, null);
    }

}
