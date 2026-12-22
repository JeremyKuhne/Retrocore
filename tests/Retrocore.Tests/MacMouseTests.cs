// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Macintosh;

namespace Retrocore.Tests;

/// <summary>
///  The Macintosh's mouse: the lines of its two axes, in the order <em>Inside Macintosh</em>'s table gives, on the
///  serial controller and the VIA.
/// </summary>
[TestClass]
public class MacMouseTests
{
    /// <summary>
    ///  At each edge of an axis's interrupt line, its quadrature line is at the same level for right and up, and the
    ///  other for left and down; there is an edge for each step.
    /// </summary>
    /// <param name="right">The steps to the right.</param>
    /// <param name="down">The steps down.</param>
    [TestMethod]
    [DataRow(5, 0)]
    [DataRow(-5, 0)]
    [DataRow(0, 4)]
    [DataRow(0, -4)]
    [DataRow(3, -7)]
    public void EdgesGiveTheDirection(int right, int down)
    {
        MacMouse mouse = new();
        mouse.Move(right, down);
        int movedRight = 0;
        int movedDown = 0;
        ulong clock = 0;
        while (mouse.NextEvent != ulong.MaxValue)
        {
            (bool x1, bool y1) = (mouse.X1, mouse.Y1);
            clock += 100;
            mouse.Advance(clock);
            if (mouse.X1 != x1) { movedRight += mouse.X2 == mouse.X1 ? 1 : -1; }
            if (mouse.Y1 != y1) { movedDown += mouse.Y2 == mouse.Y1 ? -1 : 1; }
        }

        (movedRight, movedDown).Should().Be((right, down));
        int steps = Math.Max(Math.Abs(right), Math.Abs(down));
        clock.Should().BeCloseTo((ulong)steps * MacMouse.StepClocks, MacMouse.StepClocks);
    }

    /// <summary>
    ///  A move is added to what is left of the last, and stopping forgets both.
    /// </summary>
    [TestMethod]
    public void MovesAdd()
    {
        MacMouse mouse = new();
        mouse.Move(10, 1);
        mouse.Move(-4, 1);
        (mouse.PendingRight, mouse.PendingDown).Should().Be((6, 2));
        mouse.Advance(0);
        mouse.Stop();
        (mouse.PendingRight, mouse.PendingDown).Should().Be((0, 0));
        mouse.NextEvent.Should().Be(ulong.MaxValue);
    }
}
