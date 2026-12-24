// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  BattleShip, a game for two Altos on an Ethernet: a connection opened by address, the mouse, and a shot that lands on
///  the other's screen.
/// </summary>
[TestClass]
public class AltoBattleShipTests
{
    private const int Million = 1_000_000;

    // The grids' squares, and the left edges of the opponent's grid and of the player's.
    private const int Square = 25;
    private const int GridTop = 298;
    private const int OpponentLeft = 38;
    private const int PlayerLeft = 312;

    /// <summary>
    ///  Two players open a connection and start, and one's shot marks the same square on both screens.
    /// </summary>
    [TestMethod]
    public void TwoAltosPlayOneGame()
    {
        AltoTestPair pair = new(File.ReadAllBytes(AltoDiskTests.MediaFile("allgames.dsk")));
        AltoMachine ann = pair.First;
        AltoMachine bob = pair.Second;
        pair.RunFor(60 * Million);
        pair.Type(ann, "battleship\r");
        pair.Type(bob, "battleship\r");
        pair.RunFor(30 * Million);

        // Each names the other: net 0, and the host's number in octal. Return opens the connection.
        Click(ann, 160, 278);
        Click(bob, 160, 278);
        pair.Type(ann, "0#2#\r");
        pair.Type(bob, "0#1#\r");
        pair.RunFor(6 * Million);

        // Start. Ann's ships, placed at random, stay; the one who starts last shoots first.
        Click(ann, 58, 703);
        Click(bob, 58, 703);
        pair.RunFor(6 * Million);

        const int Column = 9;
        const int Row = 7;
        bool[] annBefore = Squares(ann, PlayerLeft);
        bool[] bobBefore = Squares(bob, OpponentLeft);
        bobBefore.Should().OnlyContain(black => !black, "Bob hasn't shot");
        annBefore.Should().Contain(expected: true, "Ann has ships");

        // A square, then Open Fire.
        Click(bob, OpponentLeft + (Column * Square) + (Square / 2), GridTop + (Row * Square) + (Square / 2));
        Click(bob, 198, 681);
        pair.RunFor(8 * Million);
        Changed(annBefore, Squares(ann, PlayerLeft)).Should().Equal((Column, Row));
        Changed(bobBefore, Squares(bob, OpponentLeft)).Should().Equal((Column, Row));

        // The mouse goes to the top left corner first, as it only tells how far it moved.
        void Click(AltoMachine alto, int x, int y)
        {
            alto.Mouse.Move(-2000, -2000);
            pair.RunFor(3 * Million);
            alto.Mouse.Move(x, y);
            pair.RunFor(3 * Million);
            alto.Mouse.SetButtons(AltoMouseButtons.Red, down: true);
            pair.RunFor(Million);
            alto.Mouse.SetButtons(AltoMouseButtons.Red, down: false);
            pair.RunFor(2 * Million);
        }
    }

    // The points inside the squares of a grid, square by square, without the lines between them.
    private static bool[] Squares(AltoMachine alto, int left) =>
    [
        .. from row in Enumerable.Range(0, 10)
           from column in Enumerable.Range(0, 10)
           from y in Enumerable.Range(GridTop + (row * Square) + 2, Square - 4)
           from x in Enumerable.Range(left + (column * Square) + 2, Square - 4)
           select alto.Display.IsBlack(x, y)
    ];

    private static IEnumerable<(int Column, int Row)> Changed(bool[] before, bool[] after)
    {
        const int Points = (Square - 4) * (Square - 4);
        return
        [
            .. from square in Enumerable.Range(0, 100)
               where !before.AsSpan(square * Points, Points).SequenceEqual(after.AsSpan(square * Points, Points))
               select (square % 10, square / 10)
        ];
    }
}
