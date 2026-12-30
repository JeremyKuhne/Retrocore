// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Threading;
using Retrocore.Hosting;
using System.Diagnostics;

namespace Retrocore.Desktop;

/// <summary>
///  Measures ordinary startup from process start through the window's first callback or picture.
/// </summary>
/// <param name="main">The timestamp taken on entry to the program.</param>
internal sealed class StartupTimes(long main)
{
    private readonly double _mainMs = SinceProcessStart(main);
    private long _opened;
    private long _callback;

    /// <summary>
    ///  Gets or sets when the desktop settings were read.
    /// </summary>
    internal long Settings { get; set; }

    /// <summary>
    ///  Gets or sets when the initial machine session was ready.
    /// </summary>
    internal long Machine { get; set; }

    /// <summary>
    ///  Gets or sets when the main window was constructed.
    /// </summary>
    internal long Window { get; set; }

    /// <summary>
    ///  Watches the main window, then reports and closes it at the requested frame.
    /// </summary>
    /// <param name="window">The main window.</param>
    /// <param name="waitForPicture">Whether to wait for a picture from the running machine.</param>
    /// <param name="shutdown">Closes the application after reporting.</param>
    internal void Attach(MainWindow window, bool waitForPicture, Action shutdown)
    {
        window.Opened += (_, _) => _opened = Stopwatch.GetTimestamp();
        window.Screen.StartupFrame = picture =>
        {
            if (_callback == 0) { _callback = Stopwatch.GetTimestamp(); }
            if (waitForPicture && !picture) { return; }
            long firstPicture = picture ? Stopwatch.GetTimestamp() : 0;
            window.Screen.StartupFrame = null;

            // Finish the animation callback before reporting or closing its window.
            Dispatcher.UIThread.Post(() =>
            {
                Console.Out.WriteLine(FormattableString.Invariant($"startup main ms: {_mainMs:0.00}"));
                Write("settings", Settings);
                Write("machine", Machine);
                Write("window", Window);
                Write("opened", _opened);
                Write("first callback", _callback);
                if (firstPicture != 0) { Write("first picture", firstPicture); }
                Console.Out.WriteLine($"startup {RomBuildTimes.Describe()}");
                Console.Out.Flush();
                shutdown();
            }, DispatcherPriority.Background);
        };

        void Write(string phase, long time) => Console.Out.WriteLine(FormattableString.Invariant(
            $"startup {phase} ms: {_mainMs + Stopwatch.GetElapsedTime(main, time).TotalMilliseconds:0.00}"));
    }

    private static double SinceProcessStart(long main)
    {
        using Process process = Process.GetCurrentProcess();
        DateTime started = process.StartTime.ToUniversalTime();
        return (DateTime.UtcNow - started - Stopwatch.GetElapsedTime(main)).TotalMilliseconds;
    }
}
