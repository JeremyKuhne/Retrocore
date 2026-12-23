// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Machines.Devices;

namespace Retrocore.Machines.Alto;

/// <summary>
///  The Dover laser printer: a Xerox 7000 copier with a laser scanning head, which prints a page a second. Its pages
///  go into a PDF file.
/// </summary>
/// <remarks>
///  <para>
///   From section 3 of Sproull's <i>Programmer's Guide to Orbit, the ROS Adapter, and the Dover Printer</i> (April 14,
///   1978). A machine cycle is a second, and starts with the signal CS-5, the adapter's page sync.
///  </para>
///  <para>
///   <b>Print requests</b> (section 3.2). The first starts the motor, and CS-5 comes 250 ms later; no sheet goes with
///   that cycle. Each request within 990 ms of a CS-5 feeds a sheet, which meets its image in the next cycle. Without
///   one, the engine runs seven more cycles, to bring the last sheet out, and stops. Count-H says from 896 ms after
///   CS-5 to the next that the cycle has its sheet.
///  </para>
///  <para>
///   <b>Status</b> (section 3.3) is in order: paper in a closed tray, a warm fuser, the laser and the power on, with the
///   bits that only a Dover II has. It never jams or runs out of paper. The guide doesn't give the number that says that
///   the engine is a Dover, which is 0 here. The serial number is 1: Xerox's Orbit program takes one above #400 for the
///   sign of the later adapter.
///  </para>
///  <para>
///   <b>The sheet.</b> The laser scans up the page, from the bottom of its 11 inches, and the scan-lines go from left
///   to right over its 8.5 inches. The image keeps the printer's own dots, 350 or 384 to the inch, or whatever the
///   adapter's registers give.
///  </para>
///  <para>
///   <b>Where the paper lies.</b> Dovers differed, and their programs were adjusted to them. This one is the printer that
///   Spruce's settings are for as it comes (<i>Spruce Reference Manual</i>, August 27, 1979, "Typical Spruce Installation
///   Values"): the paper moves at 10.2 inches a second and the scan is 11.7 inches long, where the guide has 10 and 12.5.
///   Its left edge comes 68 ms after CS-5, so that the cross on Spruce's Align.Press is in the middle of the page. The
///   guide's figure is about 250 ms, but its own settings start the video at 143 ms. The paper is in the middle of the
///   scan, as it is for the cross to within 0.04 inch.
///   The Orbit program on Xerox's diagnostics pack, for a Dover whose paper comes later, starts each page but the first
///   with a black band at 128 ms. It falls in the left margin here.
///  </para>
/// </remarks>
public sealed class DoverPrinter
{
    private const long Millisecond = 1_000_000;
    private const long CycleTime = 1000 * Millisecond;
    private const long StartTime = 250 * Millisecond;
    private const long PageDelay = 68 * Millisecond;
    private const long PageTime = 1000 * Millisecond * PaperWidthTenths / PaperSpeedTenths;
    private const long CountTime = 896 * Millisecond;
    private const long RequestTime = 990 * Millisecond;
    private const int RunoutCycles = 7;
    private const int SerialNumber = 1;

    // The paper's inches, by ten: 8.5 across the scan-lines, 11 along them.
    private const int PaperWidthTenths = 85;
    private const int PaperHeightTenths = 110;

    // The paper's speed in a second, and the scan's length.
    private const int PaperSpeedTenths = 102;
    private const int ScanTenths = 117;

    private readonly PdfPageWriter _pages = new();

    private long _now;
    private long _cycleStart;
    private bool _started;
    private bool _requested;
    private bool _latched;
    private bool _feeding;
    private bool _sheetHere;
    private int _runout;

    // The sheet the beam draws on, from when it comes under it.
    private long _exposureStart = long.MaxValue;
    private byte[]? _image;
    private int _width;
    private int _height;
    private int _column;

    /// <summary>
    ///  Gets the printer as a device, whose file takes the pages.
    /// </summary>
    public OutputDevice Device { get; } = new(
        "printer",
        DeviceKind.Printer,
        new DeviceInfo
        {
            Name = "Dover printer",
            Description = "Xerox Dover laser printer",
            Controller = "the Orbit",
            SaveFormats = ["pdf"],
            Operations = MediaOperations.Record | MediaOperations.Eject
        });

    /// <summary>
    ///  Gets whether the main motor runs.
    /// </summary>
    public bool PrintMode { get; private set; }

    /// <summary>
    ///  Gets how many sheets have come out.
    /// </summary>
    public int Sheets { get; private set; }

    private bool CountH => PrintMode && _started && _sheetHere && _now - _cycleStart >= CountTime;

