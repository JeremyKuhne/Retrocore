// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Alto;

namespace Retrocore.Tests;

/// <summary>
///  The Dover printer and its adapter on their own, driven with commands and packets as the Orbit sends them (Sproull's
///  <i>Programmer's Guide to Orbit, the ROS Adapter, and the Dover Printer</i>, April 14, 1978, sections 2 and 3).
/// </summary>
[TestClass]
public class AltoDoverTests
{
    // The guide's settings for 350 lines and dots to the inch (section 3.1); mode 8 is TestPageSync' and 2 the beam.
    private const ushort Scales = 0x1000 | (7 << 9) | (7 << 6) | 0x8 | 0x2;
    private const ushort BitClock = 0x2000 | 3002;
    private const ushort MotorSpeed = 0x3000 | 1707;
    private const ushort LineSyncDelay = 0x4000 | 4046;
    private const ushort PageSyncDelay = 0x5000 | 3971;
    private const ushort VideoGate = 0x7000 | 3352;

    private const int BufferReset = 0;
    private const int PrintRequest = 0x6001;
    private const int PrintRequestEnd = 0x6000;

    private const int CyclesPerMillisecond = 1_000_000 / 170;

    // Status word 0's bits.
    private const int SendVideo = 0x8000;
    private const int PrintMode = 0x4000;

    // Word 8's.
    private const int CountH = 0x1000;

    // Word 6's.
    private const int Underflow = 0x2000;
    private const int PacketsOk = 0x1000;

    /// <summary>
    ///  What the commands set comes back in the status.
    /// </summary>
    [TestMethod]
    public void TheStatusHasTheRegisters()
    {
        RosAdapter adapter = new(new DoverPrinter());
        adapter.Command(0x1000 | 0xABC);
        adapter.Command(0x2000 | 0x123);
        adapter.Command(0x3000 | 0x456);
        adapter.Command(0x4000 | 0x789);
        adapter.Command(0x5000 | 0xDEF);
        adapter.Command(0x6000 | 0x246);
        adapter.Command(0x7000 | 0x357);
        adapter.Status(1).Should().Be(0x7357);
        adapter.Status(2).Should().Be((5 << 12) | 0x123);
        adapter.Status(3).Should().Be((2 << 12) | 0x456);
        adapter.Status(4).Should().Be(0x3789, "ExtendVideo and TestPageSync' are set");
        adapter.Status(5).Should().Be((4 << 12) | 0xDEF);
        (adapter.Status(6) & 0xFFF).Should().Be(0x246);
        (adapter.Status(7) & 0xFFF).Should().Be(0x357);

        adapter.RejectCommand();
        (adapter.Status(6) >> 14).Should().Be(1);
        adapter.Command(BufferReset);
        (adapter.Status(6) >> 12).Should().Be(1);
    }

    /// <summary>
    ///  In test mode the page sync is the program's, and the adapter asks for the video gate's scan-lines, each ended by
    ///  the packet marked as its last; without packets the buffers run dry.
    /// </summary>
    [TestMethod]
    public void TestModeAsksForTheGatesLines()
    {
        const int Groups = 5;
        const int PacketsPerLine = 7;
        RosAdapter adapter = new(new DoverPrinter());
        adapter.Command(BitClock);
        adapter.Command(MotorSpeed);
        adapter.Command(LineSyncDelay);
        adapter.Command(0x5000 | (0x1000 - 2));
        adapter.Command(0x7000 | (0x1000 - Groups));
        adapter.Command((Scales & 0xFFF0) | 0x9);
        adapter.Command(BufferReset);
        adapter.RequestsPacket.Should().BeFalse();
        int waited = 0;
        adapter.Command((Scales & 0xFFF0) | 0x1);
        while (!adapter.SendVideo && waited < 100_000)
        {
            adapter.Step();
            waited++;
        }

        // A line with these settings takes 286.7 us, and the delay is of two groups of four.
        waited.Should().BeInRange((int)(7 * 286.7 / 0.17), (int)(8 * 286.7 / 0.17) + 2);
        (adapter.Status(0) & SendVideo).Should().Be(SendVideo);

        int packets = 0;
        while (adapter.SendVideo)
        {
            if (adapter.RequestsPacket)
            {
                packets++;
                adapter.Packet(0, packets % PacketsPerLine == 0);
            }

            adapter.Step();
        }

        packets.Should().Be((Groups * 4 * PacketsPerLine) + 4, "four wait in the buffers");
        (adapter.Status(6) & (Underflow | PacketsOk)).Should().Be(PacketsOk);

        adapter.Command(BufferReset);
        adapter.Command((Scales & 0xFFF0) | 0x9);
        adapter.Command((Scales & 0xFFF0) | 0x1);
        Run(adapter, 10 * CyclesPerMillisecond);
        (adapter.Status(6) & Underflow).Should().Be(Underflow);
    }

    /// <summary>
    ///  The first request starts the motor, and the cycle after it has no sheet; each request after that in time feeds one,
    ///  and seven cycles after the last the printer stops.
    /// </summary>
    [TestMethod]
    public void TheEngineCycles()
    {
        DoverPrinter printer = new();
        List<int> syncs = [];
        List<int> counts = [];
        int milliseconds = 0;

        void Until(int time)
        {
            while (milliseconds < time)
            {
                milliseconds++;
                if (printer.Step(milliseconds * 1_000_000L))
                {
                    syncs.Add(milliseconds);
                }

                if ((printer.Status(0) & CountH) != 0)
                {
                    counts.Add(milliseconds);
                }
            }
        }

        Until(1000);
        printer.PrintMode.Should().BeFalse();
        syncs.Should().BeEmpty();
        printer.RequestPrint();
        printer.PrintMode.Should().BeTrue();
        Until(1500);
        syncs.Should().Equal(1250);
        printer.RequestPrint();

        // Too late for the cycle of 2250, so a sheet comes only with the one after the next.
        Until(3245);
        printer.RequestPrint();
        Until(20_000);
        syncs.Should().Equal(1250, 2250, 3250, 4250, 5250, 6250, 7250, 8250, 9250, 10_250, 11_250);
        counts.Should().Equal([.. Enumerable.Range(2250 + 896, 104), .. Enumerable.Range(4250 + 896, 104)]);
        printer.PrintMode.Should().BeFalse();
        printer.Sheets.Should().Be(2);
        PdfPages.Read(printer.Device.Held).Should().HaveCount(2);
    }

