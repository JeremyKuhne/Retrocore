// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Avalonia.Input;
using Avalonia.Controls.ApplicationLifetimes;

namespace Retrocore.Desktop;

/// <summary>
///  Walks the editor of the machine's BASIC program through what it does, and saves a picture of it at each step: a
///  program synced, run, stopped and changed while it runs, one changed in the machine, and one changed in both. It checks
///  what comes of each step, and ends the app with exit code 1 when a check fails: <c>--basic-tour folder</c>.
/// </summary>
internal static class BasicTour
{
    private const string First = "10 FOR I=1 TO 10\n20 PRINT \"HELLO\";I\n30 NEXT I\n40 GOTO 10\n";

    /// <summary>
    ///  Starts the tour once the main window has opened.
    /// </summary>
    /// <param name="window">The main window.</param>
    /// <param name="session">The machine, which has a BASIC.</param>
    /// <param name="folder">Where the pictures go.</param>
    /// <param name="desktop">The application, to shut down at the end.</param>
    internal static void Start(
        MainWindow window,
        MachineSession session,
        string folder,
        IClassicDesktopStyleApplicationLifetime desktop)
    {
        window.Opened += async (_, _) =>
        {
            int code = 1;
            try
            {
                await Walk(window, session, Directory.CreateDirectory(folder).FullName);
                code = 0;
            }
            catch (Exception exception) when (exception is TourCheckException or IOException or InvalidOperationException)
            {
                Console.Error.WriteLine(exception.Message);
            }

            desktop.Shutdown(code);
        };
    }

