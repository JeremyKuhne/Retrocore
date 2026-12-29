// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.JupiterAce;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  The Jupiter Ace's saved memory, its <c>.ace</c> files.
/// </summary>
[TestClass]
public class JupiterAceSnapshotTests
{
    /// <summary>
    ///  A file has the memory, in runs or byte by byte, the registers and the size of the RAM.
    /// </summary>
    /// <param name="end">The RAM's end, as the file has it.</param>
    /// <param name="pack">The RAM pack that it means.</param>
    [TestMethod]
    [DataRow(0x4000, 0)]
    [DataRow(0x8000, 16)]
    [DataRow(0xC000, 32)]
    [DataRow(0x0000, 48)]
    public void FilesAreRead(int end, int pack)
    {
        JupiterAceSnapshot snapshot = JupiterAceSnapshot.Read(Snapshot(0x6000, (ushort)end));
        snapshot.PackKilobytes.Should().Be(pack);
        snapshot.Registers.AF.Should().Be(0x1234);
        snapshot.Registers.SP.Should().Be(0x3FF0);
        snapshot.Registers.PC.Should().Be(0x3E00);
        snapshot.Registers.InterruptMode.Should().Be(1);
        snapshot.Registers.Iff1.Should().BeTrue();
        snapshot.Registers.Iff2.Should().BeFalse();
    }

    /// <summary>
    ///  A file that ends early, or whose memory has another size, is refused.
    /// </summary>
    [TestMethod]
    public void DamagedFilesAreRefused()
    {
        byte[] file = Snapshot(0x2000, 0x4000);
        byte[][] all =
        [
            [], [0xED], [0xED, 5], [0xED, 0], file[..^1], file[..^2], Snapshot(0x3000, 0x4000), Snapshot(0x6100, 0x8000)
        ];

        foreach (byte[] damaged in all)
        {
            Action read = () => JupiterAceSnapshot.Read(damaged);
            read.Should().Throw<InvalidDataException>().WithMessage("The file isn't a Jupiter Ace's saved memory*");
        }
    }

    /// <summary>
    ///  A launch goes on from the file, with the RAM pack that it needs, and refuses less.
    /// </summary>
    /// <param name="size">The memory that the file has.</param>
    /// <param name="end">The RAM's end.</param>
    /// <param name="kilobytes">The RAM that the launch gives it.</param>
    [TestMethod]
    [DataRow(0x2000, 0x4000, 19)]
    [DataRow(0x6000, 0x8000, 19)]
    [DataRow(0x6000, 0x0000, 51)]
    public void LaunchesGoOn(int size, int end, int kilobytes)
    {
        string path = Path.Join(Path.GetTempPath(), $"retrocore-{Guid.NewGuid():N}.ace");
        File.WriteAllBytes(path, Snapshot(size, (ushort)end));
        try
        {
            using JupiterAceDebugTarget target = JupiterAceDebugTargetTests.LaunchWith(new() { ["executable"] = path });
            target.Machine.Bus.RamPack.Length.Should().Be((kilobytes - 3) * 1024);
            target.Hardware().Single(row => row.Id == "snapshot").Value.Should().Be(Path.GetFileName(path));
            target.ProgramCounter.Should().Be(0x3E00);
            JupiterAceDebugTargetTests.Text(target).Should().Be("SAVED");

            // Its program writes the byte at $3F00.
            target.Boot(0.01);
            target.Peek(0x3F00).Should().Be(0x2A);

            if (end == 0x4000) { return; }
            JsonObject small = new() { ["executable"] = path, ["ramKilobytes"] = 3 };
            Action launch = () => JupiterAceDebugTargetTests.LaunchWith(small);
            launch.Should().Throw<ArgumentException>().WithMessage($"The snapshot needs {kilobytes} KB*");
        }
        finally
        {
            File.Delete(path);
        }
    }

    /// <summary>
    ///  A key typed as the machine goes on comes within a few frames, not after a wait for the ROM to start.
    /// </summary>
    [TestMethod]
    public void KeysComeAtOnce()
    {
        JupiterAceMachine machine = new(new(new byte[JupiterAceRoms.Size]), 16);
        machine.Load(JupiterAceSnapshot.Read(Snapshot(0x2000, 0x4000)));
        machine.Bus.Typing.Type('A').Should().BeTrue();
        machine.Run(5 * JupiterAceVideo.FrameCycles);
        (machine.Bus.In(0xFDFE) & 0x1F).Should().Be(0x1E);
    }

    // A file whose program, at $3E00, writes $2A at $3F00 and loops, and whose screen says SAVED.
    private static byte[] Snapshot(int size, ushort end)
    {
        byte[] memory = new byte[size];
        Word(0x80, end);
        int offset = 0x100;
        foreach (int register in (ReadOnlySpan<int>)[0x1234, 1, 2, 3, 4, 5, 0x3FF0, 0x3E00, 6, 7, 8, 9, 1, 1, 0, 0x3F, 0x55])
        {
            Word(offset, (ushort)register);
            offset += 4;
        }

        memory.AsSpan(0x400, 0x300).Fill((byte)' ');
        "SAVED"u8.CopyTo(memory.AsSpan(0x400));
        ReadOnlySpan<byte> program = [0x3E, 0x2A, 0x32, 0x00, 0x3F, 0x18, 0xFE];
        program.CopyTo(memory.AsSpan(0x1E00));

        List<byte> file = [];
        for (int i = 0; i < memory.Length;)
        {
            int run = 1;
            while (run < 255 && i + run < memory.Length && memory[i + run] == memory[i]) { run++; }
            if (run > 3 || memory[i] == 0xED)
            {
                file.AddRange([0xED, (byte)run, memory[i]]);
                i += run;
            }
            else
            {
                file.Add(memory[i++]);
            }
        }

        return [.. file, 0xED, 0];

        void Word(int at, ushort value) => (memory[at], memory[at + 1]) = ((byte)value, (byte)(value >> 8));
    }
}
