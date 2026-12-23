// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Cpu.Alto;
using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Maze War, Xerox's game for Altos on an Ethernet, played by two machines: the OS, the Pup packets and the Ethernet's
///  microcode and board together.
/// </summary>
[TestClass]
public class AltoMazeWarTests
{
    private const int Million = 1_000_000;

    // Where the players' names and scores are, under the map: Ann's line, then Bob's.
    private const int ScoresLeft = 150;
    private const int ScoresRight = 480;
    private const int FirstLine = 573;
    private const int SecondLine = 582;
    private const int ScoresBottom = 596;

    /// <summary>
    ///  The second player finds the first's game over the Ethernet, and both screens list both players.
    /// </summary>
    [TestMethod]
    public void TwoAltosPlayOneGame()
    {
        byte[] image = File.ReadAllBytes(AltoDiskTests.MediaFile("allgames.dsk"));
        AltoTestEther ether = new();
        AltoMachine ann = Start(image, host: 1, ether);
        AltoMachine bob = Start(image, host: 2, ether);
        RunFor(60 * Million);

        Type(ann, "mazewar\r");
        Type(bob, "mazewar\r");
        RunFor(40 * Million);
        Join(ann, "Ann\r");
        WaitFor(() => HasLine(ann, FirstLine, SecondLine)).Should().BeTrue("Ann starts a game");
        HasLine(ann, SecondLine, ScoresBottom).Should().BeFalse("she is alone");

        Join(bob, "Bob\r");
        WaitFor(() => HasLine(ann, SecondLine, ScoresBottom) && HasLine(bob, SecondLine, ScoresBottom))
            .Should().BeTrue("Bob joins it");

        RunFor(Million);
        Scores(bob).Should().Equal(Scores(ann));

        // Pup's packets have type 1000B; each player's go to the other.
        ether.Sent.Should().Contain(packet => packet[0] == 0x0201 && packet[1] == 0x0200);
        ether.Sent.Should().Contain(packet => packet[0] == 0x0102 && packet[1] == 0x0200);

        // The keyset's second key turns left: Ann's view changes, and Bob's doesn't.
        byte[] annBefore = ann.Display.Frame.ToArray();
        byte[] bobBefore = bob.Display.Frame.ToArray();
        ann.Mouse.SetKeyset(1, down: true);
        RunFor(Million);
        ann.Mouse.SetKeyset(1, down: false);
        RunFor(4 * Million);
        ann.Display.Frame.SequenceEqual(annBefore).Should().BeFalse();
        bob.Display.Frame.SequenceEqual(bobBefore).Should().BeTrue();

        // No help, a name, and any game.
        void Join(AltoMachine alto, string name)
        {
            Type(alto, "n");
            RunFor(4 * Million);
            Type(alto, name);
            RunFor(4 * Million);
            Type(alto, "\r");
        }

        bool WaitFor(Func<bool> condition)
        {
            for (int i = 0; i < 100 && !condition(); i++)
            {
                RunFor(Million);
            }

            return condition();
        }

        void Type(AltoMachine alto, string text)
        {
            foreach (char character in text)
            {
                alto.Keyboard.Type(character).Should().BeTrue();
                while (alto.Keyboard.Pending != 0)
                {
                    RunFor(1_000);
                }

                RunFor(AltoKeyboard.TypingCycles);
            }
        }

        // The machines take turns, a scan line's cycles or so at a time.
        void RunFor(int cycles)
        {
            for (int i = 0; i < cycles; i += 250)
            {
                AltoDisplayTests.RunFor(ann, 250);
                AltoDisplayTests.RunFor(bob, 250);
            }
        }
    }

    private static AltoMachine Start(byte[] image, int host, AltoTestEther ether)
    {
        AltoMachine alto = new(controlStore: AltoControlStoreConfiguration.OneKRam, hostAddress: host);
        ether.Connect(alto);
        alto.Disk.Drives[0].Insert(DiabloPack.FromImage(image), "pack", DiabloPackCodec.Name);
        alto.Boot();
        return alto;
    }

    private static bool HasLine(AltoMachine alto, int top, int bottom)
    {
        for (int y = top; y < bottom; y++)
        {
            for (int x = ScoresLeft; x < ScoresRight; x++)
            {
                if (alto.Display.IsBlack(x, y))
                {
                    return true;
                }
            }
        }

        return false;
    }

    private static bool[] Scores(AltoMachine alto) =>
    [
        .. from y in Enumerable.Range(FirstLine, ScoresBottom - FirstLine)
           from x in Enumerable.Range(ScoresLeft, ScoresRight - ScoresLeft)
           select alto.Display.IsBlack(x, y)
    ];
}