    private static async Task Walk(MainWindow main, MachineSession session, string folder)
    {
        BasicWindow window = main.ShowBasic() ?? throw new TourCheckException("The machine has no BASIC.");
        void Shot(string name) => MediaTour.Save(window, Path.Join(folder, name + ".png"));
        async Task Expect(Func<bool> passes, string what)
        {
            for (int wait = 0; !passes() && wait < 100; wait++) { await Task.Delay(100); }
            if (passes())
            {
                Console.WriteLine($"ok: {what}");
                return;
            }

            Shot("failed");
            MediaTour.Save(main, Path.Join(folder, "failed-machine.png"));
            throw new TourCheckException($"Not so: {what}. The window says: {window.State}");
        }

        MachineHost host = session.Host;
        if (host.KeyMapName.StartsWith("trs80", StringComparison.Ordinal))
        {
            // The answers to a Model III's Cass? and Memory Size?; a Model I asks the second alone.
            await Task.Delay(2000);
            host.Type("\n");
            await Task.Delay(1000);
            host.Type("\n");
        }

        if (host.KeyMapName == "ti99-4a")
        {
            // Any key at the title, and 1 for TI BASIC.
            await Task.Delay(3000);
            host.Type(" ");
            await Task.Delay(1500);
            host.Type("1");
        }

        await Expect(() => host.BasicProgramNow() is { Runs: false, Problem: null }, "BASIC starts");
        await Task.Delay(1000);
        MediaTour.Save(main, Path.Join(folder, "b00-machine.png"));
        window.Text = "10 ";
        window.TypeAtEnd("PRIN");
        await Task.Delay(300);
        window.PressInProgram(Key.Tab);
        await Expect(() => window.Text == "10 PRINT", $"Tab takes a suggestion [{window.Text}]");
        window.Text = "10 ";
        window.TypeAtEnd("PRIN");
        await Task.Delay(300);
        window.PressInProgram(Key.Enter);
        await Expect(() => window.Text.ReplaceLineEndings("\n") == "10 PRIN\n", $"Return starts a line [{window.Text}]");
        window.Text = "10 ";
        window.TypeAtEnd("GO");
        await Task.Delay(300);
        window.PressInProgram(Key.Down);
        window.PressInProgram(Key.Enter);
        await Expect(() => window.Text is "10 GOTO" or "10 GOSUB", $"Return takes one chosen with the arrows [{window.Text}]");
        window.Text = "10 ";
        window.TypeAtEnd("O");
        await Task.Delay(300);
        IReadOnlyList<string> starting = window.Suggestions;
        await Expect(() => starting.Count > 0 && starting.All(item => item[0] == 'O'), "only its starts are suggested");
        window.Suggest(isAsked: true);
        await Expect(() => window.Suggestions.Contains("GOTO"), "asking finds it inside words too");
        window.Text = "10 ";
        window.TypeAtEnd("GO");
        await Task.Delay(300);
        window.PressInProgram(Key.Down);
        window.TypeAtEnd("S");
        await Task.Delay(300);
        window.PressInProgram(Key.Enter);
        await Expect(() => window.Text.ReplaceLineEndings("\n") == "10 GOS\n", "typing on forgets the arrows' choice");
        window.Text = "10IFA=1THEN ";
        window.TypeAtEnd("PRX");
        await Expect(() => window.Suggestions.Count == 0, "nothing fits PRX");
        window.PressInProgram(Key.Back);
        window.TypeAtEnd("I");
        await Expect(() => window.Suggestions.Contains("PRINT"), "a word corrected after THEN is suggested");
        window.PressInProgram(Key.Home);
        await Expect(() => window.Suggestions.Count == 0, "Home leaves the list");
        window.Text = "";
        window.TypeAtEnd("1");
        await Expect(() => window.Suggestions.Count == 0, "a line's own number suggests nothing");
        window.TypeAtEnd("0 PR");
        await Task.Delay(300);
        window.PressInProgram(Key.Escape);
        window.TypeAtEnd("I");
        await Expect(() => window.Suggestions.Count == 0, "Escape ends it for the word");
        for (int count = 0; count < 3; count++) { window.PressInProgram(Key.Back); }
        window.TypeAtEnd("GO");
        await Expect(() => window.Suggestions.Contains("GOTO"), "but not for the next");
        window.Text = "10END\n20GOTO";
        window.TypeAtEnd("1");
        await Expect(() => window.Suggestions is ["10"], "a line is suggested with no space before it");
        window.SuggestButton.Press();
        window.Text = "10 ";
        window.TypeAtEnd("PR");
        await Expect(() => window.Suggestions.Count == 0 && !window.SuggestButton.Down, "the wand turns it off");
        window.Suggest(isAsked: true);
        await Expect(() => window.Suggestions.Contains("PRINT"), "asking still works");
        window.SuggestButton.Press();
        window.Text = "10 A=1\n20 ";
        window.TypeAtEnd("PR");
        await Expect(() => window.Suggestions.Contains("PRINT"), "a word begun is suggested");
        await Task.Delay(1500);
        window.TypeAtEnd("INT A\n30 GOTO 1");
        await Expect(() => window.Suggestions.Contains("10"), "the program's lines are suggested after GOTO");
        await Task.Delay(1500);
        window.TypeAtEnd(" ");
        await Expect(() => window.Suggestions.Count == 0, "a space ends it");
        window.Text = First;
        await Expect(() => window.State == "Not in the machine yet", "what is written isn't in the machine");
        Shot("b01-written");
        await Expect(() => window.Sync() && window.State == "Same as the machine", "Sync puts it there");
        window.Run();
        await Expect(() => host.BasicProgramNow() is { Runs: true }, "Run runs it");
        await Task.Delay(1000);
        Shot("b02-runs");
        window.Text = window.Text.Replace("HELLO", "THERE", StringComparison.Ordinal);
        await Expect(() => window.Sync() && host.BasicProgramNow()?.Text.Contains("THERE") == true, "Sync changes it as it runs");
        await Expect(() => host.BasicProgramNow() is { Runs: false }, "and stops it");
        window.Run();
        await Expect(() => host.BasicProgramNow() is { Runs: true }, "it runs again");
        await Task.Delay(1000);
        window.Stop();
        await Expect(() => host.BasicProgramNow() is { Runs: false }, "Stop stops it");
        await Task.Delay(500);
        if (host.KeyMapName is not ("spectrum" or "zx81"))
        {
            await Conflict();
        }

        window.Text = "10 PRINT \"MINE\"\n99999 PRINT \"NO LINE\"\n";
        await Expect(() => !window.Sync(), "a program with an error isn't put there");
        await Task.Delay(500);
        Shot("b06-error");

        // Not on the machines whose keys are BASIC's words.
        async Task Conflict()
        {
            host.Type("40 END\n");
            await Expect(() => window.Text.Contains("40 END", StringComparison.Ordinal), "a line typed in the machine shows here");
            MediaTour.Save(main, Path.Join(folder, "b03-machine.png"));
            host.Type("50 END\n");
            window.Text = window.Text.Replace("THERE", "MINE", StringComparison.Ordinal);
            await Expect(() => window.State == "Changed here and in the machine", "changes in both are a conflict");
            Shot("b04-conflict");
            window.ShowDifferences(show: true);
            await Task.Delay(500);
            Shot("b05-compare");
            window.KeepMine();
            await Expect(() => window.State == "Same as the machine" && host.BasicProgramNow()?.Text.Contains("50") == false, "Keep Mine wins");
        }
    }
}
