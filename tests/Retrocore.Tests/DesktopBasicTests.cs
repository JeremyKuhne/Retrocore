// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Basic;
using Retrocore.Desktop;
using Retrocore.Hosting;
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

    /// <summary>
    ///  A Spectrum keeps a program that is stored as its prompt starts, when the ROM has still to empty the line to edit,
    ///  at each of the instructions there.
    /// </summary>
    [TestMethod]
    public void ASpectrumKeepsAProgramStoredAsItsPromptStarts()
    {
        for (int later = 0; later < 12; later++)
        {
            (IDebugTarget target, IBasicRuntime basic) = Spectrum();
            RunTo(target, () => target.Processor.ProgramCounter == 0x16B0);
            for (int count = 0; count < later; count++) { RunTo(target, () => true); }
            uint place = target.Processor.ProgramCounter;
            string version = Store(target, basic);
            RunFor(target, 0.1);
            new BasicProgramStore(target, basic, _ => true).Version().Should().Be(version, $"it was at ${place:X4}");
        }
    }

    /// <summary>
    ///  A Spectrum that is busy with a typed command refuses a program, and takes it once the command has ended.
    /// </summary>
    [TestMethod]
    public void ASpectrumBusyWithACommandRefusesAProgram()
    {
        (IDebugTarget target, IBasicRuntime basic) = Spectrum();
        RunFor(target, 2.5);

        // M is PAUSE at the start of a line, and PAUSE 0 waits for a key.
        foreach (char key in "m0\n")
        {
            target.Input.Key(key);
            RunFor(target, 0.3);
        }

        ((Action)(() => Store(target, basic))).Should().Throw<InvalidOperationException>().WithMessage("BASIC is busy*");
        target.Input.Key(' ');
        RunFor(target, 0.5);
        Store(target, basic).Should().NotBe("none");
    }

    /// <summary>
    ///  A Spectrum takes a program as a typed RUN is about to start the one before, which then doesn't run.
    /// </summary>
    [TestMethod]
    public void ASpectrumTakesAProgramAsRunStarts()
    {
        (IDebugTarget target, IBasicRuntime basic) = Spectrum();
        RunFor(target, 2.5);
        Store(target, basic);
        target.Input.Key('r');
        RunFor(target, 0.3);
        target.Input.Key('\n');

        // RunStatement, before BASIC has the program's first line.
        RunTo(target, () => target.Processor.ProgramCounter == 0x1EA1);
        basic.InDirectMode.Should().BeTrue();
        string version = Store(target, basic);
        RunFor(target, 0.5);
        basic.InDirectMode.Should().BeTrue("neither program runs");
        new BasicProgramStore(target, basic, _ => true).Version().Should().Be(version);
    }

    private static (IDebugTarget Target, IBasicRuntime Basic) Spectrum()
    {
        IDebugTarget target = OffMachine.Build(new JsonObject { ["machine"] = "spectrum" });
        return (target, target.Runtimes.OfType<IBasicRuntime>().First());
    }

    private static string Store(IDebugTarget target, IBasicRuntime basic)
    {
        BasicProgram program = BasicProgram.Parse(Loop, basic.Dialect).Program ?? throw new AssertFailedException(Loop);
        BasicProgramStore store = new(target, basic, _ => true);
        store.Store(program);
        return store.Version();
    }

    private static void RunFor(IDebugTarget target, double seconds)
    {
        ulong end = target.MachineTicks + (ulong)(target.MachineHertz * seconds);
        RunTo(target, () => target.MachineTicks >= end);
    }

    // Runs to the end of an instruction where something is so, for at most ten seconds.
    private static void RunTo(IDebugTarget target, Func<bool> passes)
    {
        ulong end = target.MachineTicks + (ulong)(target.MachineHertz * 10);
        do
        {
            target.Processor.StepCycle();
            if (target.MachineTicks > end) { throw new AssertFailedException("The machine didn't come there."); }
        }
        while (!target.Processor.IsInstructionBoundary || !passes());
    }

    private static BasicNow Program(MachineHost host) =>
        host.BasicProgramNow() ?? throw new AssertFailedException("The machine has no BASIC program.");

    private static void Until(MachineHost host, Func<BasicNow?, bool> passes, string what) =>
        SpinWait.SpinUntil(() => passes(host.BasicProgramNow()), TimeSpan.FromSeconds(40)).Should().BeTrue(what);

    private static BasicNow Now(string text) => new("applesoft", "Applesoft", text, $"version of {text}", Runs: false, Problem: null);
}
