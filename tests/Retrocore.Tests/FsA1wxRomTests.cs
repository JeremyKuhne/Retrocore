// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text;
using Retrocore.Machines.Chips;
using Retrocore.Machines.Msx;
using Retrocore.Media.Fat;
using Retrocore.Media.Floppy;

namespace Retrocore.Tests;

/// <summary>
///  The FS-A1WX's own ROMs on the model: MSX BASIC 3.0, its Japanese keyboard, its disk drive and MSX-MUSIC.
/// </summary>
[TestClass]
public class FsA1wxRomTests
{
    /// <summary>
    ///  With no disk BASIC comes to its prompt, and every character typed there shows as itself.
    /// </summary>
    [TestMethod]
    public void BasicTakesTheKeyboard()
    {
        (MsxMachine machine, _) = Basic();
        string letters = " !\"#$%&'()*+,-./0123456789:;<=>?@";
        string others = "[\\]^_`abcdefghijklmnopqrstuvwxyz{|}~";
        Type(machine, $"cls\r'{letters}\r'{others}\r");
        string screen = Screen(machine).Replace("\n", "");
        screen.Should().Contain(letters).And.Contain(others);
    }

    /// <summary>
    ///  The kana key makes the keys type the kana on them, where a JIS keyboard has them, and with SHIFT makes letters
    ///  spell kana.
    /// </summary>
    [TestMethod]
    public void BasicTakesKana()
    {
        (MsxMachine machine, _) = Basic();
        MsxTyping typing = machine.Bus.Typing;
        Type(machine, "cls\r'");
        typing.Type(MsxTyping.KanaKey).Should().BeTrue();
        Type(machine, "asdf");
        typing.Type(MsxTyping.KanaKey).Should().BeTrue();
        Type(machine, "/");
        typing.Type(MsxTyping.RomanKanaKey).Should().BeTrue();
        Type(machine, "kasikyonn");
        typing.Type(MsxTyping.RomanKanaKey).Should().BeTrue();
        Type(machine, "/");

        // ちとしは, then かしきょん, whose ょ is a small one, in the MSX's character codes.
        ReadOnlySpan<byte> expected = [0x27, 0xE1, 0xE4, 0x9C, 0xEA, 0x2F, 0x96, 0x9C, 0x97, 0x8E, 0xFD, 0x2F];
        MsxMameTraces.VideoMemory(machine.Bus)[..0x4000].IndexOf(expected).Should().BeGreaterThanOrEqualTo(0);
    }

    /// <summary>
    ///  The word processor, first of the built-in programs, turns にほんご, spelled in letters, into 日本語, and back into
    ///  kana with 取消; 実行 takes it into the text.
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   It starts with its battery RAM never used. If that were all zeros, the program would take it for a list of learned
    ///   words and search it forever.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void WordProcessorWritesKanji()
    {
        (MsxRoms roms, MsxTc8566DiskInterface disks) = MsxMameTraces.LoadWxOrSkip();
        MsxMachine machine = MsxMachine.CreateFsA1wx(roms, disks);
        (machine.Bus.PanasonicPorts ?? throw new AssertFailedException()).ProgramSwitch = true;
        machine.Run(16UL * MsxTiming.ClockHertz);
        Type(machine, "1", seconds: 8);
        byte[] kana = Picture(machine, "nihonngo");
        HasKanji(machine).Should().BeFalse();
        Picture(machine, " ").Should().NotEqual(kana);
        HasKanji(machine).Should().BeTrue();
        machine.Bus.Typing.Type(MsxTyping.CancelKey).Should().BeTrue();
        Picture(machine, "").Should().Equal(kana);
        Type(machine, " ", seconds: 2);
        machine.Bus.Typing.Type(MsxTyping.ExecuteKey).Should().BeTrue();
        byte[] text = Picture(machine, "");
        text.Should().NotEqual(kana);
        machine.Bus.Typing.Type(MsxTyping.CancelKey).Should().BeTrue();
        Picture(machine, "").Should().Equal(text, "it is in the text, where Cancel leaves it");

        // Shift JIS's 日本語, wherever the program has it.
        static bool HasKanji(MsxMachine machine) =>
            machine.Bus.Ram.IndexOf((ReadOnlySpan<byte>)[0x93, 0xFA, 0x96, 0x7B, 0x8C, 0xEA]) >= 0;

        static byte[] Picture(MsxMachine machine, string keys)
        {
            Type(machine, keys, seconds: 2);
            V9938 video = machine.Bus.V9938 ?? throw new AssertFailedException();
            byte[] pixels = new byte[video.Width * video.Height * 4];
            video.Render(pixels, scanned: true);
            return pixels;
        }
    }

