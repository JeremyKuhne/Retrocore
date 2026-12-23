// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Security.Cryptography;
using System.Text.Json.Nodes;
using Retrocore.Assembler;
using Retrocore.Hosting;
using Retrocore.Machines.AtariST;

namespace Retrocore.Tests;

/// <summary>
///  The SDK's source of the first Atari STs' boot ROM, <c>BootRom.asm</c>, assembles to the ROM, and an ST runs it
///  without any dump.
/// </summary>
[TestClass]
public sealed class StBootRomSourceTests
{
    // MAME's tos099.bin of the st set.
    private const string BootRomHash = "09BE1E26EF8B62A12680947FE3EA442A5EFDBFC202ADD60C7839277EF385AA73";

    // The second of the picture's two screens, which is shown once the background is drawn.
    private const int Screen = 0x1_8000;

    /// <summary>
    ///  The source assembles to 16K at $FC0000.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheRom()
    {
        string path = StSdkModules.SourcePath(directory: null, StSdkModules.BootRomSource);
        AssemblyResult result = StSdkModules.AssembleBootRom(path);
        result.Sections[0].Origin.Should().Be(StSdkModules.BootRomOrigin);
        Convert.ToHexString(SHA256.HashData(result.Sections[0].Bytes.Span)).Should().Be(BootRomHash);
    }

    /// <summary>
    ///  With the dump present, the source is byte for byte the boot ROM.
    /// </summary>
    [TestMethod]
    public void SourceMatchesTheDump() =>
        StSdkModules.BuildBootRom(directory: null).Should().Equal(StRoms.LoadOrSkip("st/tos099.bin"));

    /// <summary>
    ///  With <c>roms</c> <c>sdk</c> an ST starts with the build, shows its picture, and tries the disk in drive A.
    /// </summary>
    [TestMethod]
    public void StartsWithoutDumps()
    {
        StDebugTarget target = StDebugTarget.Launch(Arguments());
        target.Hardware().Single(row => row.Id == "rom").Value.Should().Be("The first 520STs' boot ROM");
        StMachine machine = target.Machine;
        machine.Drives[0].Insert(StBoard.Disk(StBoard.FormattedImage()), "Test", "ST");
        machine.RunTo(4 * StMachine.ClocksPerSecond);
        machine.Bus.MemoryController.VideoBase.Should().Be(Screen);
        machine.Bus.MemoryController.Ram.Slice(Screen, 32_000).ToArray().Distinct().Count().Should().BeGreaterThan(20);
        machine.Bus.FloppyController.LastCommand.Should().NotBe(0);
        machine.Processor.IsHalted.Should().BeFalse();
    }

    /// <summary>
    ///  Once the picture is up, a disk whose boot sector's words add up to $1234 is started, as TOS's own was.
    /// </summary>
    [TestMethod]
    public void StartsADisksBootSector()
    {
        byte[] image = StBoard.FormattedImage();

        // move.w #$600D,$600.w; bra.s to itself, after the branch over the disk's parameters that a boot sector starts
        // with.
        image[0] = 0x60;
        image[1] = 0x1C;
        byte[] program = [0x31, 0xFC, 0x60, 0x0D, 0x06, 0x00, 0x60, 0xFE];
        program.CopyTo(image, 0x1E);
        int sum = 0;
        for (int i = 0; i < 510; i += 2) { sum += (image[i] << 8) | image[i + 1]; }
        int last = (0x1234 - sum) & 0xFFFF;
        image[510] = (byte)(last >> 8);
        image[511] = (byte)last;

        StMachine machine = StDebugTarget.Launch(Arguments()).Machine;
        machine.Drives[0].Insert(StBoard.Disk(image), "Test", "ST");
        machine.RunTo(4 * StMachine.ClocksPerSecond);
        machine.Bus.MemoryController.Ram.Slice(0x600, 2).ToArray().Should().Equal(0x60, 0x0D);
    }

    /// <summary>
    ///  The debugger shows the ROM's source, with the system variables' names, on the call stack where the 68000 starts.
    /// </summary>
    [TestMethod]
    public void TheDebuggerShowsTheSource()
    {
        using DapTestClient client = new();
        client.Request("initialize", []);
        JsonObject launch = Arguments();
        launch["machine"] = "atarist";
        launch["stopOnEntry"] = true;
        client.Request("launch", launch);
        client.Request("configurationDone", []);
        client.Event("stopped");
        JsonNode? frame = client.Request("stackTrace", new() { ["threadId"] = 1 })["stackFrames"]?[0];
        frame.String("name").Should().Contain("Start");
        Path.GetFileName(frame?["source"].String("path")).Should().Be("BootRom.Start.asm");
        client.Request("evaluate", new() { ["expression"] = "_frclock", ["context"] = "watch" })
            .String("result").Should().StartWith("$");
    }

    /// <summary>
    ///  The boot ROM has no GEMDOS to start a program with, and only the ST has it.
    /// </summary>
    [TestMethod]
    public void WhatTheBootRomCantDoIsRefused()
    {
        string program = Path.GetTempFileName();
        try
        {
            // A GEMDOS program without contents, which is its magic number and a header of zeros.
            byte[] header = new byte[28];
            header[0] = 0x60;
            header[1] = 0x1A;
            File.WriteAllBytes(program, header);
            Refuses("boot", "executable", program, "The boot ROM can't start a program by itself*");
            Refuses("boot", "model", "megast", "The Atari Mega ST's tos must be one of 1.02, 1.04, not boot.");
            Refuses(tos: null, "executable", program, "The Atari ST needs TOS's ROM, which the SDK can't build*");
            Refuses(tos: null, "model", "megast", "The Atari Mega ST needs TOS's ROM, which the SDK can't build*");
            Refuses("1.04", "sound", "off", "The Atari ST needs TOS's ROM, which the SDK can't build*");
        }
        finally
        {
            File.Delete(program);
        }

        static void Refuses(string? tos, string option, string value, string message)
        {
            JsonObject args = Arguments();
            if (tos is not null) { args["tos"] = tos; }
            args[option] = value;
            ((Action)(() => StDebugTarget.Launch(args))).Should().Throw<ArgumentException>().WithMessage(message);
        }
    }

    private static JsonObject Arguments() => new()
    {
        ["roms"] = "sdk",
        ["sound"] = "off",
        ["controllers"] = false
    };
}
