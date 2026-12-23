// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  Xerox's Orbit software from the diagnostics pack (<c>diags.dsk</c> in <c>RETROCORE_ALTO_MEDIA</c>): OrbitTest, the
///  board's test program (<i>Orbit/Dover Test Software</i>), and Orbit, which prints text files.
/// </summary>
[TestClass]
public class AltoOrbitSoftwareTests
{
    /// <summary>
    ///  OrbitTest finds no errors: in the board (tests 0, 1, 4, 5 and 9 to 12), and in the adapter's registers and its
    ///  fetching of video (13 and 15).
    /// </summary>
    /// <remarks>
    ///  <para>
    ///   Test 3 wants jumpers on the cable in the adapter's place, so that a command comes back as the status. The board
    ///   here takes its status from an adapter that sends it over and over, which jumpers don't do.
    ///  </para>
    /// </remarks>
    [TestMethod]
    public void OrbitTestPasses()
    {
        AltoMachine alto = Boot();
        Type(alto, "orbittest\r", 20);
        List<string> wrong = [];
        foreach (int test in (int[])[0, 1, 4, 5, 9, 10, 11, 13, 15])
        {
            Run(test, parameters: 0);
        }

        // The upper case A that goes over the screen.
        Run(12, parameters: 1);
        wrong.Should().BeEmpty();

        void Run(int test, int parameters)
        {
            Set(alto, 79, test);
            Set(alto, 91, parameters);

            // Both counts are 0 now, and Single Step raises one of them.
            string passes = Count(alto, 100);
            string errors = Count(alto, 112);
            ClickAt(alto, 244, 79);
            for (int i = 0; i < 100 && Count(alto, 100) == passes; i++)
            {
                AltoDisplayTests.RunFor(alto, 2_000_000);
            }

            if (Count(alto, 100) == passes)
            {
                wrong.Add($"Test {test} doesn't end.");
            }

            if (Count(alto, 112) != errors)
            {
                wrong.Add($"Test {test} finds errors.");
            }
        }
    }

    /// <summary>
    ///  The Orbit program prints a text file on three sheets, its last page first, and the video comes in time.
    /// </summary>
    [TestMethod]
    public void OrbitPrintsAFile()
    {
        AltoMachine alto = Boot();
        DoverPrinter dover = alto.Dover ?? throw new InvalidOperationException("No Dover.");
        Type(alto, "orbit user.cm\r", 0);
        for (int i = 0; i < 1000 && (dover.Sheets == 0 || dover.PrintMode); i++)
        {
            int sheets = dover.Sheets;
            AltoDisplayTests.RunFor(alto, 200_000);
            if (dover.Sheets != sheets)
            {
                // The program clears the bit before each page, and leaves the engine's last cycles without video.
                (alto.Orbit?.Adapter?.Status(6) & 0x2000).Should().Be(0, "the adapter's buffers didn't run out");
            }
        }

        dover.Sheets.Should().Be(3);
        dover.PrintMode.Should().BeFalse();

        // The last page has four short lines, and the others are full.
        int[] ink = [.. PdfPages.Read(dover.Device.Held).Select(page => Lines(page.Dots, page.Width, page.Height))];
        ink.Should().HaveCount(3);
        ink[0].Should().Be(4);
        ink[1].Should().BeGreaterThan(30);
        ink[2].Should().BeGreaterThan(30);
    }

    // The lines of text: runs of rows with black dots in the page's right three quarters.
    private static int Lines(byte[] dots, int width, int height)
    {
        int stride = (width + 7) / 8;
        int lines = 0;
        bool inLine = false;
        for (int y = 0; y < height; y++)
        {
            bool black = dots.AsSpan((y * stride) + (stride / 8), stride - (stride / 8)).ContainsAnyExcept((byte)0);
            lines += black && !inLine ? 1 : 0;
            inLine = black;
        }

        return lines;
    }

    // The Orbit program wants the Ethernet board too.
    private static AltoMachine Boot()
    {
        DiabloPack diags = DiabloPack.FromImage(File.ReadAllBytes(AltoDiskTests.MediaFile("diags.dsk")));
        AltoMachine alto = new(hostAddress: 34, doverPrinter: true);
        alto.Disk.Drives[0].Insert(diags, "diags.dsk", DiabloPackCodec.Name);
        alto.Boot();
        AltoDisplayTests.RunFor(alto, 60_000_000);
        return alto;
    }

    // Clicks one of the menu's numbers and types it.
    private static void Set(AltoMachine alto, int y, int number)
    {
        ClickAt(alto, 40, y);
        Type(alto, $"{number}\r", 3);
    }

    // The dots of the display's line that has the Passes or Errors count.
    private static string Count(AltoMachine alto, int top)
    {
        char[] dots = new char[40 * 12];
        for (int i = 0; i < dots.Length; i++)
        {
            dots[i] = alto.Display.IsBlack(160 + (i % 40), top + (i / 40)) ? '#' : '.';
        }

        return new(dots);
    }

    private static void Type(AltoMachine alto, string text, int thenMegacycles)
    {
        foreach (char c in text)
        {
            alto.Keyboard.Type(c);
            while (alto.Keyboard.Pending != 0)
            {
                AltoDisplayTests.RunFor(alto, 1000);
            }

            AltoDisplayTests.RunFor(alto, 200_000);
        }

        AltoDisplayTests.RunFor(alto, thenMegacycles * 1_000_000);
    }

    // Moves the mouse until the Alto's own coordinates for it, at 424B and 425B, are these, and clicks.
    private static void ClickAt(AltoMachine alto, int x, int y)
    {
        for (int i = 0; i < 60; i++)
        {
            int across = x - alto.Memory.Bank(0)[0x114];
            int down = y - alto.Memory.Bank(0)[0x115];
            if (across == 0 && down == 0)
            {
                break;
            }

            alto.Mouse.Move(Math.Clamp(across, -20, 20), Math.Clamp(down, -20, 20));
            AltoDisplayTests.RunFor(alto, 300_000);
        }

        alto.Mouse.SetButtons(AltoMouseButtons.Red, down: true);
        AltoDisplayTests.RunFor(alto, 1_000_000);
        alto.Mouse.SetButtons(AltoMouseButtons.Red, down: false);
        AltoDisplayTests.RunFor(alto, 1_000_000);
    }
}
