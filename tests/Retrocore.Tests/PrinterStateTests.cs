// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;
using Retrocore.Machines.States;
using System.Security.Cryptography;

namespace Retrocore.Tests;

/// <summary>
///  A printer's state: one that loads it goes on as the one it was taken from, wherever that was in a command, a line
///  or a page.
/// </summary>
[TestClass]
public sealed class PrinterStateTests
{
    private const int TicksPerSecond = 1_000_000;

    /// <summary>
    ///  Each printer, sent text with any commands between, is the same at once and later.
    /// </summary>
    /// <param name="id">The printer.</param>
    /// <param name="atPerforation">Whether its pages start at the perforation.</param>
    [TestMethod]
    [DynamicData(nameof(Printers))]
    public void ALoadedPrinterGoesOnAsTheSavedOne(string id, bool atPerforation)
    {
        Random random = new(id.Length + id[^1]);
        ISerialPrinter saved = Create(id, atPerforation);
        for (int point = 0; point < 12; point++)
        {
            Send(random.Next(), 500, saved);
            if (point == 4) { Job(saved).StartNextPage(); }
            if (point == 7) { Job(saved).End(); }
            if (point == 9) { Pages(saved).StartsAtPerforation = !atPerforation; }

            // Loaded into one that is set up the other way, as the setting can have changed since.
            ISerialPrinter loaded = Create(id, !atPerforation);
            bool isAnswered = false;
            loaded.AnswerTo(_ => isAnswered = true);
            loaded.ReadState(new(State(saved)));
            isAnswered.Should().BeFalse("the computer has had the answers");
            loaded.IsReady.Should().Be(saved.IsReady);
            State(loaded).Should().Equal(State(saved));
            Paper(loaded).Should().Equal(Paper(saved));
            int seed = random.Next();
            Send(seed, 300, saved, loaded);
            State(loaded).Should().Equal(State(saved));
            Paper(loaded).Should().Equal(Paper(saved));
        }

        Paper(saved).Should().HaveCountGreaterThan(1);
    }

    /// <summary>
    ///  An ImageWriter is saved in the middle of a character that it prints again and again.
    /// </summary>
    [TestMethod]
    public void AnImageWriterStopsWithinARepeat()
    {
        ISerialPrinter saved = Create("imagewriter", atPerforation: false);
        foreach (byte value in "AB\eR999X\r\n"u8) { saved.Receive(value); }
        for (int run = 0; run < 90; run++) { saved.Advance(TicksPerSecond / 20); }
        int atSave = Strikes(saved);
        ISerialPrinter loaded = Create("imagewriter", atPerforation: false);
        loaded.ReadState(new(State(saved)));
        Strikes(loaded).Should().Be(atSave);
        for (int run = 0; run < 100; run++)
        {
            saved.Advance(TicksPerSecond / 20);
            loaded.Advance(TicksPerSecond / 20);
            State(loaded).Should().Equal(State(saved));
        }

        Strikes(loaded).Should().Be(Strikes(saved)).And.BeGreaterThan(atSave);

        // The paper set otherwise within a repeat, which is printed first.
        foreach (byte value in "\eR999Y\r\n"u8) { saved.Receive(value); }
        for (int run = 0; run < 20; run++) { saved.Advance(TicksPerSecond / 20); }
        Pages(saved).IsPrinting.Should().BeTrue();
        Pages(saved).StartsAtPerforation = true;
        loaded = Create("imagewriter", atPerforation: false);
        loaded.ReadState(new(State(saved)));
        State(loaded).Should().Equal(State(saved));
        Paper(loaded).Should().Equal(Paper(saved));
    }

    /// <summary>
    ///  A state doesn't go into another printer of the same class, which would print its characters otherwise.
    /// </summary>
    /// <param name="id">The state's printer.</param>
    /// <param name="other">The machine's.</param>
    /// <param name="density">The machine's printer's density.</param>
    [TestMethod]
    [DataRow("imagewriter", "imagewriter2", 10.0)]
    [DataRow("fx80", "fx850", 10.0)]
    [DataRow("centronics779", "centronics779", 12.0)]
    public void AnotherPrinterIsRefused(string id, string other, double density)
    {
        ISerialPrinter saved = Create(id, atPerforation: false);
        ISerialPrinter machine = Create(other, atPerforation: false, density);
        machine.Invoking(printer => printer.ReadState(new(State(saved)))).Should().Throw<SaveStateException>();
    }

