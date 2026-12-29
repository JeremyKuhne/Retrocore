// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Input;
using Avalonia.Layout;
using Avalonia.Media;
using Avalonia.Media.Imaging;
using Avalonia.Threading;
using Avalonia.VisualTree;
using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;

namespace Retrocore.Desktop;

/// <summary>
///  Edits how a release starts, over the media library: the machine and its settings, what is in its drives, and what is
///  typed; and tries it.
/// </summary>
internal sealed class StartupView : Grid
{
    private const double SideWidth = 300;
    private const double LabelWidth = 118;

    // The settings that are the user's own where a start has none.
    private static readonly string[] s_usual = ["diskSpeed", "tapeSpeed"];

    private static readonly (StartupRowKind Kind, string Text, string Example)[] s_kinds =
    [
        (StartupRowKind.Prompt, "Wait for prompt", "Such as READY."),
        (StartupRowKind.Screen, "Wait for text", "Text that the screen shows"),
        (StartupRowKind.Seconds, "Wait seconds", "Such as 2"),
        (StartupRowKind.Line, "Type a line", "Enter is pressed after it"),
        (StartupRowKind.Keys, "Type keys", "↵ stands for Enter")
    ];

    private readonly StartupRelease _release;
    private readonly List<JsonObject> _starts;
    private readonly string _were;
    private readonly StackPanel _tabs = new()
    {
        Orientation = Orientation.Horizontal,
        Spacing = 6,
        Margin = new Thickness(0, 0, 0, 12)
    };

    private readonly StackPanel _form = new() { Margin = new Thickness(16, 0, 16, 16) };
    private readonly TextBlock _problem = Label(12, Palette.Error);
    private readonly TextBlock _said = Label(12, Palette.Dim);
    private readonly Border _screen = new()
    {
        MinHeight = 170,
        CornerRadius = new CornerRadius(4),
        Background = Brushes.Black
    };

    private readonly FlatButton _save = FlatButton.Text("Save", primary: true, "Save (Ctrl+S)");
    private readonly FlatButton _test = FlatButton.Text("Test", primary: false, "Start it without a window, on copies of the images, and show the screen");
    private readonly FlatButton _stop = FlatButton.Text("Stop", primary: false, "Stop the test");
    private readonly FlatButton _picture = FlatButton.Text("Use as Screenshot", primary: false, "Keep the picture with the title");
    private int _at;
    private byte[]? _png;
    private JsonObject? _tested;
    private string? _testedAs;

    /// <summary>
    ///  Makes the view.
    /// </summary>
    /// <param name="release">The release.</param>
    /// <param name="name">The title's name with the release's.</param>
    internal StartupView(StartupRelease release, string name)
    {
        _release = release;
        _starts = [.. LibraryTitles.Starts(release.Release).Select(start => (JsonObject)start.DeepClone())];
        if (_starts.Count == 0) { _starts.Add(Another("Start")); }
        _were = Text(_starts);

        FlatButton back = FlatButton.Icon("arrow-left", "Back (Escape)");
        back.Click += (_, _) => CancelAsked?.Invoke(this, EventArgs.Empty);
        TextBlock heading = Label(18, Palette.Text);
        heading.Text = "Startup";
        TextBlock of = Label(13, Palette.Dim);
        of.Text = name;
        of.Margin = new Thickness(2, 3, 0, 0);
        StackPanel head = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            Margin = new Thickness(12),
            Children = { back, heading, of }
        };

        _problem.TextWrapping = _said.TextWrapping = TextWrapping.Wrap;
        FlatButton cancel = FlatButton.Text("Cancel", primary: false, "Cancel (Escape)");
        cancel.Click += (_, _) => CancelAsked?.Invoke(this, EventArgs.Empty);
        _save.Click += (_, _) => Save();
        _test.Click += (_, _) =>
        {
            _tested = _starts[_at];
            _testedAs = Tried(_tested);

            // The picture of the test before is not of this one, which may show none.
            _png = null;
            ShowPicture();
            BlockPicture();
            TestAsked?.Invoke(this, _tested);
        };

        _stop.Click += (_, _) => StopAsked?.Invoke(this, EventArgs.Empty);
        _stop.IsVisible = false;
        _picture.Click += (_, _) =>
        {
            if (_png is { } png) { PictureAsked?.Invoke(this, png); }
        };