    /// <summary>
    ///  Takes a print request, which feeds a sheet.
    /// </summary>
    public void RequestPrint()
    {
        if (PrintMode)
        {
            _requested = true;
            return;
        }

        PrintMode = true;
        _started = false;
        _requested = false;
        _latched = false;
        _feeding = false;
        _sheetHere = false;
        _runout = 0;
        _cycleStart = _now + StartTime - CycleTime;
    }

    /// <summary>
    ///  Gets a word of the engine's status, the adapter's words 8 to 15.
    /// </summary>
    /// <param name="word">The word, from the adapter's word 8.</param>
    /// <returns>The word.</returns>
    public ushort Status(int word) => word switch
    {
        // Count-H; LS4, paper in the tray; LaserOn; ReadyTemp.
        0 => (ushort)((CountH ? 0x1000 : 0) | 0x0080 | 0x0010 | 0x0004),

        // ACMonitor; LS24 & LS31, the tray up.
        1 => 0x0400 | 0x0004,

        3 => SerialNumber,
        _ => 0,
    };

    /// <summary>
    ///  Runs the engine up to a time.
    /// </summary>
    /// <param name="now">The time, in nanoseconds.</param>
    /// <returns>Whether CS-5 comes.</returns>
    public bool Step(long now)
    {
        _now = now;
        if (!PrintMode)
        {
            return false;
        }

        if (_now - _exposureStart >= PageTime)
        {
            FinishSheet();
        }

        long time = _now - _cycleStart;
        if (_started && !_latched && time >= RequestTime)
        {
            _latched = true;
            _feeding = _requested;
            _requested = false;
        }

        if (time < CycleTime)
        {
            return false;
        }

        _cycleStart += CycleTime;
        _sheetHere = _feeding;
        _feeding = false;
        _latched = false;
        _runout = _sheetHere || !_started ? 0 : _runout + 1;
        _started = true;
        if (_runout > RunoutCycles)
        {
            PrintMode = false;
            return false;
        }

        if (_sheetHere)
        {
            _exposureStart = _cycleStart + PageDelay;
        }

        return true;
    }

    /// <summary>
    ///  Draws a scan-line on the sheet under the beam, if there is one. A page's lines follow one another from where the
    ///  first is.
    /// </summary>
    /// <param name="video">The line's bits, 64 a word, the first the highest.</param>
    /// <param name="margin">How many bits after the start-of-scan detector they start.</param>
    /// <param name="bitsPerLine">The bits between the detectors.</param>
    /// <param name="linePeriod">The time from line to line, in nanoseconds.</param>
    public void Expose(ReadOnlySpan<ulong> video, int margin, int bitsPerLine, long linePeriod)
    {
        long time = _now - _exposureStart;
        if (time < 0 || time >= PageTime)
        {
            return;
        }

        byte[] image = _image ??= StartImage(bitsPerLine, linePeriod, time);
        int x = _column++;
        if (x >= _width)
        {
            return;
        }

        int bottom = bitsPerLine * (ScanTenths - PaperHeightTenths) / 2 / ScanTenths;
        int stride = (_width + 7) / 8;
        for (int index = 0; index < video.Length; index++)
        {
            ulong bits = video[index];
            int first = margin - bottom + (index * 64);
            while (bits != 0)
            {
                int bit = System.Numerics.BitOperations.LeadingZeroCount(bits);
                bits &= ~(0x8000_0000_0000_0000 >> bit);
                int y = first + bit;
                if (y >= 0 && y < _height)
                {
                    image[((_height - 1 - y) * stride) + (x >> 3)] |= (byte)(0x80 >> (x & 7));
                }
            }
        }
    }

    // The resolution when the page's first line is drawn is the page's.
    private byte[] StartImage(int bitsPerLine, long linePeriod, long time)
    {
        _column = (int)(time / linePeriod);
        _width = (int)Math.Max(PageTime / linePeriod, 1);
        _height = Math.Max(bitsPerLine * PaperHeightTenths / ScanTenths, 1);
        return new byte[(_width + 7) / 8 * _height];
    }

    private void FinishSheet()
    {
        // A sheet that no line was drawn on is blank.
        byte[] image = _image ?? [0];
        if (_image is null)
        {
            _width = 1;
            _height = 1;
        }

        _image = null;
        _exposureStart = long.MaxValue;
        Sheets++;
        if (Device.Written == 0 && Device.Held.IsEmpty)
        {
            _pages.StartDocument();
        }

        bool failedBefore = HasFailed;
        foreach (byte value in WritePage(image))
        {
            Device.Send(value);
        }

        Device.Flush();
        if (HasFailed && !failedBefore)
        {
            // Another file can't go on with this one's document, so it starts with the page that failed.
            _pages.StartDocument();
            Device.Restart(WritePage(image));
        }
    }

    private bool HasFailed => Device.Media is { Warning: not null };

    private byte[] WritePage(byte[] image) =>
        _pages.WritePage(image, _width, _height, PaperWidthTenths * 7.2, PaperHeightTenths * 7.2);
}