    /// <summary>
    ///  After a file that can't be written, the next one starts a document with the page that failed.
    /// </summary>
    [TestMethod]
    public void AFailedFilesPageStartsTheNext()
    {
        DoverPrinter printer = new();
        using FailingStream full = new() { Fails = false };
        printer.Device.Attach(full, "full.pdf", "PDF");
        int milliseconds = 0;
        Sheet();
        (printer.Device.Media?.Warning).Should().BeNull();
        full.Fails = true;
        Sheet();
        (printer.Device.Media?.Warning).Should().NotBeNull();
        PdfPages.Read(printer.Device.Held).Should().ContainSingle();
        Sheet();
        printer.Device.Detach();
        using MemoryStream next = new();
        printer.Device.Attach(next, "next.pdf", "PDF");
        Sheet();
        PdfPages.Read(next.ToArray()).Should().HaveCount(3);

        void Sheet()
        {
            // The first request starts the motor, and the second feeds a sheet; then the motor stops.
            printer.RequestPrint();
            Wait(500);
            printer.RequestPrint();
            Wait(12_000);
        }

        void Wait(int time)
        {
            for (int end = milliseconds + time; milliseconds < end; milliseconds++)
            {
                printer.Step(milliseconds * 1_000_000L);
            }
        }
    }

    /// <summary>
    ///  A page's scan-lines go up the sheet from the bottom and across it from the left, where the settings and the paper
    ///  put them, at the adapter's own resolution.
    /// </summary>
    [TestMethod]
    public void DrawsAPage()
    {
        DoverPrinter printer = new();
        RosAdapter adapter = new(printer);
        foreach (ushort command in (ushort[])[Scales, BitClock, MotorSpeed, LineSyncDelay, PageSyncDelay, VideoGate, BufferReset])
        {
            adapter.Command(command);
        }

        Request();

        // A black line and a white one, each of 50 packets, but the first's first dot and all of the last packet white.
        const int PacketsPerLine = 50;
        int sent = 0;
        int cycles = 0;
        bool requested = false;
        while (printer.Sheets == 0 && cycles++ < 4000 * CyclesPerMillisecond)
        {
            if (cycles == 500 * CyclesPerMillisecond)
            {
                (adapter.Status(0) & (SendVideo | PrintMode)).Should().Be(SendVideo | PrintMode);
                Request();
                requested = true;
            }

            if (adapter.RequestsPacket)
            {
                // The cycle before the sheet's takes video too, and its last four packets wait for the sheet's.
                int packet = sent % PacketsPerLine;
                bool black = sent / PacketsPerLine % 2 == 0 && packet != PacketsPerLine - 1;
                ulong dots = packet == 0 ? ulong.MaxValue >> 1 : ulong.MaxValue;
                adapter.Packet(black ? dots : 0, packet == PacketsPerLine - 1);
                sent++;
            }

            if (requested && sent != 0 && !adapter.SendVideo && printer.PrintMode)
            {
                adapter.Command(BufferReset);
                sent = 0;
            }

            adapter.Step();
        }

        printer.Sheets.Should().Be(1);
        (string paper, int width, int height, byte[] image) = PdfPages.Read(printer.Device.Held).Should().ContainSingle().Subject;
        paper.Should().Be("612 792");

        // The scan's 4,376 dots are 11.7 inches, and the lines come every 286.7 us on paper that does 10.2 inches a second.
        const int LineNanoseconds = (4096 - 1707) * 192 * 80 / 128;
        const int Dots = (4096 - 3002) * 4;
        width.Should().Be((int)(8.5 / 10.2 * 1e9 / LineNanoseconds));
        height.Should().Be(Dots * 110 / 117);

        // SendVideo comes 500 lines, or up to one less, after CS-5; the paper came 68 ms after it.
        int[] columns = [.. Enumerable.Range(0, width).Where(x => Enumerable.Range(0, height).Any(y => Black(x, y)))];
        columns[0].Should().BeCloseTo((int)(((500.0 * LineNanoseconds) - 68e6) / LineNanoseconds), 1);
        columns.Should().Equal(Enumerable.Range(0, columns.Length).Select(line => columns[0] + (2 * line)));
        columns[^1].Should().BeCloseTo(width, 2);

        // The margin is (4096 - 4046) x 4 dots from the start of the scan, 0.35 inch before the paper.
        int below = (Dots * 7 / 2 / 117) - 200;
        int[] rows = [.. Enumerable.Range(0, height).Where(y => Black(columns[5], height - 1 - y))];
        rows.Should().Equal(Enumerable.Range(1 - below, (49 * 64) - 1).Where(row => row >= 0));

        bool Black(int x, int y) => (image[(y * ((width + 7) / 8)) + (x >> 3)] & (0x80 >> (x & 7))) != 0;

        void Request()
        {
            adapter.Command(PrintRequest);
            adapter.Command(PrintRequestEnd);
        }
    }

    private static void Run(RosAdapter adapter, int cycles)
    {
        for (int i = 0; i < cycles; i++)
        {
            adapter.Step();
        }
    }
}