    /// <summary>
    ///  Disk BASIC formats a blank disk on both sides and saves a program there, and what it wrote reads as a volume;
    ///  without a disk it says that the drive isn't ready.
    /// </summary>
    [TestMethod]
    public void BasicFormatsAndSaves()
    {
        (MsxMachine machine, MsxTc8566DiskInterface disks) = Basic();
        Type(machine, "files\r", seconds: 20);
        Screen(machine).Should().Contain("Disk offline");
        FloppyDisk disk = new();
        disks.Chip.Insert(0, disk);
        Type(machine, "call format\r", seconds: 2);
        Screen(machine).Should().Contain("Drive name? (A,B)", "one drive is both");
        Type(machine, "a", seconds: 2);
        Type(machine, "2", seconds: 2);
        Screen(machine).Should().Contain("Strike a key when ready");
        // The ROM formats each side of a cylinder twice.
        Type(machine, "\r", seconds: 150);
        Screen(machine).Should().Contain("Format complete\nOk");
        Type(machine, "10 print 6*7\rsave\"answer.bas\"\r", seconds: 5);
        Type(machine, "new\rload\"answer.bas\",r\r", seconds: 5);
        Screen(machine).Should().Contain("\n42\nOk");
        byte[] image = StDiskFormat.Encode(disk).Bytes;
        image.Should().HaveCount(720 * 1024);
        FatVolume volume = FatVolume.Read(image, FatMedium.Floppy) ?? throw new AssertFailedException();
        volume.List().Should().ContainSingle();
        volume.Problems.Should().BeEmpty();
    }

    /// <summary>
    ///  BASIC's MSX-MUSIC statements play a note on the YM2413.
    /// </summary>
    [TestMethod]
    public void BasicPlaysMusic()
    {
        (MsxMachine machine, _) = Basic();
        Type(machine, "call music\rplay #2,\"o4l1c\"\r", seconds: 0);
        PeakAudioSink sink = new();
        machine.Bus.Audio.Sink = sink;
        float peak = 0;
        for (int step = 0; step < 100; step++)
        {
            machine.Run(MsxTiming.ClockHertz / 100);
            peak = Math.Max(peak, Math.Abs(machine.Bus.Audio.Music?.Output ?? 0));
        }

        peak.Should().BeGreaterThan(0.02f);
        Screen(machine).Should().NotContain("error");
    }

    private static (MsxMachine Machine, MsxTc8566DiskInterface Disks) Basic()
    {
        (MsxRoms roms, MsxTc8566DiskInterface disks) = MsxMameTraces.LoadWxOrSkip();
        MsxMachine machine = MsxMachine.CreateFsA1wx(roms, disks);
        machine.Run(20UL * MsxTiming.ClockHertz);
        Screen(machine).Should().Contain("MSX BASIC version 3.0").And.Contain("Disk BASIC version 1.0\nOk");
        return (machine, disks);
    }

    // Types on the keyboard, then runs on.
    private static void Type(MsxMachine machine, string text, double seconds = 1)
    {
        foreach (char character in text) { machine.Bus.Typing.Type(character).Should().BeTrue(); }
        while (machine.Bus.Typing.IsActive) { machine.Run(10_000); }
        machine.Run((ulong)(seconds * MsxTiming.ClockHertz));
    }

    // SCREEN 1's lines, whose names are at $1800.
    private static string Screen(MsxMachine machine)
    {
        string[] lines = new string[24];
        for (int row = 0; row < lines.Length; row++)
        {
            ReadOnlySpan<byte> line = MsxMameTraces.VideoMemory(machine.Bus).Slice(0x1800 + (row * 32), 32);
            lines[row] = Encoding.Latin1.GetString(line).Trim();
        }

        return string.Join('\n', lines);
    }
}
