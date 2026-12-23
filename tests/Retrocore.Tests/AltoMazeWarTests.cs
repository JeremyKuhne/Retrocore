// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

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
        AltoTestPair pair = new(File.ReadAllBytes(AltoDiskTests.MediaFile("allgames.dsk")));
        AltoMachine ann = pair.First;
        AltoMachine bob = pair.Second;
        pair.RunFor(60 * Million);

        pair.Type(ann, "mazewar\r");
        pair.Type(bob, "mazewar\r");
        pair.RunFor(40 * Million);
        Join(ann, "Ann\r");
        pair.WaitFor(() => HasLine(ann, FirstLine, SecondLine)).Should().BeTrue("Ann starts a game");
        HasLine(ann, SecondLine, ScoresBottom).Should().BeFalse("she is alone");

        Join(bob, "Bob\r");
        pair.WaitFor(() => HasLine(ann, SecondLine, ScoresBottom) && HasLine(bob, SecondLine, ScoresBottom))
            .Should().BeTrue("Bob joins it");

        pair.RunFor(Million);
        Scores(bob).Should().Equal(Scores(ann));

        // Pup's packets have type 1000B; each player's go to the other.
        pair.Ether.Sent.Should().Contain(packet => packet[0] == 0x0201 && packet[1] == 0x0200);
        pair.Ether.Sent.Should().Contain(packet => packet[0] == 0x0102 && packet[1] == 0x0200);

        // The keyset's second key turns left: Ann's view changes, and Bob's doesn't.
        byte[] annBefore = ann.Display.Frame.ToArray();
        byte[] bobBefore = bob.Display.Frame.ToArray();
        ann.Mouse.SetKeyset(1, down: true);
        pair.RunFor(Million);
        ann.Mouse.SetKeyset(1, down: false);
        pair.RunFor(4 * Million);
        ann.Display.Frame.SequenceEqual(annBefore).Should().BeFalse();
        bob.Display.Frame.SequenceEqual(bobBefore).Should().BeTrue();

        // No help, a name, and any game.
        void Join(AltoMachine alto, string name)
        {
            pair.Type(alto, "n");
            pair.RunFor(4 * Million);
            pair.Type(alto, name);
            pair.RunFor(4 * Million);
            pair.Type(alto, "\r");
        }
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
