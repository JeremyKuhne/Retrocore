// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using Retrocore.Hosting.Catalog;
using Retrocore.Hosting.Roms;
using Avalonia;
using Avalonia.Automation;
using Avalonia.Controls;
using Avalonia.Controls.Primitives;
using Avalonia.Controls.ApplicationLifetimes;
using Avalonia.Input;
using Avalonia.Interactivity;
using Avalonia.LogicalTree;
using Avalonia.Media.Imaging;
using Avalonia.Styling;
using Avalonia.Threading;
using Avalonia.VisualTree;
using Retrocore.Machines.Devices;
using Retrocore.Media.Commodore;
using System.Text.Json.Nodes;

namespace Retrocore.Desktop;

/// <summary>
///  Walks the window through what the side pane does, a step a second, and saves a picture of the window at each:
///  running, a row selected, stopped and off with its settings, the machine picker, a card added with its
///  drives, a dialog, a notification, the light theme, the settings, a TRS-80 printing to files, a disk opened on its own whose program crashes a 64, and
///  fitted screens at zoom and resize extremes. Checks a page that a printer prints, the printer's file lifecycle, the disk opened, fitted pictures and the off-screen controls'
///  layout, and ends with exit code 1 when a check fails: <c>--tour folder</c>.
/// </summary>
internal static class Tour
{
    // An SDK folder with one changed file of the Enhanced IIe's Monitor.
    private const string SampleSdk = """
        {
          "sdk": "1", "name": "my-iie-fixes", "cpu": "6502",
          "targets": {
            "firmware": {
              "kind": "rom",
              "title": "Enhanced IIe EF ROM with my title",
              "fits": ["apple2-iie/ef"],
              "sources": [
                "<Roms/Apple2/AppleSoft/AppleSoft.asm>",
                { "path": "<Roms/Apple2/System/Monitor.asm>", "address": "$F800" }
              ],
              "defines": { "ENHNCD": 1, "ENHANCED": 1, "MONITOR": 2 }
            }
          }
        }
        """;

    // One with one changed file of the 64's BASIC, whose title is in the kernal's chip.
    private const string Sample64Sdk = """
        {
          "sdk": "1", "name": "my-64", "cpu": "6502",
          "targets": {
            "kernal": {
              "kind": "rom",
              "title": "C64 kernal ROM with my title",
              "fits": ["c64/kernal"],
              "sources": [
                { "path": "<Roms/Commodore/C64/Basic.asm>", "address": "$A000" },
                { "path": "<Roms/Commodore/C64/Kernal.asm>", "address": "$E4B7" }
              ],
              "defines": { "REVISION": 3 }
            }
          }
        }
        """;

    // The title of the VIC-20, in its kernal's chip, and of the Commodore 128, in the first chip of its BASIC.
    private const string SampleCommodoreSdk = """
        {
          "sdk": "1", "name": "my-commodores", "cpu": "6502",
          "targets": {
            "vic-kernal": {
              "kind": "rom",
              "title": "VIC-20 kernal ROM with my title",
              "fits": ["vic20/kernal"],
              "sources": [
                { "path": "<Roms/Commodore/Vic20/Basic.asm>", "address": "$C000" },
                { "path": "<Roms/Commodore/Vic20/Kernal.asm>", "address": "$E47C" }
              ],
              "defines": { "PAL": 0 }
            },
            "basic-7": {
              "kind": "rom",
              "title": "Commodore 128 BASIC with my title, first chip",
              "fits": ["c128/basic-low"],
              "sources": [{ "path": "<Roms/Commodore/C128/Basic7.asm>", "address": "$4000" }],
              "defines": { "REVISION": 4 }
            }
          }
        }
        """;

    // The same changed file for the IBM PC, whose third chip of BASIC has it, and for the 1986 PC XT, whose BIOS adds up both chips.
    private const string SamplePcSdk = """
        {
          "sdk": "1", "name": "my-pc", "cpu": "8088",
          "targets": {
            "basic": {
              "kind": "rom",
              "title": "My Cassette BASIC, third chip",
              "fits": ["ibm-pc/basic-fa"],
              "sources": [
                { "path": "<Roms/Pc/Basic/CassetteBasic.asm>", "address": "$F6000", "size": 32768, "defines": { "VERSION": 2 } }
              ],
              "checksum": "$FABE4"
            },
            "xt": {
              "kind": "rom",
              "title": "PC XT BIOS of 1986 with my BASIC",
              "fits": ["ibm-xt/high"],
              "sources": [
                { "path": "<Roms/Pc/XtBios/XtBios.asm>", "address": "$F0000", "defines": { "VERSION": 2 } },
                { "path": "<Roms/Pc/Basic/CassetteBasic.asm>", "address": "$F6000", "size": 32768, "defines": { "VERSION": 2 } }
              ],
              "checksum": [{ "address": "$FFFFF", "from": "$F0000", "size": 65536 }]
            }
          }
        }
        """;

    // One with one changed file of Cassette BASIC, which is in the PC AT's two BIOS chips.
    private const string SampleAtSdk = """
        {
          "sdk": "1", "name": "my-at", "cpu": "8088",
          "targets": {
            "even": {
              "kind": "rom",
              "title": "PC AT BIOS with my BASIC, even addresses",
              "fits": ["ibm-at/even"],
              "cpu": "80286",
              "sources": [
                { "path": "<Roms/Pc/AtBios/AtBios.asm>", "address": "$F0000", "defines": { "VERSION": 3 } },
                { "path": "<Roms/Pc/Basic/CassetteBasic.asm>", "address": "$F6000", "size": 32768, "defines": { "VERSION": 2 } }
              ],
              "checksum": "$FFFFF"
            },
            "odd": {
              "kind": "rom",
              "title": "PC AT BIOS with my BASIC, odd addresses",
              "fits": ["ibm-at/odd"],
              "cpu": "80286",
              "sources": [
                { "path": "<Roms/Pc/AtBios/AtBios.asm>", "address": "$F0000", "defines": { "VERSION": 3 } },
                { "path": "<Roms/Pc/Basic/CassetteBasic.asm>", "address": "$F6000", "size": 32768, "defines": { "VERSION": 2 } }
              ],
              "checksum": "$FFFFF"
            }
          }
        }
        """;

