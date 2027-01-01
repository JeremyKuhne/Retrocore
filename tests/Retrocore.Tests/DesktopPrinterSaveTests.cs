// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Desktop;
using Retrocore.Machines.Devices;
using Retrocore.Machines.Devices.Documents;

namespace Retrocore.Tests;

/// <summary>
///  What the dialog that saves a printer's pages, or a serial port's output, suggests and offers.
/// </summary>
[TestClass]
public sealed class DesktopPrinterSaveTests
{
    /// <summary>
    ///  A printer's pages are a PDF with the machine's name until something else is chosen.
    /// </summary>
    [TestMethod]
    public void SuggestsAPdfWithTheMachinesName()
    {
        MachinePane.OutputName("Print Shop Color", PrinterJob.Formats).Should().Be("Print Shop Color.pdf");
        MachinePane.OutputName("Sol-20 v1.3", ["txt", "bin"]).Should().Be("Sol-20 v1.3.txt");
    }

    /// <summary>
    ///  A machine's name that the file system would refuse, or read as a folder, still makes a file's name.
    /// </summary>
    [TestMethod]
    public void SuggestedNameIsOneFile()
    {
        string name = MachinePane.OutputName("Work/Home: IIe", PrinterJob.Formats);
        name.Should().EndWith(".pdf").And.NotContain("/").And.NotContain(":");
    }

    /// <summary>
    ///  A printer that prints pages has them, and a bare port only the bytes that the machine sends.
    /// </summary>
    [TestMethod]
    public void OnlyAPrinterHasPages()
    {
        MachinePane.HasPages(PrinterJob.Formats).Should().BeTrue();
        MachinePane.HasPages(OutputDevice.Printer("Parallel port", "the port").Info.SaveFormats).Should().BeFalse();
    }

    /// <summary>
    ///  Each kind of file is offered by its own name, the usual one first, with its one extension.
    /// </summary>
    [TestMethod]
    public void OffersEachKindOfFileByName()
    {
        MachinePane.OutputFilters(PrinterJob.Formats)
            .Select(filter => $"{filter.Name}: {string.Join(' ', filter.Patterns ?? [])}")
            .Should().Equal("PDF: *.pdf", "Word document: *.docx", "Text: *.txt", "Raw printer data: *.prn");

        MachinePane.OutputFilters(["txt", "bin"]).Select(filter => filter.Name).Should().Equal("Text", "Raw data");
    }
}
