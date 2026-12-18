// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines;
using Retrocore.Machines.Trs80;
using Retrocore.Machines.Trs80Model100;
using System.Diagnostics;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Host time and display time must not be confused with stopped or double-speed CPU clocks.
/// </summary>
[TestClass]
public sealed class ClockPacingTests
{
    /// <summary>
    ///  Device time survives power transitions without changing CPU-cycle accounting.
    /// </summary>
    /// <param name="variant">The machine.</param>
    [TestMethod]
    [DataRow(Trs80Model100Variant.Model100)]
    [DataRow(Trs80Model100Variant.Tandy102)]
    public void PowerTransitionsKeepDeviceTimeAndCpuCyclesSeparate(Trs80Model100Variant variant)
    {
        DateTime start = new(2026, 11, 28, 12, 0, 0);
        Trs80Model100Machine machine = new(
            new() { StartTime = start }, new(new byte[Trs80Model100Roms.RomSize]), variant);

        Trs80Model100DebugTarget target = new(machine);
        target.HasOwnMachineClock.Should().BeTrue();
        target.RunCycles(100);
        target.MachineTicks.Should().Be(100);
        target.CycleCount.Should().Be(100);
        machine.Bus.Write(0xF000, 0x55);
        machine.Bus.Out(0xB8, 3);
        machine.Bus.Out(0xBA, 0x10);
        ProcessorCycle last = target.LastCycle;
        DebugFrame frame = target.Frame;
        target.RunCycles(Trs80Model100Timing.ClockHertz);
        target.MachineTicks.Should().Be(100UL + (ulong)target.ClockHertz);
        target.CycleCount.Should().Be(100);
        target.LastCycle.Should().Be(last);
        target.Frame.ProgramCounter.Should().Be(frame.ProgramCounter);
        target.Frame.StackPointer.Should().Be(frame.StackPointer);
        for (int index = 0; index < DebugFrame.Capacity; index++) { target.Frame[index].Should().Be(frame[index]); }
        machine.Bus.Clock.Time(2026).Should().Be(start.AddSeconds(1));
        target.IsIdle.Should().BeTrue();
        target.IsInstructionBoundary.Should().BeFalse();
        machine.StepInstruction().Cycles.Should().Be(0);
        target.MachineTicks.Should().Be(100UL + (ulong)target.ClockHertz);

        ulong elapsed = target.MachineTicks;
        machine.PowerOn();
        target.MachineTicks.Should().Be(elapsed);
        target.CycleCount.Should().Be(100);
        machine.Bus.Peek(0xF000).Should().Be(0x55);
        target.RunCycles(100);
        target.MachineTicks.Should().Be(elapsed + 100);
        target.CycleCount.Should().Be(200);
        target.IsIdle.Should().BeFalse();
        machine.Bus.Out(0xB8, 3);
        machine.Bus.Out(0xBA, 0x10);
        for (int cycle = 0; cycle < 100; cycle++) { target.StepCycle(); }

        target.CycleCount.Should().Be(200);
        target.MachineTicks.Should().Be(elapsed + 200);
        machine.Reset();
        target.MachineTicks.Should().Be(elapsed + 200);
        target.StepCycle();
        target.CycleCount.Should().Be(201);
        target.MachineTicks.Should().Be(elapsed + 201);
    }

    /// <summary>
    ///  Powered-off device ticks leave the debug target's instruction state alone, and abandon any instruction the
    ///  power cut off. The CPU's own power-off ends its OUT first, so the case that tells is the host turning the
    ///  power off through the bus right after a fetch.
    /// </summary>
    /// <param name="variant">The machine.</param>
    [TestMethod]
    [DataRow(Trs80Model100Variant.Model100)]
    [DataRow(Trs80Model100Variant.Tandy102)]
    public void PoweredOffTicksDoNotFetchInstructions(Trs80Model100Variant variant)
    {
        Trs80Model100Machine machine = new(
            new(), new(new byte[Trs80Model100Roms.RomSize]), variant);

        Trs80Model100DebugTarget target = new(machine);
        bool fetched = false;
        for (int cycle = 0; cycle < 4 && !fetched; cycle++) { fetched = target.StepCycle(); }

        fetched.Should().BeTrue();
        ulong cycles = target.CycleCount;
        ulong ticks = target.MachineTicks;
        machine.Bus.Out(0xB8, 3);
        machine.Bus.Out(0xBA, 0x10);
        ProcessorCycle last = target.LastCycle;
        DebugFrame frame = target.Frame;
        for (int cycle = 0; cycle < 100; cycle++)
        {
            target.StepCycle().Should().BeFalse();
            target.InInstruction.Should().BeFalse("losing power abandons the instruction in flight");
        }

        target.CycleCount.Should().Be(cycles);
        target.MachineTicks.Should().Be(ticks + 100);
        target.LastCycle.Should().Be(last);
        for (int index = 0; index < DebugFrame.Capacity; index++) { target.Frame[index].Should().Be(frame[index]); }

        machine.PowerOn();
        fetched = false;
        for (int cycle = 0; cycle < 4 && !fetched; cycle++) { fetched = target.StepCycle(); }

        fetched.Should().BeTrue();
        target.CycleCount.Should().BeGreaterThan(cycles);
        target.MachineTicks.Should().Be(ticks + 100 + target.CycleCount - cycles);
    }