    /// <summary>
    ///  Starts the tour.
    /// </summary>
    /// <param name="window">The window.</param>
    /// <param name="session">The machine.</param>
    /// <param name="folder">Where the pictures go.</param>
    /// <param name="disk">A disk image to insert and boot from, or null to leave the drives empty.</param>
    /// <param name="desktop">The application, to shut down at the end.</param>
    internal static void Start(MainWindow window, MachineSession session, string folder, string? disk, IClassicDesktopStyleApplicationLifetime desktop)
    {
        Directory.CreateDirectory(folder);
        string Drive() => session.Host.DeviceStates().FirstOrDefault()?.Id ?? "";
        string printed = Path.Join(folder, "printer.txt");
        string unwritable = Path.Join(folder, "printer-locked.txt");
        string recovered = Path.Join(folder, "printer-next.txt");
        FileStream? locker = null;

        // What the step after the one just done waits for, and until when.
        (Func<bool> Met, string What, long Until)? wait = null;
        void Until(Func<bool> met, string what) => wait = (met, what, Environment.TickCount64 + 180_000);
        string game = Path.Join(folder, "crash.d64");
        JsonObject? before = null;
        string blank = Path.Join(folder, "blank.po");
        List<(string Name, Action Act)> steps =
        [
            ("01-running", () => Expect(window.Icon is not null, "the title bar has the app's icon")),
            ("01a-keys", () => CheckKeys(window, Path.Join(folder, "01a-keys-panel.png"), "Ctrl-Reset")),
            ("02-selected", () => window.Pane.BuiltIn.Open = true),
            ("03-off", session.Stop),
            ("03a-roms", () =>
            {
                window.Pane.BuiltIn.Open = false;
                window.Pane.RomSection.Open = true;
            }),
            ("03b-rom-chosen", () =>
            {
                RomSelection board = session.Host.Roms[0];
                session.SetRoms("chips", $"{board.Key}/ef", "342-0134-A");
                window.Pane.RomTree.Expand($"roms/{board.Key}");
            }),
            ("03c-roms-back", () => session.SetRoms("chips", $"{session.Host.Roms[0].Key}/ef", value: null)),
            ("03d-rom-missing", () =>
            {
                session.SwitchRomPlace(RomPlace.SdkKey, on: false);
                session.LookForRoms();
                window.Pane.PowerOn();
            }),
            ("03e-rom-places", () => window.ShowRomLibrary()),
            ("03f-roms-found", () =>
            {
                session.SwitchRomPlace(RomPlace.SdkKey, on: true);
                session.LookForRoms();
                Expect(session.Host.MissingRoms is null, "the SDK's ROMs are found once it is switched on");
            }),
            ("03g-sdk-folder", () =>
            {
                string monitor = Path.Join("Roms", "Apple2", "System", "Monitor", "Commands.asm");
                string changed = Path.Join(folder, "my-iie-fixes", monitor);
                Directory.CreateDirectory(Path.GetDirectoryName(changed) ?? folder);
                string source = SdkFiles.ReadAllText(Path.Join(SdkModules.SdkDirectory, monitor));
                File.WriteAllText(changed, source.Replace("\"Apple //e\"", "\"My II //e\"", StringComparison.Ordinal));
                File.WriteAllText(Path.Join(folder, "my-iie-fixes", RomProject.FileName), SampleSdk);
                session.AddRomPlace(Path.Join(folder, "my-iie-fixes"));
                session.LookForRoms();
            }),
            ("03h-live-rom", () =>
            {
                JsonObject live = new() { ["sdk"] = "my-iie-fixes/firmware" };
                session.SetRoms("chips", $"{session.Host.Roms[0].Key}/ef", live);
                window.Reveal(PaneView.Machine);
                window.Pane.RomSection.Open = true;
                window.Pane.RomTree.Expand($"roms/{session.Host.Roms[0].Key}");
                window.Pane.PowerOn();
                Expect(session.Host.HasLiveRoms && session.Host.Running, "the machine runs with an SDK folder's ROM");
            }),
            ("03ha-live-in-library", () => window.ShowRomLibrary().Select("live/my-iie-fixes/firmware")),
            ("03hb-publish", () =>
            {
                RomTarget? target = RomProject.In(Path.Join(folder, "my-iie-fixes"))?.Targets[0];
                if (target is not null) { _ = window.ShowRomLibrary().Publish(target); }
                Until(() => window.ShowRomLibrary().IsPublishing, "the form to publish a ROM");
            }),
            ("03hc-published", () =>
            {
                string file = Path.Join(folder, "my-iie-fixes", "published", "my-iie-fixes-1.0.zip");
                Press(window.ShowRomLibrary().FocusManager?.GetFocusedElement() as Control, Key.Enter);
                Expect(File.Exists(file), "a live ROM is published");
                session.Stop();
                Expect(window.Pane.AddRomFile(file, (_, _) => { }), "a published ROM's file is added");
                session.SetRoms("chips", $"{session.Host.Roms[0].Key}/ef", "my-iie-fixes-1.0");
                window.Pane.PowerOn();
                Expect(session.Host.MissingRoms is null && session.Host.Running, "the machine runs with a published ROM");
                window.ShowRomLibrary().Select("rom/my-iie-fixes-1.0");
            }),
            ("03hd-live-again", () =>
            {
                window.ShowRomLibrary().Close();
                session.Stop();
                JsonObject live = new() { ["sdk"] = "my-iie-fixes/firmware" };
                session.SetRoms("chips", $"{session.Host.Roms[0].Key}/ef", live);
            }),
            ("03i-save-as-set", () =>
            {
                session.Stop();
                session.RomSetsPath = Path.Join(folder, RomSetFile.FileName);
                _ = window.Pane.SaveRomSet(session.Host, session.Host.Roms[0]);
            }),
            ("03j-saved-set", () =>
            {
                Press(window.FocusManager?.GetFocusedElement() as Control, Key.Escape);
                session.SaveRomSet(session.Host.Roms[0], "My Enhanced IIe", description: null);
                RomSelection board = session.Host.Roms[0];
                Expect(board.Set.IsOwn && board.Set.IsLive, "the machine has the set saved from its changes");
                Expect(!board.Chips.Any(chip => chip.IsOverride || chip.IsMissing), "the set has every ROM");
            }),
            ("03ja-rom-library", () => window.ShowRomLibrary().Select($"set/{session.Host.Roms[0].Set.Id}")),
            ("03jb-made-default", () =>
            {
                RomSet own = session.Host.Roms[0].Set;
                session.SetRoms("sets", session.Host.Roms[0].Key, value: null);
                Expect(session.Host.Roms[0].Set.Id != own.Id, "the machine is back to its usual set");
                session.MakeDefaultRomSet(own);
                RomSelection now = session.Host.Roms[0];
                Expect(now.IsDefault && now.Set.Id == own.Id, "a new default set applies to a machine with no set of its own");
                window.ShowRomLibrary().Select("rom/342-0303-A");
            }),
            ("03jc-disk2", () => window.ShowRomLibrary().ShowHardware("disk2")),
            ("03jd-settings", () =>
            {
                window.ShowRomLibrary().Close();
                window.Reveal(PaneView.Settings);
            }),
            ("03k-set-deleted", () =>
            {
                RomSet set = session.Host.Roms[0].Set;
                session.RenameRomSet(set, "Renamed");
                Expect(session.Host.Roms[0].Set.Name == "Renamed", "the machine keeps a set that is named again");
                session.DeleteRomSet(set);
                Expect(session.Host.Roms[0].IsDefault, "the machine has its default set once its own is deleted");
            }),
            ("04-new", () =>
            {
                window.Reveal(PaneView.Library);
                _ = window.PickMachine("New Machine", session.CatalogMachine, []);
            }),
            ("04a-group", () =>
            {
                // Down past the Apples' last goes on to the next group's first.
                TextBox search = MachineSearch(window);
                search.Text = "apple-1";
                search.Text = "";
                for (int press = 0; press < 17; press++) { Press(search, Key.Down); }
                Expect(ShowsText(window, "Commodore VIC-20"), "the machine picker goes from group to group");

                // Up goes back to the Apples' last, which is below what the list shows at first.
                for (int press = 0; press < 2; press++) { Press(search, Key.Up); }
                Expect(InView(window, "Apple-1"), "the machine picker scrolls to the selected machine");
            }),
            ("04b-search", () =>
            {
                MachineSearch(window).Text = "trs80 level 1";
                Expect(ShowsText(window, "TRS-80 Model I (Level I): Z80, Level I BASIC and 4 KB"), "the machine picker finds a version by its nickname");
            }),
            ("05-setting", () =>
            {
                window.CloseOverlays();
                window.Reveal(PaneView.Machine);
                Expect(!window.Pane.Expansions.Open, "the expansions start closed");
                AddExpansionPanel adding = window.Pane.ShowAddExpansion();
                ExpectScale(adding.Child, window.ChromeScale, "the list of expansions");
                Expect(!adding.ShowsAlert, "an off machine's list of expansions has no alert");
                SavePopup(adding, Path.Join(folder, "05-add-panel.png"));
                adding.Pick("Printer");
                SavePopup(adding, Path.Join(folder, "05-add-printer-panel.png"));
                Press(adding.Child, Key.Back);
                adding.Pick("Disk II controller");
                SavePopup(adding, Path.Join(folder, "05-add-where-panel.png"));
                Press(adding.Child, Key.Escape);
                Expect(!adding.IsOpen, "Esc closes the list of expansions");
            }),
            ("06-card", () =>
            {
                window.CloseOverlays();
                session.Hardware("slot6", new JsonObject { ["action"] = "addDiskII", ["sectors"] = 16 });
                window.Pane.MediaTree.SelectRow(Drive());
            }),
            ("06e-setting", () =>
            {
                // A setting changed while off keeps the card added in slot 6, and the Mockingboard goes in slot 4.
                MachineChoice sound = session.CatalogMachine?.Choices.First(choice => choice.Option == "sound")
                    ?? throw new InvalidOperationException("The machine has no sound setting.");

                session.SetSetting(sound, "mockingboard");
            }),
            ("06f-drives", () =>
            {
                Expect(
                    window.Drives.Buttons.Select(button => button.Drive.Info.ShortName).SequenceEqual(["S6,D1", "S6,D2"]),
                    "the activity bar has the Disk II's two drives");

                File.WriteAllBytes(blank, new byte[143_360]);
                _ = window.Pane.DropOnDrive(session.Host, window.Drives.Buttons[0].Drive.Id, blank);
            }),
            ("06g-dropped", () =>
            {
                Expect(window.Drives.Buttons[0].Drive.Media?.Label == blank, "a disk dropped on a drive's icon goes in it");
                Expect(window.Drives.Buttons[1].Drive.Media is null, "and not in the other drive");
                string?[] menu =
                [
                    .. window.Pane.DriveMenu(session.Host, window.Drives.Buttons[0].Drive.Id)?.Items
                        .OfType<MenuItem>().Select(item => item.Header as string) ?? []
                ];

                Expect(menu.Contains("Eject") && menu.Distinct().Count() == menu.Length, "the icon's menu ejects the disk, and repeats nothing");
            }),
            ("06h-ejected", () => session.Device(window.Drives.Buttons[0].Drive.Id, "eject", [])),
            ("06i-again", () =>
            {
                MenuItem? again = window.Pane.DriveMenu(session.Host, window.Drives.Buttons[0].Drive.Id)?.Items
                    .OfType<MenuItem>().FirstOrDefault(item => item.Header as string == "Insert blank.po Again");

                Expect(again is not null, "an empty drive offers the disk it held last");
                again?.RaiseEvent(new RoutedEventArgs(MenuItem.ClickEvent));
            }),
            ("06j-inserted", () =>
            {
                Expect(window.Drives.Buttons[0].Drive.Media?.Label == blank, "and the disk goes in again");
                session.Device(window.Drives.Buttons[0].Drive.Id, "eject", []);
            }),
            ("06k-changed", () =>
            {
                MachineChoice sound = session.CatalogMachine?.Choices.First(choice => choice.Option == "sound")
                    ?? throw new InvalidOperationException("The machine has no sound setting.");

                session.SetSetting(sound, "speaker");
            }),
            ("06l-row", () =>
            {
                // The row's own menu, which is drawn again only when what it shows changed.
                TreeRow? row = window.Pane.MediaTree.GetVisualDescendants().OfType<TreeRow>()
                    .FirstOrDefault(each => each.Node.Id == window.Drives.Buttons[0].Drive.Id);

                row?.Node.AllActions.SelectMany(group => group).FirstOrDefault(action => action.Title == "Insert blank.po Again")?.Run();
            }),
            ("06m-in", () =>
            {
                Expect(window.Drives.Buttons[0].Drive.Media?.Label == blank, "a row acts on the machine as set up again");
                session.Device(window.Drives.Buttons[0].Drive.Id, "eject", []);
                session.Hardware("slot7", new JsonObject { ["action"] = "addProFile" });
                session.Start();
                DeviceState disk = session.Host.DeviceStates().First(state => state.Kind == DeviceKind.BlockStorage);
                _ = window.Pane.DropOnDrive(session.Host, disk.Id, blank);
            }),
            ("06n-refused", () =>
            {
                DeviceState disk = session.Host.DeviceStates().First(state => state.Kind == DeviceKind.BlockStorage);
                Expect(disk.Media is null && ShowsText(window, "Retrocore: Stop the Apple IIe to change its hard disk."), "a hard disk dropped on a running machine is refused");
                window.CloseOverlays();
                session.Stop();
                session.Hardware("slot7", new JsonObject { ["action"] = "removeCard" });
            }),
            ("07-dialog", () => _ = window.Ask("Remove the Disk II controller from Slot 6? Its disks are ejected.", ["Remove"])),
            ("08-notification", () =>
            {
                window.CloseOverlays();
                window.Notify("Retrocore: There is no device 'drive9'.");
            }),
            ("09-light", () =>
            {
                if (Application.Current is { } application) { application.RequestedThemeVariant = ThemeVariant.Light; }
            }),
            ("10-settings", () => window.ShowView(PaneView.Settings)),

            // Settings has every speed, whatever the machine has, and it and the status bar's panel follow each other.
            ("10-speeds", () =>
            {
                static ComboBox? Speed(ILogical within, string name) => within.GetLogicalDescendants()
                    .OfType<ComboBox>()
                    .FirstOrDefault(choice => AutomationProperties.GetName(choice) == name);

                // The status bar's panel has lists of the same names, so only the section is searched.
                ILogical section = window.GetLogicalDescendants().OfType<ViewSection>()
                    .First(each => Speed(each, "Paste") is not null);

                foreach (string name in new[] { "Machine", "Paste", "Tapes", "Disks", "Print / Serial" })
                {
                    Expect(Speed(section, name) is not null, $"Settings has the {name} speed");
                }

                if (Speed(section, "Paste") is not { } setting || Speed(window.Controls.Panels[0].Panel, "Paste") is not { } status)
                {
                    Expect(passed: false, "the paste speed is in Settings and the status bar's panel");
                    return;
                }

                setting.SelectedIndex = 1;
                Expect(session.Host.FastPaste && status.SelectedIndex == 1, "a speed changed in Settings changes in the status bar");
                status.SelectedIndex = 0;
                Expect(!session.Host.FastPaste && setting.SelectedIndex == 0, "and one changed there changes in Settings");
            }),

            // Closed twice, as dropping a disk on the window with the pane already closed does, it opens as wide as it was.
            ("10-settings-again", () =>
            {
                double width = window.PaneWidth;
                window.ShowScreen();
                window.ShowScreen();
                window.Reveal(PaneView.Settings);
                window.UpdateLayout();
                Expect(window.PaneWidth == width, $"the pane opens {width} wide again, not {window.PaneWidth}");
            }),
            ("10a-recent", () =>
            {
                string[] recent = ["c64", "apple2-iie", "trs80-model1-level1", "atarist"];
                _ = window.PickMachine("New Machine", session.CatalogMachine, [.. recent.Select(MachineCatalog.ById).OfType<CatalogMachine>()]);
                Expect(ShowsText(window, "Atari ST") && !ShowsText(window, "Apple II Plus"), "the machine picker opens on the machines used lately");
            }),
            ("10m-interlace", () =>
            {
                window.CloseOverlays();
                session.Switch(MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "apple3-plus")));
                window.Pane.Refresh();
                Expect(window.Pane.BuiltInTree.Shown.Any(row => row.Label == "Interlace"), "Built In has the Apple III Plus's interlace switch");
            }),
            ("10n-dragon", () =>
            {
                JsonObject dragon = MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "dragon32"));
                dragon["diskController"] = true;
                session.Switch(dragon);
                window.Pane.Refresh();
                Expect(
                    !CartridgeActions(window).Any(title => title.StartsWith("Insert", StringComparison.Ordinal)),
                    "a Dragon's cartridge port with the disk controller in it takes no cartridge");
            }),
            ("10o-cartridge-files", () =>
            {
                string[] files = [Path.Join(folder, "game.60"), Path.Join(folder, "game.a0")];
                foreach (string file in files) { File.WriteAllBytes(file, new byte[8192]); }
                JsonObject vic = MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "vic20"));
                vic["cartridge"] = new JsonArray([.. files.Select(file => (JsonNode)file)]);
                session.Switch(vic);
                window.Pane.Refresh();
                Expect(window.Pane.MediaTree.Shown.Any(row => row.Label == "game.60, game.a0"), "a cartridge of two files is named by both");
                Expect(CartridgeActions(window).Contains("Eject"), "and can be ejected");
            }),
            ("10p-list", () =>
            {
                window.ShowView(PaneView.Machine);
                window.Pane.BuiltIn.Open = true;
                window.UpdateLayout();
                ComboBox? list = window.Pane.BuiltInTree.GetVisualDescendants().OfType<ComboBox>().FirstOrDefault();
                Expect(list?.Focus() == true, "a built-in setting's list takes the keyboard");
                list?.SelectedIndex = list.SelectedIndex == 0 ? 1 : 0;
            }),
            ("10q-focus", () =>
            {
                ComboBox? list = window.Pane.BuiltInTree.GetVisualDescendants().OfType<ComboBox>().FirstOrDefault();
                Expect(list?.IsFocused == true, "and keeps it once its change has set the machine up again");
                list?.SelectedIndex = list.SelectedIndex == 0 ? 1 : 0;
            }),
            // The paper's window follows an FX-80 as it prints a program that a Color Computer lists on it.
            ("10r-paper-machine", () =>
            {
                window.CloseOverlays();
                window.ShowView(PaneView.Machine);
                CatalogMachine coco = MachineCatalog.Machines.First(machine => machine.Id == "coco2");
                MachineChoice printer = coco.Choices.First(choice => choice.Option == "printer");
                session.Switch(MachineCatalog.WithSetting(MachineCatalog.Configuration(coco), printer, "fx80"));
                session.Start();
            }),
            ("10r2-paper-booted", () => { }),
            ("10r3-paper-typed", () =>
            {
                Type(session, "\n10 PRINT#-2,CHR$(14);\"SQUARES\"\n20 FOR I=1 TO 20:PRINT#-2,I,I*I:NEXT\n30 LLIST\nRUN");
                Expect(window.ShowPaper() is not null, "a machine with a printer shows its paper");
                Until(() => window.ShowPaper()?.View.HeadAt > 340, "the head goes down the sheet as the program prints");
            }),
            ("10r4-paper", () =>
            {
                PaperWindow? paper = window.ShowPaper();
                Expect(paper?.View is { HasInk: true, SheetCount: 1 }, "what is printed is on the first sheet");
                if (paper is not null) { SavePicture(paper, Path.Join(folder, "10r4-paper-window.png")); }
            }),
            ("10r5-paper-next-page", () =>
            {
                PaperWindow? paper = window.ShowPaper();
                if (paper is not null) { session.Device(paper.Printer.Id, "nextPage"); }
                Until(() => paper?.View is { SheetCount: 2 }, "the paper goes to the next page");
                if (paper is not null)
                {
                    paper.Refresh();
                    paper.UpdateLayout();
                    paper.Follow();
                    Expect(paper.Status.StartsWith("Page 2 of 2 · ", StringComparison.Ordinal), $"the paper's status bar says where the head is: {paper.Status}");
                    SavePicture(paper, Path.Join(folder, "10r5-paper-window.png"));
                    double height = paper.View.Bounds.Height;
                    paper.ShowTractorEdges(show: true);
                    Expect(paper.View.Bounds.Height < height, "with its tractor feed edges the paper is wider for its height");
                    SavePicture(paper, Path.Join(folder, "10r5-paper-tractor.png"));
                }

                Expect(window.Drives.Printers.Count == 1, "the printer has an icon below the drives");
                Expect(
                    paper is not null
                        && window.Pane.PrinterMenu(session.Host, paper.Printer.Id)?.Items.OfType<MenuItem>().Any(item => item.Header is "Printer Fonts") == true,
                    "the printer's menu has the printers' fonts");

                window.ShowView(PaneView.Machine);
                window.Pane.Expansions.Open = true;
                window.Pane.ExpansionTree.SelectRow("printer");
            }),
            ("10r6-paper-taller", () => window.ShowPaper()?.Height += 160),
            ("10r7-paper-holes", () => Expect(window.ShowPaper()?.View.HasHolesInSight == true, "the paper that comes in sight has its tractor feed holes")),
            ("11-trs80", () =>
            {
                window.CloseOverlays();
                window.ShowView(PaneView.Machine);
                if (Application.Current is { } application) { application.RequestedThemeVariant = ThemeVariant.Dark; }
                PaperWindow? paper = window.ShowPaper();
                session.Switch(MachineCatalog.Configuration(MachineCatalog.Machines.First(machine => machine.Id == "trs80-model1-level2")));
                Expect(paper is { IsVisible: false }, "the paper's window closes with its machine");
                session.Start();
            }),

            // The Expansion Interface's printer, through the session as the pane's Send to File... reaches it once its
            // picker names a file: Level II's LPRINT goes to the file, which a frame's flush writes while it is open;
            // a file that cannot be written shows on the row and the next file named gets every byte; eject closes
            // the file; and stopping the machine says the bytes held for no file in a notification.
            ("11a-booted", () => { }),
            ("11a2-printer-ready", () => Type(session, "")),
            ("11a3-sizing", () => { }),
            ("11a4-basic", () => { }),
            ("11b-printer-file", () =>
            {
                session.Device("printer", "record", new JsonObject { ["path"] = printed });
                Type(session, "LPRINT 111*111");
                window.Pane.ExpansionTree.SelectRow("printer");
            }),
            ("11b2-printer-typed", () => { }),
            ("11c-printer-written", () =>
            {
                Expect(ReadWhileOpen(printed).Contains("12321", StringComparison.Ordinal), "LPRINT reached the open file as the frames ran");
                Expect(PrinterRow(window).Contains("bytes written", StringComparison.Ordinal), "the printer's row counts the bytes written");
                if (!OperatingSystem.IsWindows()) { return; }
                session.Device("printer", "record", new JsonObject { ["path"] = unwritable });

                // A lock over the file from another handle makes the printer's writes to it fail.
                locker = new FileStream(unwritable, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
                locker.Lock(0, 1 << 30);
                Type(session, "LPRINT 2*2121");
            }),
            ("11c2-printer-typed", () => { }),
            ("11d-printer-unwritable", () =>
            {
                if (!OperatingSystem.IsWindows()) { return; }
                Expect(PrinterRow(window).Contains("could not be written", StringComparison.Ordinal), "the printer's row says its file could not be written");
            }),
            ("11d2-printer-recovered", () =>
            {
                if (!OperatingSystem.IsWindows()) { return; }
                session.Device("printer", "record", new JsonObject { ["path"] = recovered });
                locker?.Dispose();
            }),
            ("11e-printer-ejected", () =>
            {
                if (OperatingSystem.IsWindows())
                {
                    Expect(ReadWhileOpen(recovered).Contains("4242", StringComparison.Ordinal), "the next file got what the unwritable one could not take");
                }

                session.Device("printer", "eject");
                Expect(File.ReadAllText(printed).Contains("12321", StringComparison.Ordinal), "the first file was closed with its bytes");
                if (OperatingSystem.IsWindows())
                {
                    Expect(File.ReadAllText(recovered).Contains("4242", StringComparison.Ordinal), "eject closed the file with its bytes");
                }

                Type(session, "LPRINT 7*11");
            }),
            ("11e2-printer-typed", () => { }),
            ("11f-printer-stopped", () =>
            {
                Expect(PrinterRow(window).Contains("bytes held", StringComparison.Ordinal), "with no file the printer's row counts the bytes held");
                session.Stop();
                Expect(window.Notifications.Any(message => message?.Contains("went to no file", StringComparison.Ordinal) == true),
                    "stopping the machine says the bytes held for no file");

                session.Start();
            }),
            ("11f2-paused", () =>
            {
                window.Pane.TogglePause();
                Expect(session.Host.Paused, "the machine pauses");
                session.Host.Pause();
                session.Host.Resume();
                ulong at = session.Host.CycleCount;
                Thread.Sleep(100);
                Expect(session.Host.CycleCount == at, "it stays paused after the app's own pauses");
                window.Pane.TogglePause();
            }),
            ("11f3-settings", () =>
            {
                window.ShowView(PaneView.Settings);
                Expect(ShowsText(window, "Controllers") && ShowsText(window, AppKeys.Say("Ctrl+Mouse Wheel also zooms.")), "the settings have the controllers and the zoom's hint");
                Expect(window.Title?.EndsWith(session.Name, StringComparison.Ordinal) == true, "the title has the machine's name");
            }),
            // A disk opened on its own starts a 64, which loads and runs its program; that crashes, as a game made for
            // the other video standard may, and the machine restarted as PAL loads it again.
            ("11g-open", () =>
            {
                File.WriteAllBytes(game, CrashDisk());
                _ = window.Pane.OpenFile(game, ask: session.Running);
            }),
            ("11g2-asked", () =>
            {
                Expect(window.Asking && session.Running && session.Host.KeyMapName != "c64", "a running machine is asked about before another takes its place");
                window.CloseOverlays();
                _ = window.Pane.OpenFile(game, ask: false);
            }),
            ("11g3-switch", () =>
            {
                Expect(window.Asking && session.Running, "ending the program running is asked about once");
                window.GetVisualDescendants().OfType<FlatButton>()
                    .First(button => button.GetVisualDescendants().OfType<TextBlock>().Any(text => text.Text == "Switch")).Press();
            }),
            ("11h-opened", () =>
            {
                Expect(session.Host.KeyMapName == "c64" && session.Running, "a .d64 opens in a Commodore 64, running");
                Expect(window.Screen.JoystickPort == 2, "the arrow keys are its joystick");
                session.Host.Speed = 0;
                Until(() => window.CrashText is not null, "the disk's program loads, runs and crashes");
            }),
            ("11i-crashed", () =>
            {
                Expect(window.CrashText?.Contains("try it as PAL", StringComparison.Ordinal) == true, "the crash offers PAL");
                window.CloseOverlays();
            }),
            ("11j-pal", () => _ = window.Pane.RestartWithOtherVideo()),
            ("11k-pal-running", () =>
            {
                Expect(session.Running && session.Configuration["video"]?.GetValue<string>() == "pal", "the 64 restarted as PAL");
                session.Host.Speed = 0;
                Until(() => window.CrashText is not null, "the disk's program loads and runs again");
            }),
            ("11l-pal-crashed", () => Expect(window.CrashText?.Contains("try it as NTSC", StringComparison.Ordinal) == true, "the crash offers NTSC")),
            ("11la-64-roms", () =>
            {
                window.CloseOverlays();
                session.Stop();
                window.Reveal(PaneView.Machine);
                window.Pane.BuiltIn.Open = false;
                window.Pane.RomSection.Open = true;
                session.SetRoms("sets", "c1541@8", "c1541-05");
                foreach (RomSelection roms in session.Host.Roms) { window.Pane.RomTree.Expand($"roms/{roms.Key}"); }
                Expect(session.Host.Roms.Select(roms => roms.Name).SequenceEqual(["Commodore 64", "1541, device 8"]), "the 64 and its drive have ROMs");
            }),
            ("11lb-64-live", () =>
            {
                string changed = Path.Join(folder, "my-64", "Roms", "Commodore", "C64", "Basic.asm");
                Directory.CreateDirectory(Path.GetDirectoryName(changed) ?? folder);
                string source = SdkFiles.ReadAllText(Path.Join(SdkModules.SdkDirectory, "Roms", "Commodore", "C64", "Basic.asm"));
                File.WriteAllText(changed, source.Replace("**** COMMODORE 64 BASIC V2 ****", "****  MY OWN 64, BASIC V2  ****", StringComparison.Ordinal));
                File.WriteAllText(Path.Join(folder, "my-64", RomProject.FileName), Sample64Sdk);
                session.AddRomPlace(Path.Join(folder, "my-64"));
                session.LookForRoms();
                session.SetRoms("chips", "c64/kernal", new JsonObject { ["sdk"] = "my-64/kernal" });
                window.Pane.PowerOn();
                Expect(session.Host.HasLiveRoms && session.Host.Running, "the 64 runs with an SDK folder's kernal");
                session.Host.Speed = 0;
                Until(() => session.Host.ScreenText().Contains("MY OWN 64", StringComparison.Ordinal), "the 64 starts with the folder's title");
            }),
            ("11lc-64-library", () => window.ShowRomLibrary().Select("live/my-64/kernal")),
            ("11ld-64-again", () =>
            {
                window.ShowRomLibrary().Close();
                session.Stop();
                session.SetRoms("chips", "c64/kernal", value: null);
                window.Pane.PowerOn();

                // Closed again, as the steps after this expect.
                window.ShowView(PaneView.Machine);
            }),
            ("11le-at-roms", () =>
            {
                window.CloseOverlays();
                before = session.Configuration;
                JsonObject at = MachineCatalog.Configuration(MachineCatalog.ById("ibmpcat") ?? throw new InvalidOperationException());
                at["processorMegahertz"] = 8;
                session.Switch(at);
                session.Stop();
                window.Reveal(PaneView.Machine);
                window.Pane.BuiltIn.Open = false;
                window.Pane.RomSection.Open = true;
                foreach (RomSelection roms in session.Host.Roms) { window.Pane.RomTree.Expand($"roms/{roms.Key}"); }
                Expect(session.Host.Roms.Select(roms => roms.Set.Id).SequenceEqual(["ibm-at-851115", "ibm-cga"]), "an 8 MHz AT has its BIOS and its adapter's ROM");
            }),
            ("11lf-at-live", () =>
            {
                string changed = Path.Join(folder, "my-at", "Roms", "Pc", "Basic", "Start.asm");
                Directory.CreateDirectory(Path.GetDirectoryName(changed) ?? folder);
                string source = SdkFiles.ReadAllText(Path.Join(SdkModules.SdkDirectory, "Roms", "Pc", "Basic", "Start.asm"));
                File.WriteAllText(changed, source.Replace("The IBM Personal Computer Basic", "My Own  Personal Computer BASIC", StringComparison.Ordinal));
                File.WriteAllText(Path.Join(folder, "my-at", RomProject.FileName), SampleAtSdk);
                session.AddRomPlace(Path.Join(folder, "my-at"));
                session.LookForRoms();
                foreach (string half in (string[])["even", "odd"])
                {
                    session.SetRoms("chips", $"ibm-at-8/{half}", new JsonObject { ["sdk"] = $"my-at/{half}" });
                }

                window.Pane.PowerOn();
                Expect(session.Host.HasLiveRoms && session.Host.Running, "the AT runs with an SDK folder's BIOS chips");
                session.Host.Speed = 0;
                Until(() => session.Host.ScreenText().Contains("My Own", StringComparison.Ordinal), "the AT starts the folder's BASIC");
            }),
            ("11lg-at-library", () => window.ShowRomLibrary().Select("live/my-at/even")),
            ("11lh-pc-live", () =>
            {
                window.ShowRomLibrary().Close();
                session.Switch(MachineCatalog.Configuration(MachineCatalog.ById("ibmpc") ?? throw new InvalidOperationException()));
                session.Stop();
                window.Reveal(PaneView.Machine);
                window.Pane.BuiltIn.Open = false;
                window.Pane.RomSection.Open = true;
                string changed = Path.Join("Roms", "Pc", "Basic", "Start.asm");
                Directory.CreateDirectory(Path.GetDirectoryName(Path.Join(folder, "my-pc", changed)) ?? folder);
                File.Copy(Path.Join(folder, "my-at", changed), Path.Join(folder, "my-pc", changed), overwrite: true);
                File.WriteAllText(Path.Join(folder, "my-pc", RomProject.FileName), SamplePcSdk);
                session.AddRomPlace(Path.Join(folder, "my-pc"));
                session.LookForRoms();
                session.SetRoms("chips", "ibm-pc/basic-fa", new JsonObject { ["sdk"] = "my-pc/basic" });
                foreach (RomSelection roms in session.Host.Roms) { window.Pane.RomTree.Expand($"roms/{roms.Key}"); }
                window.Pane.PowerOn();
                session.Host.Speed = 0;
                Until(() => session.Host.ScreenText().Contains("My Own", StringComparison.Ordinal), "the PC starts the folder's BASIC");
            }),
            ("11li-xt-roms", () =>
            {
                JsonObject xt = MachineCatalog.Configuration(MachineCatalog.ById("ibmpcxt") ?? throw new InvalidOperationException());
                xt["biosYear"] = 1986;
                xt["hardDiskCard"] = true;
                session.Switch(xt);
                session.Stop();
                foreach (RomSelection roms in session.Host.Roms) { window.Pane.RomTree.Expand($"roms/{roms.Key}"); }
                Expect(
                    session.Host.Roms.Select(roms => roms.Set.Id).SequenceEqual(["ibm-xt-860509", "ibm-cga", "ibm-fixed-disk-1985"]),
                    "a PC XT with the 1986 BIOS has its ROMs, its display adapter's and its fixed disk adapter's");
            }),
            ("11lj-xt-live", () =>
            {
                // Without the adapter: with no drive, its BIOS shows error 1701 and the XT waits for F1.
                JsonObject xt = session.Configuration;
                xt.Remove("hardDiskCard");
                session.Switch(xt);
                session.Stop();
                session.SetRoms("chips", "ibm-xt-86/high", new JsonObject { ["sdk"] = "my-pc/xt" });
                window.Pane.PowerOn();
                session.Host.Speed = 0;
                Until(() => session.Host.ScreenText().Contains("My Own", StringComparison.Ordinal), "the PC XT starts the folder's BASIC");
            }),
            ("11lk-xt-library", () => window.ShowRomLibrary().Select("live/my-pc/xt")),
            ("11ll-pc-done", () =>
            {
                window.ShowRomLibrary().Close();
                session.Switch(before ?? throw new InvalidOperationException());
                window.ShowView(PaneView.Machine);
            }),
            ("11lm-vic-live", () =>
            {
                window.CloseOverlays();
                before = session.Configuration;
                string mine = Path.Join(folder, "my-commodores");
                (string Path, string From, string To)[] changes =
                [
                    (Path.Join("Basic", "Commodore.KernalStartup.asm"), "**** CBM BASIC V2 ****", "**** MY OWN VIC-20 ***"),
                    (Path.Join("C128", "Basic7.Interpreter.asm"), "COMMODORE BASIC V7.0", "MY OWN 128 BASIC 7.0"),
                ];

                foreach ((string path, string from, string to) in changes)
                {
                    string changed = Path.Join("Roms", "Commodore", path);
                    Directory.CreateDirectory(Path.GetDirectoryName(Path.Join(mine, changed)) ?? mine);
                    string source = SdkFiles.ReadAllText(Path.Join(SdkModules.SdkDirectory, changed));
                    File.WriteAllText(Path.Join(mine, changed), source.Replace(from, to, StringComparison.Ordinal));
                }

                File.WriteAllText(Path.Join(mine, RomProject.FileName), SampleCommodoreSdk);
                session.AddRomPlace(mine);
                session.LookForRoms();
                session.Switch(MachineCatalog.Configuration(MachineCatalog.ById("vic20") ?? throw new InvalidOperationException()));
                session.Stop();
                window.Reveal(PaneView.Machine);
                window.Pane.BuiltIn.Open = false;
                window.Pane.RomSection.Open = true;
                session.SetRoms("chips", "vic20/kernal", new JsonObject { ["sdk"] = "my-commodores/vic-kernal" });
                foreach (RomSelection roms in session.Host.Roms) { window.Pane.RomTree.Expand($"roms/{roms.Key}"); }
                window.Pane.PowerOn();
                session.Host.Speed = 0;
                Until(() => session.Host.ScreenText().Contains("MY OWN VIC-20", StringComparison.Ordinal), "the VIC-20 starts with the folder's title");
            }),
            ("11ln-128-roms", () =>
            {
                JsonObject c128 = MachineCatalog.Configuration(MachineCatalog.ById("c128") ?? throw new InvalidOperationException());
                c128["diskUnits"] = new JsonArray(8);
                session.Switch(c128);
                session.Stop();
                foreach (RomSelection roms in session.Host.Roms) { window.Pane.RomTree.Expand($"roms/{roms.Key}"); }
                Expect(
                    session.Host.Roms.Select(roms => roms.Set.Id).SequenceEqual(["c128-1986", "c1571-05"]),
                    "a 128 has the ROMs of 1986 and its 1571's");
            }),
            ("11lo-128-live", () =>
            {
                session.SetRoms("chips", "c128/basic-low", new JsonObject { ["sdk"] = "my-commodores/basic-7" });
                window.Pane.PowerOn();
                session.Host.Speed = 0;
                Until(() => session.Host.ScreenText().Contains("MY OWN 128", StringComparison.Ordinal), "the 128 starts with the folder's title");
            }),
            ("11lp-128-library", () => window.ShowRomLibrary().Select("live/my-commodores/basic-7")),
            ("11lq-commodores-done", () =>
            {
                window.ShowRomLibrary().Close();
                session.Switch(before ?? throw new InvalidOperationException());
                window.ShowView(PaneView.Machine);
            }),
            ("11m-one-port", () =>
            {
                window.CloseOverlays();
                JsonObject pal = session.Configuration;
                session.Switch(MachineCatalog.Configuration(MachineCatalog.ById("vic20") ?? throw new InvalidOperationException()));
                Expect(window.Screen.JoystickPort == 0, "a VIC-20 has no port 2 for the 64's joystick keys");
                session.Switch(pal);
            }),
            ("12-fit", () =>
            {
                window.ShowView(PaneView.Machine);
                window.Screen.Scaling = PictureScaling.Fit;
                window.Screen.InvalidateVisual();
                window.ZoomTo(100);
            }),
            ("13-fit-zoom-in", () => window.ZoomTo(DesktopSettings.MaximumZoom)),
            ("13-popups", () => CheckPopups(window)),
            ("13-popups-keys", () => CheckKeys(window, Path.Join(folder, "13-popups-keys-panel.png"), "C= Shift")),
            ("13a-narrow-picker", () =>
            {
                string[] recent = ["pet4032-business", "apple2-iie"];
                _ = window.PickMachine("New Machine", session.CatalogMachine, [.. recent.Select(MachineCatalog.ById).OfType<CatalogMachine>()]);
                Expect(InView(window, "Commodore PET 4032"), "a machine's name has room at maximum zoom");
            }),
            ("14-fit-zoom-out", () =>
            {
                window.CloseOverlays();
                window.ZoomTo(DesktopSettings.MinimumZoom);
            }),
            ("15-fit-apple2", () =>
            {
                session.Switch(MachineCatalog.Configuration(MachineCatalog.Machines[0]));
                session.Start();
                window.ZoomTo(DesktopSettings.MaximumZoom);
            }),
            ("16-fit-wide", () =>
            {
                window.Width = 1000;
                window.Height = 520;
            }),
            ("17-fit-tall", () =>
            {
                window.Width = 650;
                window.Height = 900;
            }),
            ("18-off-narrow", () =>
            {
                session.Stop();
                window.Width = 500;
            }),
            ("19-off-zoom-check", () => CheckOffControls(window)),
        ];

        // With a disk, it goes in the first drive while off, and the machine boots from it.
        if (disk is not null)
        {
            steps.InsertRange(steps.FindIndex(entry => entry.Name == "06e-setting"),
            [
                ("06b-inserted", () => session.Device(Drive(), "insert", new JsonObject { ["path"] = disk })),
                ("06c-booting", () =>
                {
                    session.Start();
                    window.Pane.MediaTree.SelectRow(Drive());
                    window.Pane.MediaTree.Expand(Drive());
                }),
                ("06c2-scrolled", () =>
                {
                    Console.Out.WriteLine($"pane: viewport {window.Pane.Viewport}, extent {window.Pane.Extent}, bounds {window.Pane.Bounds}");
                    window.Pane.Offset = new Vector(0, window.Pane.Extent.Height);
                }),
                ("06d-stopped", session.Stop),
            ]);
        }

        int step = 0;
        DispatcherTimer timer = new() { Interval = TimeSpan.FromSeconds(1.5) };
        timer.Tick += (_, _) =>
        {
            if (wait is { } waiting)
            {
                if (!waiting.Met())
                {
                    if (Environment.TickCount64 < waiting.Until) { return; }
                    Console.Error.WriteLine($"{steps[step - 1].Name}: Expected that {waiting.What}.");
                    timer.Stop();
                    desktop.Shutdown(1);
                    return;
                }

                Console.Out.WriteLine($"checked: {waiting.What}");
                wait = null;
            }

            if (step > 0 && window.RomLibrary is { } library)
            {
                SavePicture(library, Path.Join(folder, steps[step - 1].Name + "-library.png"));
            }

            if (step > 0 && !Save(window, Path.Join(folder, steps[step - 1].Name + ".png")))
            {
                timer.Stop();
                desktop.Shutdown(1);
                return;
            }

            if (step == steps.Count)
            {
                timer.Stop();
                desktop.Shutdown();
                return;
            }

            try
            {
                steps[step].Act();
            }
            catch (Exception exception) when (exception is TourCheckException or IOException)
            {
                Console.Error.WriteLine($"{steps[step].Name}: {exception.Message}");
                timer.Stop();
                locker?.Dispose();
                desktop.Shutdown(1);
                return;
            }

            step++;
        };

        timer.Start();
    }

    // A 64's disk whose BASIC program puts $02 in the cassette buffer and calls it, an opcode that locks up a 6510.
    private static byte[] CrashDisk()
    {
        // 10 POKE828,2:SYS828
        CbmDosDisk disk = CbmDosDisk.Format("CRASH", "CR");
        disk.AddProgram("CRASH", [0x01, 0x08, 0x11, 0x08, 10, 0, 0x97, .. "828,2:"u8, 0x9E, .. "828"u8, 0, 0, 0]);
        return disk.ToD64();
    }

    private static void CheckOffControls(MainWindow window)
    {
        FlatButton[] buttons = [.. window.OffControls.GetVisualDescendants().OfType<FlatButton>()];
        Rect viewport = new Rect(window.Screen.Bounds.Size).Inflate(1);
        Expect(buttons.Length == 2, "the off screen has both its buttons");

        // The tour keeps no machines, so it has no library, and that button is shown to be measured.
        foreach (FlatButton button in buttons) { button.IsVisible = true; }
        window.UpdateLayout();
        foreach (FlatButton button in buttons)
        {
            Point topLeft = button.TranslatePoint(point: default, window.Screen) ?? throw new TourCheckException("The off-screen button has no position.");
            Point bottomRight = button.TranslatePoint(new Point(button.Bounds.Width, button.Bounds.Height), window.Screen)
                ?? throw new TourCheckException("The off-screen button has no bounds.");

            Expect(viewport.Contains(new Rect(topLeft, bottomRight)), "the off-screen button fits at maximum zoom in a narrow window");
            Expect(bottomRight.Y - topLeft.Y > 2.9 * button.Bounds.Height, "the off-screen button scales with the UI");
        }
    }

    // The menus, tooltips and drop-down lists, each a window of its own, are as large as what opens them.
    private static void CheckPopups(MainWindow window)
    {
        double scale = window.ChromeScale;
        Control[] controls = [.. window.GetVisualDescendants().OfType<Control>().Where(control => control.IsEffectivelyVisible)];

        Control row = controls.FirstOrDefault(control => control is not ScreenView && control.ContextMenu is not null)
            ?? throw new TourCheckException("Expected a row with a menu.");

        foreach ((Control owner, string what) in new[] { (row, "a row's menu"), (window.Screen, "the screen's menu") })
        {
            ContextMenu menu = owner.ContextMenu ?? throw new TourCheckException($"Expected {what}.");
            menu.Open(owner);
            ExpectScale(menu, scale, what);
            int lines = menu.Items.OfType<Separator>().Count();
            Expect(owner != row || (lines <= 3 && menu.Items.OfType<MenuItem>().Count() > lines), "a row's menu groups its items");
            menu.Close();
        }

        Expect(
            controls.OfType<FlatButton>().Any(button => AutomationProperties.GetName(button) == "More Actions..."),
            "the machine's name has an ellipsis");

        foreach ((FlatButton button, StatusPanel panel) in window.Controls.Panels)
        {
            string name = AutomationProperties.GetName(button) ?? "";
            button.Press();
            ExpectScale(panel.Child, scale, $"the {name} panel");
            Expect(panel.Child?.Bounds.Height * scale < window.Bounds.Height, $"the {name} panel fits the window's height");
            if (panel.Child?.GetVisualDescendants().OfType<ComboBox>().FirstOrDefault() is { } choice)
            {
                choice.IsDropDownOpen = true;
                ExpectScale(choice.ContainerFromIndex(0), scale, $"the {name} panel's drop-down list");
                choice.IsDropDownOpen = false;
            }

            Press(panel.Child, Key.Escape);
            Expect(!panel.IsOpen, $"Esc closes the {name} panel");
        }

        Control tipped = controls.FirstOrDefault(control => ToolTip.GetTip(control) is Control)
            ?? throw new TourCheckException("Expected a tooltip.");

        ToolTip.SetIsOpen(tipped, value: true);
        ExpectScale(ToolTip.GetTip(tipped) as Control, scale, "a tooltip");
        ToolTip? tip = (ToolTip.GetTip(tipped) as Control)?.FindAncestorOfType<ToolTip>();
        Expect(tip?.CornerRadius == PopupFrame.Radius && tip.BorderThickness == PopupFrame.Edge, "a tooltip has the corners and edge its window can show");
        ToolTip.SetIsOpen(tipped, value: false);
    }

    // The machine's keys: the panel's picture goes to a file of its own, as it is a window of its own.
    private static void CheckKeys(MainWindow window, string path, string key)
    {
        window.ShowKeys();
        Control panel = window.Keys.Child ?? throw new TourCheckException("Expected the keys panel.");
        ExpectScale(panel, window.ChromeScale, "the keys panel");
        Expect(panel.Bounds.Height * window.ChromeScale < window.Bounds.Height, "the keys panel fits the window's height");
        if (TopLevel.GetTopLevel(panel) is { } root) { SavePicture(root, path); }
        Press(panel, Key.Escape);
        Expect(!window.Keys.IsOpen, "Esc closes the keys panel");

        window.ShowKeys();
        FlatButton button = panel.GetVisualDescendants().OfType<FlatButton>()
            .FirstOrDefault(button => button.Child is TextBlock text && text.Text == key)
            ?? throw new TourCheckException($"Expected the keys panel's {key} button.");

        button.Press();
        Expect(!window.Keys.IsOpen && window.Screen.IsFocused, $"{key} closes the keys panel and gives the screen the keyboard");
    }

    private static void ExpectScale(Control? shown, double scale, string what)
    {
        TopLevel? root = TopLevel.GetTopLevel(shown);
        root?.UpdateLayout();
        double actual = root is null ? 0 : shown?.TransformToVisual(root)?.M11 ?? 0;
        Expect(Math.Abs(actual - scale) < 0.01, $"{what} is zoomed with the window, by {scale:0.##}: it is by {actual:0.##}");
    }

    // The machine picker's search box.
    private static TextBox MachineSearch(MainWindow window) =>
        window.GetVisualDescendants().OfType<TextBox>().FirstOrDefault(box => AutomationProperties.GetName(box) == "New Machine")
            ?? throw new TourCheckException("Expected the machine picker's search box.");

    // What the cartridge port's row offers.
    private static string[] CartridgeActions(MainWindow window) =>
    [
        .. window.Pane.MediaTree.GetVisualDescendants().OfType<TreeRow>()
            .Where(row => row.Node.Id == "cartridge")
            .SelectMany(row => row.Node.AllActions)
            .SelectMany(group => group)
            .Select(action => action.Title)
    ];

    private static bool ShowsText(MainWindow window, string text) =>
        window.GetLogicalDescendants().OfType<TextBlock>().Any(block => block.Text == text);

    // Whether a text is wholly inside the list it scrolls in, and has the room beside what shares its row that it needs.
    private static bool InView(MainWindow window, string text)
    {
        window.UpdateLayout();
        return window.GetVisualDescendants().OfType<TextBlock>().FirstOrDefault(block => block.Text == text) is { } found
            && found.FindAncestorOfType<ScrollViewer>() is { } scroller
            && found.Bounds.Width > 0
            && found.GetVisualParent() is { } line
            && found.Bounds.Right <= line.Bounds.Width
            && found.TranslatePoint(point: default, scroller) is { Y: >= 0 } top
            && top.Y + found.Bounds.Height <= scroller.Bounds.Height;
    }

    // A popup's picture, in a file of its own, as it is a window of its own.
    private static void SavePopup(Popup popup, string path)
    {
        if (TopLevel.GetTopLevel(popup.Child) is not { } root) { return; }
        root.UpdateLayout();
        SavePicture(root, path);
    }

    private static void Press(Control? control, Key key) =>
        control?.RaiseEvent(new KeyEventArgs { RoutedEvent = InputElement.KeyDownEvent, Key = key, Source = control });

    // A check the tour makes; one that fails ends it with exit code 1.
    private static void Expect(bool passed, string what)
    {
        if (!passed) { throw new TourCheckException($"Expected that {what}."); }
        Console.Out.WriteLine($"checked: {what}");
    }

    // A line typed at the machine and entered, at the pace a paste goes in so the keyboard takes every key.
    private static void Type(MachineSession session, string line) => session.Host.Type(line + "\n");

    // The printer row's summary in the Expansions section.
    private static string PrinterRow(MainWindow window) =>
        window.Pane.ExpansionTree.Shown.FirstOrDefault(row => row.Label == "Printer").Description ?? "";

    // A file another program could read while the printer still writes it.
    private static string ReadWhileOpen(string path)
    {
        using FileStream stream = new(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite);
        using StreamReader reader = new(stream);
        return reader.ReadToEnd();
    }

    // The window as it draws itself now, at its own scale.
    private static bool Save(MainWindow window, string path)
    {
        if (window.Screen is { Scaling: not PictureScaling.Sharp, HasPicture: true } screen)
        {
            Rect picture = screen.PictureBounds;
            Rect viewport = new Rect(screen.Bounds.Size).Inflate(0.001);
            if (!viewport.Contains(picture))
            {
                Console.Error.WriteLine($"Fit picture {picture} extends beyond its viewport {screen.Bounds.Size}.");
                return false;
            }

            Console.Out.WriteLine($"fit picture: {picture}; viewport: {screen.Bounds.Size}");
        }

        SavePicture(window, path);
        return true;
    }

    private static void SavePicture(TopLevel window, string path)
    {
        double scale = window.RenderScaling;
        PixelSize size = new((int)(window.ClientSize.Width * scale), (int)(window.ClientSize.Height * scale));
        using RenderTargetBitmap bitmap = new(size, new Vector(96 * scale, 96 * scale));
        bitmap.Render(window);
        bitmap.Save(path, PngBitmapEncoderOptions.Default);
        Console.Out.WriteLine(path);
    }
}