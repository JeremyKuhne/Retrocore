// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Desktop;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Tests for the Desktop's editor of the BASIC program in the machine: what it does as either side changes, and the
///  machine's part.
/// </summary>
[TestClass]
public sealed class DesktopBasicTests
{
    private const string Loop = "10 PRINT \"HELLO\"\n20 GOTO 10\n";

    /// <summary>
    ///  The editor follows the machine's program until somebody writes in it.
    /// </summary>
    [TestMethod]
    public void TheEditorFollowsTheMachine()
    {
        BasicSync sync = new();
        BasicNow first = Now("10 END\n");
        sync.Look(first, "").Should().BeTrue();
        sync.Take(first);
        sync.Look(first, first.Text).Should().BeFalse("nothing changed");

        BasicNow second = Now("20 END\n");
        sync.Look(second, first.Text).Should().BeTrue();
        sync.Take(second);
        sync.Look(Now(""), second.Text).Should().BeTrue("nobody wrote it here, so NEW clears it here too");
        sync.IsEdited.Should().BeFalse();
    }

    /// <summary>
    ///  Changes on one side are kept, and on both are a conflict, until both are the same again.
    /// </summary>
    [TestMethod]
    public void ChangesOnBothSidesAreAConflict()
    {
        BasicSync sync = new();
        BasicNow first = Now("10 END\n");
        sync.Take(first);
        sync.Edited("10 STOP\n");
        sync.IsEdited.Should().BeTrue();
        sync.IsConflict.Should().BeFalse();

        BasicNow second = Now("20 END\n");
        sync.Look(second, "10 STOP\n").Should().BeFalse("what is written here isn't replaced");
        sync.IsConflict.Should().BeTrue();
        sync.Known.Should().BeNull("the machine's text is needed for the answer");

        sync.Look(first, "10 STOP\n").Should().BeFalse();
        sync.IsConflict.Should().BeFalse("the machine has what it had");

        sync.Look(second, "10 STOP\n");
        sync.Stored("mine", "10 STOP\n", "10 STOP\n");
        sync.IsEdited.Should().BeFalse();
        sync.IsConflict.Should().BeFalse();
        sync.Known.Should().Be("mine");

        sync.Edited("30 END\n");
        sync.Look(Now("30 END\n"), "30 END\n").Should().BeFalse();
        sync.IsEdited.Should().BeFalse("the same was typed in both");
    }

    /// <summary>
    ///  What was written here outlasts NEW, a reset and another machine.
    /// </summary>
    [TestMethod]
    public void OwnTextOutlastsTheMachines()
    {
        BasicSync sync = new();
        sync.Take(Now(""));
        sync.Edited("10 END\n");
        sync.Stored("mine", "10 END\n", "10 END\n");
        sync.Look(Now(""), "10 END\n").Should().BeFalse();
        sync.IsEdited.Should().BeTrue("the editor has the only copy");
        sync.IsConflict.Should().BeFalse();

        sync.Stored("mine", "10 END\n", "10 END\n");
        sync.Forget("10 END\n");
        sync.IsEdited.Should().BeTrue();
        sync.Known.Should().BeNull();
    }

    /// <summary>
    ///  A line typed in the machine leaves the program one written here; another program loaded there doesn't.
    /// </summary>
    [TestMethod]
    public void AProgramLoadedIsNotOwnText()
    {
        BasicSync sync = new();
        sync.Take(Now(""));
        sync.Edited("10 END\n");
        sync.Stored("mine", "10 END\n", "10 END\n");
        sync.Take(Now("10 END\n20 END\n"));
        sync.Look(Now(""), "10 END\n20 END\n").Should().BeFalse("some of it was written here");
        sync.IsEdited.Should().BeTrue();

        sync.Stored("mine", "10 end\r\n", "10 END\n");
        sync.Take(Now("10 END\n20 END\n"));
        sync.Look(Now(""), "10 END\n20 END\n").Should().BeFalse("BASIC lists what was written its own way");

        sync.Stored("mine", "10 END\n", "10 END\n");
        sync.Take(Now("5 REM LOADED\n"));
        sync.Look(Now(""), "5 REM LOADED\n").Should().BeTrue("the machine's own program is gone");
    }

    /// <summary>
    ///  A program with a problem in the machine changes nothing here.
    /// </summary>
    [TestMethod]
    public void AProblemChangesNothing()
    {
        BasicSync sync = new();
        sync.Take(Now("10 END\n"));
        sync.Look(Now("") with { Problem = "away" }, "10 END\n").Should().BeFalse();
        sync.IsEdited.Should().BeFalse();
    }

    /// <summary>
    ///  A program is stored, run, replaced as it runs, and stopped, on BASICs of several families; once stopped it isn't
    ///  said to run, though Microsoft's keep the line it stopped in.
    /// </summary>
    /// <param name="machine">The machine option.</param>
    [TestMethod]
    [Timeout(240_000)]
    [DataRow("apple2")]
    [DataRow("c64")]
    [DataRow("coco")]
    [DataRow("bbc")]
    [DataRow("spectrum")]
    [DataRow("msx")]
    public void AProgramIsStoredRunAndStopped(string machine)
    {
        using MachineSession session = new(new JsonObject { ["machine"] = machine }, DesktopSettings.Load(path: null));
        MachineHost host = session.Host;
        host.HasBasic.Should().BeTrue();
        host.BasicProgramNow().Should().BeNull("it is off");
        host.Speed = 0;
        host.Start();
        Until(host, now => now is { Runs: false, Problem: null }, "BASIC starts");

        string? version = host.StoreBasic(Loop, out IReadOnlyList<BasicDiagnostic> problems);
        version.Should().NotBeNull();
        problems.Should().BeEmpty();
        Program(host).Version.Should().Be(version);
        host.BasicProgramNow(version)?.Text.Should().BeEmpty("the caller has it");

        host.RunBasic();
        Until(host, now => now is { Runs: true }, "it runs");
        host.StoreBasic(Loop.Replace("HELLO", "THERE", StringComparison.Ordinal), out _).Should().NotBeNull();
        Program(host).Text.Should().Contain("THERE");
        Program(host).Runs.Should().BeFalse("a program that is replaced stops");

        host.RunBasic();
        Until(host, now => now is { Runs: true }, "it runs again");
        host.StopBasic();
        if (!SpinWait.SpinUntil(() => host.BasicProgramNow() is { Runs: false }, TimeSpan.FromSeconds(5)))
        {
            // A program can miss a key, which the window presses again too.
            host.StopBasic();
        }

        Until(host, now => now is { Runs: false }, "it stops");

        host.StoreBasic("99999 END\n", out problems).Should().BeNull();
        problems.Should().NotBeEmpty();
        Program(host).Text.Should().Contain("THERE", "a program with an error changes nothing");
    }

    private static BasicNow Program(MachineHost host) =>
        host.BasicProgramNow() ?? throw new AssertFailedException("The machine has no BASIC program.");

    private static void Until(MachineHost host, Func<BasicNow?, bool> passes, string what) =>
        SpinWait.SpinUntil(() => passes(host.BasicProgramNow()), TimeSpan.FromSeconds(40)).Should().BeTrue(what);

    private static BasicNow Now(string text) => new("applesoft", "AppleSoft", text, $"version of {text}", Runs: false, Problem: null);
}