    /// <summary>
    ///  The frame budget is in CPU T-states, while the beam always completes 60 frames a second.
    /// </summary>
    /// <param name="variant">The machine.</param>
    /// <param name="fast">The requested CPU speed.</param>
    [TestMethod]
    [DataRow(Trs80Model3Variant.Model3, false)]
    [DataRow(Trs80Model3Variant.Model3, true)]
    [DataRow(Trs80Model3Variant.Model4, false)]
    [DataRow(Trs80Model3Variant.Model4, true)]
    [DataRow(Trs80Model3Variant.Model4P, false)]
    [DataRow(Trs80Model3Variant.Model4P, true)]
    public void FrameBudgetUsesTheSelectedCpuClock(Trs80Model3Variant variant, bool fast)
    {
        Trs80Model3Machine machine = new(
            new() { Variant = variant, RamKilobytes = Trs80Model3Configuration.DefaultRam(variant) },
            new(new byte[variant == Trs80Model3Variant.Model4P ? Trs80Model3Roms.BootSize : Trs80Model3Roms.SystemSize],
                new byte[Trs80Model3Roms.CharacterGeneratorSize]));

        Trs80Model3DebugTarget target = new(machine);
        IVideoSource video = ((IMachine)machine).Video ?? throw new AssertFailedException("No video source.");
        machine.Bus.Out(0xEC, fast ? (byte)0x40 : (byte)0);
        int frameCycles = target.ClockHertz / 60;
        video.CyclesPerFrame.Should().Be(frameCycles);
        target.RunCycles(frameCycles - 1);
        machine.Bus.Video.Frames.Should().Be(0);
        target.StepCycle();
        machine.Bus.Video.Frames.Should().Be(1);
        machine.Bus.Video.CycleInFrame.Should().Be(0);
        target.CycleCount.Should().Be((ulong)frameCycles);
        target.RunCycles(frameCycles * 59);
        machine.Bus.Video.Frames.Should().Be(60);

        // Switching speed at a frame boundary changes the CPU budget, not the frame's duration.
        machine.Bus.Out(0xEC, fast ? (byte)0 : (byte)0x40);
        video.CyclesPerFrame.Should().Be(target.ClockHertz / 60);
        target.RunCycles(target.ClockHertz / 60);
        machine.Bus.Video.Frames.Should().Be(61);
    }

    /// <summary>
    ///  Normal-speed DAP running must not produce seconds of audio in milliseconds after software power-off.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   The bounds are on wall-clock time, so the test runs apart from the parallel tests, which would otherwise
    ///   take the host CPU the run loop needs.
    ///  </para>
    /// </remarks>
    [TestMethod]
    [DoNotParallelize]
    public void PoweredOffDapAudioStaysInRealTime()
    {
        string folder = Path.Join(Path.GetTempPath(), $"retrocore-clock-{Guid.NewGuid():N}");
        Directory.CreateDirectory(folder);
        try
        {
            byte[] rom = new byte[Trs80Model100Roms.RomSize];
            // MVI A,3; OUT $B8; MVI A,$10; OUT $BA; JMP $0008.
            new byte[] { 0x3E, 3, 0xD3, 0xB8, 0x3E, 0x10, 0xD3, 0xBA, 0xC3, 8, 0 }.CopyTo(rom, 0);
            string path = Path.Join(folder, "power.bin");
            File.WriteAllBytes(path, rom);
            using DapTestClient client = new();
            client.Request("initialize", []);
            client.Request("launch", new JsonObject
            {
                ["machine"] = "trs80-model100", ["rom"] = path, ["stopOnEntry"] = true,
                ["speed"] = 1, ["sound"] = "speaker", ["fastCassette"] = false
            });

            client.Request("configurationDone", []);
            client.Event("stopped");
            long start = Stopwatch.GetTimestamp();
            client.Request("continue", new JsonObject { ["threadId"] = 1 });
            int samples = 0;
            int rate = 0;
            for (int frame = 0; frame < 5; frame++)
            {
                JsonObject audio = client.Event("retro/audio");
                rate = audio.Int("rate") ?? throw new AssertFailedException("No audio rate.");
                audio.String("source").Should().Be("main");
                string pcm = audio.String("samples") ?? throw new AssertFailedException("No audio samples.");
                samples += Convert.FromBase64String(pcm).Length / 2;
            }

            double elapsed = Stopwatch.GetElapsedTime(start).TotalSeconds;
            Console.WriteLine($"Off DAP: {samples} samples at {rate} Hz in {elapsed:F3} seconds ({(double)samples / rate / elapsed:F3}x).");
            samples.Should().BeLessThan((int)((elapsed + 0.1) * rate),
                "the powered-off clock and audio must advance at normal speed, not unrestricted host throughput");

            samples.Should().BeGreaterThan((int)(elapsed * rate / 8),
                "the powered-off DAP path must carry a sustained sample stream, not just occasional audio samples");

            client.Request("pause", new JsonObject { ["threadId"] = 1 });
            client.Event("stopped");
            JsonObject display = client.Request("retro/display", []);
            display.Bool("poweredOff").Should().BeTrue();
            ulong cycles = display["cycles"]?.GetValue<ulong>() ?? throw new AssertFailedException("No CPU cycles.");
            cycles.Should().BeLessThan(100UL, "debugger cycles still count only the powered CPU");
        }
        finally
        {
            Directory.Delete(folder, recursive: true);
        }
    }
}
