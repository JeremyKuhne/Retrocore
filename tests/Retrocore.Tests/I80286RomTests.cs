// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.I80286;

namespace Retrocore.Tests;

/// <summary>
///  The 80286 core passes test286.asm, a ROM that tests real and protected mode, privilege levels and tasks, and that
///  has passed on a Harris 80C286, whose arithmetic results it comes with.
/// </summary>
/// <remarks>
///  <para>
///   The ROM is GPL, so it lives outside the repository, in the external test cache under its pinned revision, where
///   <c>tools/Fetch-I80286Rom.ps1</c> assembles it; without it the test is inconclusive. It is only run: its source is
///   not to be read for the core.
///  </para>
/// </remarks>
[TestClass]
public class I80286RomTests
{
    /// <summary>
    ///  The pinned test286.asm revision, 1.2.0, which <c>tools/Fetch-I80286Rom.ps1</c> fetches; change both together.
    /// </summary>
    private const string Pin = "a0bfa0264c463494f6ef8b56769c993bd5cbb9e0";

    private const byte Passed = 0xFF;

    /// <summary>
    ///  The ROM reaches its last code, and prints what it printed on the 80C286.
    /// </summary>
    [TestMethod]
    public void RomPasses()
    {
        string root = Path.Join(ExternalTestData.Cache, Pin);
        string rom = Path.Join(root, "test286.bin");
        if (!File.Exists(rom))
        {
            Assert.Inconclusive($"test286.asm's ROM is missing ({rom}). Run tools\\Fetch-I80286Rom.ps1 with PowerShell 7.");
        }

        I80286RomBus bus = new(File.ReadAllBytes(rom));
        I80286Processor<I80286RomBus> cpu = new(bus);
        cpu.Reset();
        int resets = 0;

        // It takes 88 million clocks.
        while (cpu.ClockCount < 200_000_000 && !cpu.IsHalted)
        {
            // The ROM shuts the processor down twice to see what RESET leaves.
            if (cpu.IsShutDown && ++resets <= 2) { cpu.Reset(); }
            if (cpu.IsShutDown) { break; }
            cpu.StepCycle();
        }

        cpu.IsHalted.Should().BeTrue($"the last code was {bus.Code:X2}");
        bus.Code.Should().Be(Passed, "it is the code of the test that failed");
        resets.Should().Be(2);

        // The first character is from a test of the ports, and the file leaves it out.
        string[] lines = bus.Output.ToString()[1..].ReplaceLineEndings("\n").Split('\n');
        string[] expected = File.ReadAllText(Path.Join(root, "test286-EE-reference.txt")).ReplaceLineEndings("\n").Split('\n');
        lines.Length.Should().Be(expected.Length);
        lines.Zip(expected).Where(pair => pair.First != pair.Second).Take(5).Should().BeEmpty();
    }
}
