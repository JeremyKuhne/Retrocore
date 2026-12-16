// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Chips;
using Retrocore.Machines.Coleco;

namespace Retrocore.Tests;

/// <summary>
///  SmartBASIC saves a program to its data pack and loads it back.
/// </summary>
[TestClass]
public sealed class AdamDataPackSaveTests
{
    /// <summary>
    ///  A program SmartBASIC saves goes on the tape, through the image and onto a new pack, and loads back from it
    ///  to run.
    /// </summary>
    [TestMethod]
    public void SavedProgramLoadsBack()
    {
        AdamRoms roms = AdamMameTraces.LoadAdamRomsOrSkip(dataPack: true);
        string file = AdamMameTraces.ExtractDataPackOrSkip("smartbas", "smartbasic v1.0 (1983) (coleco).ddp");
        byte[] image;
        try
        {
            image = File.ReadAllBytes(file);
        }
        finally
        {
            File.Delete(file);
        }

        AdamMachine machine = new(roms);
        AdamDataPackDrive drive = (machine.Bus.DataPack ?? throw new InvalidOperationException("No drive.")).Drives[0];
        AdamDataPack pack = new(image);
        drive.Insert(pack);
        WaitForPrompt(machine, 200);

        Type(machine, "10 PRINT 6*7\r");
        Type(machine, "SAVE HELLO\r");
        WaitForPrompt(machine, 120);
        pack.IsModified.Should().BeTrue();
        byte[] saved = pack.ToImage();
        saved.Should().NotEqual(image);

        drive.Insert(new AdamDataPack(saved));
        Type(machine, "NEW\r");
        WaitForPrompt(machine, 10);
        Type(machine, "LOAD HELLO\r");
        WaitForPrompt(machine, 120);
        Type(machine, "LIST\r");
        WaitForPrompt(machine, 10);
        Type(machine, "RUN\r");
        WaitForPrompt(machine, 10);
        string[] lines = Lines(machine.Bus.Video);
        lines.Should().ContainInOrder("]LOAD HELLO", "]LIST", "10 PRINT 6*7", "]RUN", "42");
    }

    // Types the text, and waits for the last key to go up.
    private static void Type(AdamMachine machine, string text)
    {
        foreach (char c in text)
        {
            machine.Bus.Typing.Type(c).Should().BeTrue();
        }

        while (machine.Bus.Typing.IsActive)
        {
            Run(machine, 0.1);
        }
    }

    // Runs until SmartBASIC's prompt is the screen's last line, for at most the seconds given.
    private static void WaitForPrompt(AdamMachine machine, double seconds)
    {
        for (double waited = 0; waited < seconds; waited += 0.5)
        {
            Run(machine, 0.5);
            if (Lines(machine.Bus.Video)[^1] is "]" or "].")
            {
                return;
            }
        }

        Assert.Fail("No prompt:\n" + string.Join('\n', Lines(machine.Bus.Video)));
    }

    private static void Run(AdamMachine machine, double seconds) =>
        machine.Run((ulong)(seconds * ColecoTiming.ClockHertz));

    // The screen's lines that aren't blank, trimmed, from the name table; codes that aren't printable ASCII show as
    // dots.
    private static string[] Lines(Tms9918 video)
    {
        int columns = (video.Registers[1] & 0x10) != 0 ? 40 : 32;
        int names = (video.Registers[2] & 0x0F) * 0x400;
        List<string> lines = [];
        char[] row = new char[columns];
        for (int line = 0; line < 24; line++)
        {
            for (int column = 0; column < columns; column++)
            {
                byte code = video.Memory[names + (line * columns) + column];
                row[column] = code is >= 0x20 and < 0x7F ? (char)code : '.';
            }

            string text = new string(row).Trim();
            if (text.Length > 0)
            {
                lines.Add(text);
            }
        }

        return [.. lines];
    }
}