    /// <summary>
    ///  What a file had when the state was saved isn't unsaved in the printer that loads it.
    /// </summary>
    [TestMethod]
    public void WhatAFileHadIsSaved()
    {
        ISerialPrinter saved = Create("mx80", atPerforation: false);
        Send(seed: 1, 200, saved);
        saved.Device.Held.Length.Should().BePositive();
        saved.Device.Attach(new MemoryStream(), "pages.prn", "PRN");
        ISerialPrinter loaded = Create("mx80", atPerforation: false);
        loaded.ReadState(new(State(saved)));
        loaded.Device.Held.Length.Should().Be(0);
        Paper(loaded).Should().Equal(Paper(saved));

        // A file that can take no more hasn't what comes then.
        saved.Device.Detach();
        FailingStream file = new() { Fails = false };
        saved.Device.Attach(file, "pages.prn", "PRN");
        file.Fails = true;
        for (int run = 0; run < 20; run++)
        {
            Send(run, 200, saved);
            saved.Device.Flush();
        }

        saved.Device.Media?.Warning.Should().NotBeNull();
        loaded = Create("mx80", atPerforation: false);
        loaded.ReadState(new(State(saved)));
        loaded.Device.Held.Length.Should().BePositive();
    }

    private static IEnumerable<(string Id, bool AtPerforation)> Printers() =>
        PrinterModel.All.Where(model => model.Connect is not null || model.ConnectSerial is not null)
            .SelectMany(model => new[] { (model.Id, false), (model.Id, true) });

    private static ISerialPrinter Create(string id, bool atPerforation, double density = 10)
    {
        PrinterModel model = PrinterModel.Find(id) ?? throw new ArgumentException(id);
        PrinterSwitches switches = new(FeedsAfterReturn: false, IsInstant: false, KeepsLines: false, density, atPerforation);
        if (model.ConnectSerial is { } create) { return create(TicksPerSecond, "a test", switches); }
        SerialPrinterInterface board = new(TicksPerSecond, "a test");
        board.Port.Connect(model.Connect?.Invoke(board.Port, switches) ?? throw new ArgumentException(id));
        return board;
    }

    // Lines of text with a command now and then, at a speed that the buffer fills at.
    private static void Send(int seed, int count, params ISerialPrinter[] printers)
    {
        Random random = new(seed);
        for (int index = 0; index < count; index++)
        {
            byte value = random.Next(40) switch
            {
                0 => 0x1B,
                1 => (byte)random.Next(0x20),
                2 => (byte)'\r',
                3 => (byte)'\n',
                _ => (byte)random.Next(0x20, 0x7F)
            };

            int ticks = random.Next(2 * TicksPerSecond / 120);
            foreach (ISerialPrinter printer in printers)
            {
                printer.Receive(value);
                for (int step = 0; step < 8; step++) { printer.Advance(ticks / 8); }
            }
        }
    }

    private static PrinterJob Job(ISerialPrinter printer) => (PrinterJob?)printer.Device.Job ?? throw new InvalidOperationException();

    private static IPagePrinter Pages(ISerialPrinter printer) =>
        (printer as SerialPrinterInterface)?.Port.Printer as IPagePrinter ?? (IPagePrinter)printer;

    private static byte[] State(ISerialPrinter printer)
    {
        StateWriter writer = new();
        printer.WriteState(writer);
        return writer.Written.ToArray();
    }

    private static int Strikes(ISerialPrinter printer)
    {
        PaperWatch watch = Job(printer).Watch();
        int strikes = watch.Sheets.Sum(sheet => sheet?.Strikes.Count ?? 0);
        watch.Stop();
        return strikes;
    }

    // The head's place, and the dots of each sheet, those that came out first.
    private static List<string> Paper(ISerialPrinter printer)
    {
        PaperWatch watch = Job(printer).Watch();
        List<string> paper = [$"{watch.HeadPosition}"];
        paper.AddRange(watch.Sheets.Select(sheet => sheet is null ? "" : Convert.ToHexString(SHA256.HashData(sheet.Draw()))));
        watch.Stop();
        return paper;
    }
}