        Panel either = new() { Children = { _test, _stop } };
        StackPanel tests = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            Children = { either, _picture }
        };

        ViewSection test = new("Test", new StackPanel
        {
            Spacing = 10,
            Margin = new Thickness(8, 6, 12, 8),
            Children = { _screen, _said, tests }
        });

        StackPanel buttons = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 8,
            Margin = new Thickness(8, 12, 12, 8),
            Children = { _save, cancel }
        };

        Border side = new Border
        {
            Width = SideWidth,
            BorderThickness = new Thickness(1, 0, 0, 0),
            Child = new StackPanel
            {
                Children =
                {
                    buttons,
                    new Border { Margin = new Thickness(8, 0, 12, 4), Child = _problem },
                    test
                }
            }
        }.Themed(Border.BackgroundProperty, Palette.SideBar).Themed(Border.BorderBrushProperty, Palette.Border);

        DockPanel main = new();
        DockPanel.SetDock(head, Dock.Top);
        main.Children.AddRange([head, new ScrollViewer { Content = _form }]);
        ColumnDefinitions = ColumnDefinitions.Parse("*,Auto");
        SetColumn(side, 1);
        Children.AddRange([main, side]);
        this.Themed(BackgroundProperty, Palette.Editor);
        KeyboardNavigation.SetTabNavigation(this, KeyboardNavigationMode.Cycle);
        Focusable = true;
        AutomationProperties.SetName(this, $"Startup of {name}");
        KeyDown += OnKey;
        _said.Text = "Not tested yet.";
        _picture.Blocked = "Test it first";
        Fill();
    }

    /// <summary>
    ///  Raised to keep the release's starts; none for what Retrocore chooses.
    /// </summary>
    internal event EventHandler<IReadOnlyList<JsonObject>>? SaveAsked;

    /// <summary>
    ///  Raised to close the view.
    /// </summary>
    internal event EventHandler? CancelAsked;

    /// <summary>
    ///  Raised to try a start.
    /// </summary>
    internal event EventHandler<JsonObject>? TestAsked;

    /// <summary>
    ///  Raised to stop the test.
    /// </summary>
    internal event EventHandler? StopAsked;

    /// <summary>
    ///  Raised to keep the test's picture with the title.
    /// </summary>
    internal event EventHandler<byte[]>? PictureAsked;

    /// <summary>
    ///  Gets whether something was changed, which closing loses.
    /// </summary>
    internal bool IsChanged => Text(_starts) != _were;

    /// <summary>
    ///  Closes it, once it is asked whether to lose what was changed.
    /// </summary>
    internal void Close() => CancelAsked?.Invoke(this, EventArgs.Empty);

    /// <summary>
    ///  Takes the keyboard from what is under it, so that Escape cancels.
    /// </summary>
    internal void TakeFocus() => Dispatcher.UIThread.Post(() => Focus(), DispatcherPriority.Input);

    /// <summary>
    ///  Says that the test runs, or what came of it.
    /// </summary>
    /// <param name="running">Whether it runs.</param>
    /// <param name="run">What came of it, or null.</param>
    /// <param name="png">Its picture, or null when the machine shows none.</param>
    /// <param name="problem">Why it could not start, or null.</param>
    internal void ShowTest(bool running, HeadlessRun? run = null, byte[]? png = null, string? problem = null)
    {
        _test.IsVisible = !running;
        _stop.IsVisible = running;
        if (!running && _tested is null) { return; }
        if (running) { _said.Text = "Running…"; }
        else if (run is not null)
        {
            string result = run.Problem ?? (_tested?[StartupScript.Option] is null ? "It ran." : "The script is done.");
            _said.Text = $"{result} This is the screen after {run.Seconds:0} seconds of the machine's time.";
            _png = png;
            ShowPicture();
        }
        else if (problem is not null) { _said.Text = problem; }

        _said.Themed(TextBlock.ForegroundProperty, run?.Problem is null && problem is null ? Palette.Dim : Palette.Error);
        BlockPicture();
    }

    private void ShowPicture()
    {
        Bitmap? before = (_screen.Child as Image)?.Source as Bitmap;
        _screen.Child = null;
        before?.Dispose();
        if (_png is null) { return; }
        using MemoryStream stream = new(_png);
        _screen.Child = new Image { Source = new Bitmap(stream) };
    }

    // The picture is of the start as it was tried.
    private void BlockPicture() => _picture.Blocked = _png is null
        ? "Test it first"
        : _tested is not null && Tried(_tested) != _testedAs ? "Test it again, as it was changed since" : null;

    // What a test depends on, which is all but the words about it.
    private static string Tried(JsonObject start)
    {
        JsonObject tried = (JsonObject)start.DeepClone();
        foreach (string word in (string[])["name", "notes", "sources"]) { tried.Remove(word); }
        return tried.ToJsonString();
    }

    private static string Text(List<JsonObject> starts) => string.Join("\n", starts.Select(start => start.ToJsonString()));

    private static JsonObject Another(string name) => new() { ["id"] = LibraryTitles.NewId(), ["name"] = name };

    private void OnKey(object? sender, KeyEventArgs e)
    {
        if (e is { Key: Key.Escape, KeyModifiers: KeyModifiers.None })
        {
            CancelAsked?.Invoke(this, EventArgs.Empty);
        }
        else if (e is { Key: Key.S, KeyModifiers: KeyModifiers.Control }) { Save(); }
        else { return; }
        e.Handled = true;
    }

    private void Save()
    {
        Check();
        if (_save.Blocked is not null) { return; }

        // One start that says nothing is what Retrocore chooses, which needs none.
        bool saysNothing = _starts is [{ Count: 2 } only] && LibraryTitles.Text(only, "name") == "Start";
        SaveAsked?.Invoke(this, saysNothing ? [] : [.. _starts.Select(start => (JsonObject)start.DeepClone())]);
    }

    // Whether what is typed can be, which is said beside the buttons.
    private void Check()
    {
        string? why = _starts.Select(ProblemOf).FirstOrDefault(problem => problem is not null);
        _problem.Text = why;
        _problem.IsVisible = why is not null;
        _save.Blocked = why;
        _test.Blocked = ProblemOf(_starts[_at]);
        BlockPicture();
    }

    private string? ProblemOf(JsonObject start)
    {
        string name = LibraryTitles.Text(start, "name") ?? "";
        if (name.Length == 0) { return "Each start must have a name."; }
        if (_starts.Count(each => string.Equals(LibraryTitles.Text(each, "name"), name, StringComparison.OrdinalIgnoreCase)) > 1)
        {
            return $"Two starts are named {name}.";
        }

        if (_release.MachineOf(start) is not { } machine)
        {
            return start["machine"] is null && start["settings"] is null && start[StartupScript.Option] is null
                ? null
                : $"Choose the computer for {name}.";
        }

        try
        {
            LibraryStart.Configure(machine, MachineCatalog.Configuration(machine), start);
            return null;
        }
        catch (ArgumentException exception)
        {
            return exception.Message;
        }
    }

    // A person's own value has no source to review.
    private void Give(string key, JsonNode? value)
    {
        LibraryEditor.Give(_starts[_at], key, value, source: null);
        Check();
    }

    // Shows the start chosen. The control that had the keyboard is made again, so the new one of its name gets it.
    private void Fill()
    {
        string? focused = TopLevel.GetTopLevel(this)?.FocusManager?.GetFocusedElement() is Control { } had && this.IsVisualAncestorOf(had)
            ? AutomationProperties.GetName(had)
            : null;

        // A test is of one start.
        if (_tested is not null && _tested != _starts[_at])
        {
            (_tested, _png) = (null, null);
            ShowPicture();
            _said.Text = "Not tested yet.";
            _said.Themed(TextBlock.ForegroundProperty, Palette.Dim);
        }

        ShowTabs();
        JsonObject start = _starts[_at];
        CatalogMachine? machine = _release.MachineOf(start);
        Grid across = new() { ColumnDefinitions = ColumnDefinitions.Parse("*,12,*") };
        StackPanel left = Section("MACHINE", MachineRows(start, machine));
        StackPanel right = Section("SPEED AND NOTES", SpeedRows(start, machine));
        SetColumn(right, 2);
        across.Children.AddRange([left, right]);
        _form.Children.Clear();
        _form.Children.AddRange([_tabs, across, Loading(start, machine)]);
        Check();
        if (focused is null) { return; }
        Dispatcher.UIThread.Post(
            () => _form.GetVisualDescendants().OfType<Control>().FirstOrDefault(each => each.Focusable && AutomationProperties.GetName(each) == focused)?.Focus(),
            DispatcherPriority.Input);
    }

    private void ShowTabs()
    {
        _tabs.Children.Clear();
        for (int index = 0; index < _starts.Count; index++)
        {
            int at = index;
            FlatButton tab = FlatButton.Text(LibraryTitles.Text(_starts[index], "name") ?? "", primary: index == _at);
            tab.Click += (_, _) =>
            {
                _at = at;
                Fill();
            };

            _tabs.Children.Add(tab);
        }

        FlatButton another = FlatButton.Text("Add Another", primary: false, "Another way to start the release, such as its level editor");
        another.Click += (_, _) =>
        {
            int number = _starts.Count + 1;
            while (_starts.Any(start => LibraryTitles.Text(start, "name") == $"Start {number}")) { number++; }
            _starts.Add(Another($"Start {number}"));
            _at = _starts.Count - 1;
            Fill();
        };

        FlatButton remove = FlatButton.Text("Remove", primary: false, "Take this way to start out");
        remove.Blocked = _starts.Count == 1 ? "A release always has one way to start" : null;
        remove.Click += (_, _) =>
        {
            _starts.RemoveAt(_at);
            _at = Math.Min(_at, _starts.Count - 1);
            Fill();
        };

        _tabs.Children.AddRange([another, remove]);
    }

    private List<Control> MachineRows(JsonObject start, CatalogMachine? machine)
    {
        List<Control> rows = [Row("Name", Box("Name", LibraryTitles.Text(start, "name"), "Such as Level editor", typed =>
        {
            Give("name", typed.Trim());
            if (_tabs.Children[_at] is FlatButton { Child: TextBlock label })
            {
                label.Text = typed.Trim();
            }

        }))];

        // The machine that is named shows even where its image is none it takes.
        string[] images = [.. LibraryTitles.Texts(start["images"])];
        StartupImage? first = images.Length == 0 ? _release.First : _release.ImageOf(images[0]);
        string? named = LibraryTitles.Text(start, "machine");
        IReadOnlyList<CatalogMachine> takes = first?.Machines ?? [];
        List<CatalogMachine> machines = [.. takes.Count != 0 ? takes : MachineCatalog.Machines];
        if (named is not null && MachineCatalog.ById(named) is { } its && !machines.Contains(its))
        {
            machines.Insert(0, its);
        }

        rows.Add(Row("Computer", Choice(
            "Computer",
            [first?.Likely is { } likely ? $"Automatic: {likely.Label}" : "Automatic", .. machines.Select(each => each.Label)],
            named is null ? 0 : machines.FindIndex(each => string.Equals(each.Id, named, StringComparison.OrdinalIgnoreCase)) + 1,
            index =>
            {
                Give("machine", index == 0 ? null : machines[index - 1].Id);
                DropOthers(start);
                Fill();
            })));

        // A drive for each image named and one more, up to the release's.
        for (int drive = 0; drive < Math.Clamp(images.Length + 1, Math.Min(2, _release.Images.Count), Math.Max(1, _release.Images.Count)); drive++)
        {
            int at = drive;
            string name = drive == 0 ? "First drive" : drive == 1 ? "Second drive" : $"Drive {drive + 1}";
            string none = drive > 0 ? "Empty" : _release.First is { } chosen ? $"Automatic: {chosen.Name}" : "Automatic";
            rows.Add(Row(name, Choice(
                name,
                [none, .. _release.Images.Select(image => image.Name)],
                drive < images.Length ? _release.Images.ToList().FindIndex(image => string.Equals(image.Id, images[at], StringComparison.OrdinalIgnoreCase)) + 1 : 0,
                index =>
                {
                    List<string> now = [.. images.Take(at)];
                    if (now.Count < at && _release.First is { } before) { now.Add(before.Id); }
                    if (index != 0)
                    {
                        now.Add(_release.Images[index - 1].Id);
                        now.AddRange(images.Skip(at + 1));
                    }

                    Give("images", now.Count == 0 ? null : new JsonArray([.. now.Select(id => (JsonNode)id)]));

                    // Another image can be for another machine.
                    DropOthers(start);
                    Fill();
                })));
        }

        if (machine is null) { return rows; }
        JsonObject configuration = ConfigurationOf(machine, start);
        rows.AddRange(LibraryStart.Settings(machine)
            .Where(choice => !IsSpeed(choice) && (MachineCatalog.IsForPrinter(choice, configuration) || start["settings"]?[choice.Option] is not null))
            .Select(choice => Setting(start, choice)));

        return rows;
    }

    private List<Control> SpeedRows(JsonObject start, CatalogMachine? machine)
    {
        List<Control> rows = machine is null
            ? []
            : [.. LibraryStart.Settings(machine).Where(IsSpeed).Select(choice => Setting(start, choice))];

        rows.Add(Row("Notes", Box("Notes", LibraryTitles.Text(start, "notes"), "Such as why it needs a setting", typed =>
            Give("notes", typed.Trim() is { Length: > 0 } text ? text : null))));

        return rows;
    }

    private static bool IsSpeed(MachineChoice choice) => choice.Option is "speed" or "diskSpeed" or "tapeSpeed" or "sound";

    private static JsonObject ConfigurationOf(CatalogMachine machine, JsonObject start)
    {
        JsonObject plain = MachineCatalog.Configuration(machine);
        try
        {
            JsonObject only = new() { ["settings"] = start["settings"]?.DeepClone() };
            return LibraryStart.Configure(machine, plain, only).Configuration;
        }
        catch (ArgumentException)
        {
            return plain;
        }
    }

    // Settings that the machine now chosen has none of go with the machine that had them.
    private void DropOthers(JsonObject start)
    {
        if (start["settings"] is not JsonObject had || _release.MachineOf(start) is not { } machine)
        {
            return;
        }

        JsonObject settings = (JsonObject)had.DeepClone();
        foreach ((string option, JsonNode? value) in had)
        {
            try
            {
                LibraryStart.Setting(machine, option, value);
            }
            catch (ArgumentException)
            {
                settings.Remove(option);
            }
        }

        Give("settings", settings.Count == 0 ? null : settings);
    }

    private Grid Setting(JsonObject start, MachineChoice choice)
    {
        string? now = start["settings"]?[choice.Option]?.ToString();
        ChoiceValue? usual = choice.Values.FirstOrDefault(value => Equals(value.Value, choice.Default));
        string unset = s_usual.Contains(choice.Option) ? "Your usual" : usual is null ? "Not set" : $"Not set: {usual.Label}";
        int at = choice.Values.ToList().FindIndex(value => string.Equals(MachineCatalog.Node(value.Value).ToString(), now, StringComparison.OrdinalIgnoreCase));
        return Row(choice.Label, Choice(choice.Label, [unset, .. choice.Values.Select(value => value.Label)], now is null ? 0 : at + 1, index =>
        {
            JsonObject settings = start["settings"]?.DeepClone() as JsonObject ?? [];
            settings.Remove(choice.Option);
            if (index != 0)
            {
                settings[choice.Option] = MachineCatalog.Node(choice.Values[index - 1].Value);
            }

            Give("settings", settings.Count == 0 ? null : settings);

            // A printer has settings of its own.
            if (choice.Option.Contains("rinter", StringComparison.Ordinal)) { Fill(); }
        }));
    }

    // How the software loads: by itself, with lines typed at the prompt, or in steps.
    private StackPanel Loading(JsonObject start, CatalogMachine? machine)
    {
        JsonObject? startup = start[StartupScript.Option] as JsonObject;
        int mode = startup is null ? 0 : startup.ContainsKey("type") ? 1 : 2;
        StackPanel modes = new()
        {
            Orientation = Orientation.Horizontal,
            Spacing = 1,
            Margin = new Thickness(0, 0, 0, 8)
        };

        List<StartupRow> rows = StartupRow.Read(startup);
        modes.Children.AddRange([Mode("Automatic", 0), Mode("Type Commands", 1), Mode("Steps", 2)]);

        // A machine with no one prompt can only have steps, which say what to wait for.
        if (machine is not null && !HasPrompt(machine))
        {
            ((FlatButton)modes.Children[1]).Blocked = $"{machine.Label} has no one prompt. Use Steps.";
        }

        StackPanel section = new()
        {
            Margin = new Thickness(0, 14, 0, 0),
            Children = { Caption("LOADING"), modes }
        };

        TextBlock note = Label(12, Palette.Dim);
        note.TextWrapping = TextWrapping.Wrap;
        note.Margin = new Thickness(0, 6, 0, 0);
        if (mode == 0)
        {
            note.Text = "The software starts by itself, or Retrocore types the load command that the disk or tape needs.";
            section.Children.Add(note);
            return section;
        }

        if (mode == 1)
        {
            TextBox lines = Box("Commands", string.Join("\n", rows.Select(row => row.Text)), "A command on each line", typed =>
            {
                string[] each = [.. typed.ReplaceLineEndings("\n").Split('\n').Select(line => line.TrimEnd()).Where(line => line.Length != 0)];
                JsonArray commands = [.. each.Select(line => (JsonNode)line)];
                Give(StartupScript.Option, new JsonObject { ["type"] = commands });
            });

            lines.AcceptsReturn = true;
            lines.Height = double.NaN;
            lines.MaxHeight = double.PositiveInfinity;
            lines.MinHeight = 80;
            lines.VerticalContentAlignment = VerticalAlignment.Top;
            lines.FontFamily = s_fixed;
            note.Text = "Each line is typed once the machine is ready for a command. Typing on the machine yourself stops it.";
            section.Children.AddRange([lines, note]);
            return section;
        }

        StackPanel list = new();
        for (int index = 0; index < rows.Count; index++) { list.Children.Add(StepRow(rows, index)); }
        Border box = RowBox.Around(list);
        box.Margin = new Thickness(0, 0, 0, 8);
        FlatButton add = FlatButton.Text("Add Step", primary: false);
        add.HorizontalAlignment = HorizontalAlignment.Left;
        add.Click += (_, _) =>
        {
            // After a wait comes something to type, and after that another wait.
            bool waits = rows.LastOrDefault()?.Kind is StartupRowKind.Prompt or StartupRowKind.Screen or StartupRowKind.Seconds;
            rows.Add(waits ? new(StartupRowKind.Line, "") : new(StartupRowKind.Prompt, PromptOf(machine)));
            Script(rows);
        };

        note.Text = "The steps go one after another. Typing on the machine yourself stops them.";
        section.Children.AddRange([box, add, note]);
        return section;

        FlatButton Mode(string text, int of)
        {
            FlatButton button = FlatButton.Text(text, primary: of == mode);
            button.Click += (_, _) =>
            {
                if (of == mode) { return; }

                // As they are now: what is typed goes in the start, and not in the rows that were shown.
                List<StartupRow> rows = StartupRow.Read(start[StartupScript.Option] as JsonObject);

                // Lines and steps become each other, as far as they can.
                if (of == 0)
                {
                    Give(StartupScript.Option, value: null);
                    Fill();
                    return;
                }

                if (of == 1)
                {
                    JsonArray lines = [.. rows.Where(row => row.Kind is StartupRowKind.Line).Select(row => (JsonNode)row.Text)];
                    Give(StartupScript.Option, new JsonObject { ["type"] = lines });
                    Fill();
                    return;
                }

                StartupRow prompt = new(StartupRowKind.Prompt, PromptOf(machine));
                List<StartupRow> steps = [.. rows.SelectMany(row => (StartupRow[])[prompt, row])];
                if (steps.Count == 0)
                {
                    steps.AddRange([prompt, new(StartupRowKind.Line, "")]);
                }

                Script(steps);
            };

            return button;
        }
    }

    private Grid StepRow(List<StartupRow> rows, int index)
    {
        StartupRow row = rows[index];
        (_, _, string example) = s_kinds[(int)row.Kind];
        ComboBox kind = Choice($"Step {index + 1}", [.. s_kinds.Select(each => each.Text)], (int)row.Kind, to =>
        {
            rows[index] = rows[index] with { Kind = (StartupRowKind)to };
            Script(rows);
        });

        TextBox text = Box($"Text of step {index + 1}", row.Text, example, typed =>
        {
            rows[index] = rows[index] with { Text = typed };
            Give(StartupScript.Option, StartupRow.Write(rows));
        });

        text.FontFamily = s_fixed;
        FlatButton up = FlatButton.Icon("arrow-up", "Move Up");
        up.Blocked = index == 0 ? "It is the first step" : null;
        up.Click += (_, _) =>
        {
            // Moved, they are no longer the steps they were read as.
            (rows[index - 1], rows[index]) = (rows[index] with { Step = null }, rows[index - 1] with { Step = null });
            Script(rows);
        };

        FlatButton remove = FlatButton.Icon("close", "Remove Step");
        remove.Click += (_, _) =>
        {
            rows.RemoveAt(index);
            Script(rows);
        };

        Grid line = new()
        {
            ColumnDefinitions = ColumnDefinitions.Parse("150,8,*,8,Auto,2,Auto"),
            Margin = new Thickness(10, 3, 8, 3)
        };

        SetColumn(text, 2);
        SetColumn(up, 4);
        SetColumn(remove, 6);
        line.Children.AddRange([kind, text, up, remove]);
        return line;
    }

    private void Script(List<StartupRow> rows)
    {
        // With none left it is still a script of steps, to add some to, which cannot be saved so.
        Give(StartupScript.Option, StartupRow.Write(rows) ?? new() { ["steps"] = new JsonArray() });
        Fill();
    }

    private static readonly FontFamily s_fixed = new("Cascadia Mono, Consolas, Menlo, DejaVu Sans Mono, monospace");

    private static bool HasPrompt(CatalogMachine machine) => ReadPrompt(machine) is not null;

    private static string PromptOf(CatalogMachine? machine) => machine is null ? "" : ReadPrompt(machine)?.Split('|')[0] ?? "";

    // The prompt that lines are typed at, as a script of one line says it.
    private static string? ReadPrompt(CatalogMachine machine)
    {
        JsonObject configuration = MachineCatalog.Configuration(machine);
        configuration[StartupScript.Option] = new JsonObject { ["type"] = new JsonArray("X") };
        try
        {
            return StartupScript.Read(configuration)?.Steps[0].Prompt;
        }
        catch (ArgumentException)
        {
            return null;
        }
    }

    private static StackPanel Section(string caption, IEnumerable<Control> rows)
    {
        StackPanel content = new() { Margin = new Thickness(0, 4) };
        content.Children.AddRange(rows);
        Border box = RowBox.Around(content);
        box.Margin = new Thickness(0);
        return new() { Children = { Caption(caption), box } };
    }

    private static TextBlock Caption(string text)
    {
        TextBlock caption = Label(11, Palette.Text);
        caption.Text = text;
        caption.FontWeight = FontWeight.Bold;
        caption.Margin = new Thickness(1, 0, 0, 6);
        return caption;
    }

    private static Grid Row(string name, Control control)
    {
        TextBlock label = Label(13, Palette.Dim);
        label.Text = name;
        ToolTip.SetTip(label, name);
        SetColumn(control, 1);
        return new()
        {
            ColumnDefinitions = [new(new GridLength(LabelWidth)), new(GridLength.Star)],
            Margin = new Thickness(12, 3, 12, 3),
            Children = { label, control }
        };
    }

    private static ComboBox Choice(string name, string[] items, int selected, Action<int> chosen)
    {
        ComboBox choice = Options.Choice(items, selected);
        choice.Width = double.NaN;
        choice.HorizontalAlignment = HorizontalAlignment.Stretch;

        // What is not set is dim, so that what the release changes stands out.
        choice.Opacity = selected == 0 && !name.StartsWith("Step ", StringComparison.Ordinal) ? 0.65 : 1;
        AutomationProperties.SetName(choice, name);
        choice.SelectionChanged += (_, _) =>
        {
            if (choice.SelectedIndex < 0) { return; }
            if (!name.StartsWith("Step ", StringComparison.Ordinal))
            {
                choice.Opacity = choice.SelectedIndex == 0 ? 0.65 : 1;
            }

            chosen(choice.SelectedIndex);
        };

        return choice;
    }

    private static TextBox Box(string name, string? text, string example, Action<string> typed)
    {
        TextBox box = new()
        {
            Text = text,
            PlaceholderText = example,
            FontSize = 13,
            Height = 26,
            MinHeight = 26,
            Padding = new Thickness(6, 3),
            CornerRadius = new CornerRadius(2),
            VerticalContentAlignment = VerticalAlignment.Center
        };

        AutomationProperties.SetName(box, name);
        string was = text ?? "";
        box.TextChanged += (_, _) =>
        {
            // It is raised for the first text too, once the box shows.
            string now = box.Text ?? "";
            if (now == was) { return; }
            was = now;
            typed(now);
        };

        return box;
    }

    private static TextBlock Label(double size, string colour) => new TextBlock
    {
        FontSize = size,
        VerticalAlignment = VerticalAlignment.Center,
        TextTrimming = TextTrimming.CharacterEllipsis
    }.Themed(TextBlock.ForegroundProperty, colour);
}
