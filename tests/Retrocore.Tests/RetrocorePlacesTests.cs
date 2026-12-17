// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using Retrocore.Hosting;
using System.Text.Json.Nodes;

namespace Retrocore.Tests;

/// <summary>
///  Where Retrocore keeps its files: each system's places, the variables that move them, and the Windows places the
///  hosts used before <see cref="RetrocorePlaces"/>, so no existing journal, history, backup or setting moves.
/// </summary>
[TestClass]
public sealed class RetrocorePlacesTests
{
    /// <summary>
    ///  Windows' places: the settings in roaming AppData, local data in local AppData, the data folder in Documents and
    ///  the cache in the profile folder.
    /// </summary>
    [TestMethod]
    public void WindowsPlaces()
    {
        RetrocorePlaces places = Places(
            @"C:\Users\pat\AppData\Roaming",
            @"C:\Users\pat\AppData\Local",
            @"C:\Users\pat\Documents",
            @"C:\Users\pat");

        places.Settings.Should().Be(Path.Join(@"C:\Users\pat\AppData\Roaming", "Retrocore", "settings.json"));
        places.LocalData.Should().Be(Path.Join(@"C:\Users\pat\AppData\Local", "Retrocore"));
        places.DataFolder.Should().Be(Path.Join(@"C:\Users\pat\Documents", "Retrocore"));
        places.Cache.Should().Be(Path.Join(@"C:\Users\pat", "Retrocore"));
        places.LocationsFile.Should().Be(Path.Join(@"C:\Users\pat\AppData\Local", "Retrocore", "locations.json"));
    }

    /// <summary>
    ///  macOS's places: the settings beside local data in Application Support, which .NET gives for both.
    /// </summary>
    [TestMethod]
    public void MacPlaces()
    {
        const string Support = "/Users/pat/Library/Application Support";
        RetrocorePlaces places = Places(Support, Support, "/Users/pat/Documents", "/Users/pat");

        places.Settings.Should().Be(Path.Join(Support, "Retrocore", "settings.json"));
        places.LocalData.Should().Be(Path.Join(Support, "Retrocore"));
        places.Settings.Should().Be(Path.Join(places.LocalData, "settings.json"), "the settings sit beside local data");
        places.DataFolder.Should().Be(Path.Join("/Users/pat/Documents", "Retrocore"));
        places.Cache.Should().Be(Path.Join("/Users/pat", "Retrocore"));
    }

    /// <summary>
    ///  Linux's places: the settings in <c>~/.config</c>, local data in <c>~/.local/share</c>, and the data folder in
    ///  Documents.
    /// </summary>
    [TestMethod]
    public void LinuxPlaces()
    {
        RetrocorePlaces places = Linux();

        places.Settings.Should().Be(Path.Join("/home/pat/.config", "Retrocore", "settings.json"));
        places.LocalData.Should().Be(Path.Join("/home/pat/.local/share", "Retrocore"));
        places.DataFolder.Should().Be(Path.Join("/home/pat/Documents", "Retrocore"));
        places.Cache.Should().Be(Path.Join("/home/pat", "Retrocore"));
    }

    /// <summary>
    ///  A Linux account without a Documents folder keeps its data folder in the home folder, where the cache also is.
    /// </summary>
    [TestMethod]
    public void LinuxWithoutDocuments()
    {
        RetrocorePlaces missing = Places(
            "/home/pat/.config",
            "/home/pat/.local/share",
            "/home/pat/Documents",
            "/home/pat",
            exists: _ => false);

        missing.DataFolder.Should().Be(Path.Join("/home/pat", "Retrocore"));

        RetrocorePlaces unnamed = Places("/home/pat/.config", "/home/pat/.local/share", "", "/home/pat");
        unnamed.DataFolder.Should().Be(Path.Join("/home/pat", "Retrocore"), "no Documents folder is named");
    }

    /// <summary>
    ///  A system that cannot name its special folders, as Windows cannot when a profile is not loaded, keeps every
    ///  place in the temporary folder rather than in a path relative to the working folder.
    /// </summary>
    [TestMethod]
    public void NoSpecialFoldersMeansTheTemporaryFolder()
    {
        RetrocorePlaces places = Places("", "", "", "");
        string temp = Path.GetTempPath();

        places.Settings.Should().Be(Path.Join(temp, "Retrocore", "settings.json"));
        places.LocalData.Should().Be(Path.Join(temp, "Retrocore"));
        places.DataFolder.Should().Be(Path.Join(temp, "Retrocore"));
        places.Cache.Should().Be(Path.Join(temp, "Retrocore"));
        Path.IsPathFullyQualified(places.LocationsFile).Should().BeTrue();
    }

    /// <summary>
    ///  Each place's variable moves it, and a variable that is set but empty means the place's default, as
    ///  <c>${env:RETROCORE_CACHE}</c> gives when it is not set.
    /// </summary>
    [TestMethod]
    public void VariablesMoveEachPlace()
    {
        Dictionary<string, string> variables = new()
        {
            [RetrocorePlaces.SettingsVariable] = "/test/settings.json",
            [RetrocorePlaces.LocalDataVariable] = "/test/local",
            [RetrocorePlaces.DataFolderVariable] = "/test/data",
            [RetrocorePlaces.CacheVariable] = "/test/cache",
        };

        RetrocorePlaces moved = Linux(variables);
        moved.Settings.Should().Be("/test/settings.json");
        moved.LocalData.Should().Be("/test/local");
        moved.DataFolder.Should().Be("/test/data");
        moved.Cache.Should().Be("/test/cache");
        moved.LocationsFile.Should().Be(Path.Join("/test/local", "locations.json"));

        foreach (string name in variables.Keys) { variables[name] = ""; }
        RetrocorePlaces empty = Linux(variables);
        empty.Settings.Should().Be(Path.Join("/home/pat/.config", "Retrocore", "settings.json"));
        empty.LocalData.Should().Be(Path.Join("/home/pat/.local/share", "Retrocore"));
        empty.DataFolder.Should().Be(Path.Join("/home/pat/Documents", "Retrocore"));
        empty.Cache.Should().Be(Path.Join("/home/pat", "Retrocore"), "an empty RETROCORE_CACHE is the cache's default");
    }

    /// <summary>
    ///  On this system, with no variables, the places are the ones the hosts worked out for themselves before: the
    ///  settings and local data from the special folders as .NET verifies them, and the cache in the profile folder.
    /// </summary>
    [TestMethod]
    public void ThisSystemsPlacesAreUnchanged()
    {
        RetrocorePlaces places = new(PlaceFolders.System with { Variable = _ => null });

        string roaming = Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData);
        string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        string profile = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);

        // .NET gives an empty path for a folder that is not there, where the hosts made relative paths before.
        if (roaming.Length > 0)
        {
            places.Settings.Should().Be(Path.Join(roaming, "Retrocore", "settings.json"));
        }
        else
        {
            Path.IsPathFullyQualified(places.Settings).Should().BeTrue("the settings are where .NET names them, not relative");
        }

        if (local.Length > 0)
        {
            places.LocalData.Should().Be(Path.Join(local, "Retrocore"));
        }
        else
        {
            Path.IsPathFullyQualified(places.LocalData).Should().BeTrue("local data is where .NET names it, not relative");
        }

        if (profile.Length > 0)
        {
            places.Cache.Should().Be(Path.Join(profile, "Retrocore"));
        }
        else
        {
            Path.IsPathFullyQualified(places.Cache).Should().BeTrue("the cache is where .NET names it, not relative");
        }
    }

    /// <summary>
    ///  The hosts' own places come from <see cref="RetrocorePlaces.Current"/>: local data, the cache and Retrocore
    ///  Desktop's settings.
    /// </summary>
    [TestMethod]
    public void HostsUseThePlaces()
    {
        LocalData.Root.Should().Be(RetrocorePlaces.Current.LocalData);
        LocalData.Root.Should().Be(TestLocalData.Root, "the tests' local data is moved by its variable");
        Retrocore.Hosting.Project.BootMedia.CacheDirectory.Should().Be(RetrocorePlaces.Current.Cache);
        ExternalTestData.Root.Should().Be(RetrocorePlaces.Current.Cache);
        Retrocore.Desktop.DesktopSettings.DefaultPath.Should().Be(RetrocorePlaces.Current.Settings);
    }

    /// <summary>
    ///  <c>retrocore/places</c> gives each place, and the default data folder is the one <c>locations.json</c> marks,
    ///  else the built-in one.
    /// </summary>
    [TestMethod]
    public void DescribeGivesThePlaces()
    {
        string root = Path.Join(Path.GetTempPath(), $"retrocore-places-{Guid.NewGuid():N}");
        Dictionary<string, string> variables = new() { [RetrocorePlaces.LocalDataVariable] = root };
        try
        {
            RetrocorePlaces places = Linux(variables);

            JsonObject none = places.Describe();
            (none["settings"]?.GetValue<string>()).Should().Be(places.Settings);
            (none["localData"]?.GetValue<string>()).Should().Be(root);
            (none["cache"]?.GetValue<string>()).Should().Be(places.Cache);
            (none["locations"]?.GetValue<string>()).Should().Be(places.LocationsFile);
            (none["dataFolder"]?.GetValue<string>()).Should().Be(places.DataFolder);
            (none["dataFolders"]?.AsArray()).Should().BeEmpty();
            (none["libraries"]?.AsArray()).Should().BeEmpty();
            none.ContainsKey("locationsError").Should().BeFalse();

            Locations locations = new();
            locations.DataFolders.Add(new DataFolderLocation("/nas/retro"));
            locations.DataFolders.Add(new DataFolderLocation("/home/pat/Retro", IsDefault: true));
            locations.Libraries.Add(new LibraryLocation("/mirrors/asimov", ReadOnly: true));
            locations.Save(places.LocationsFile);

            JsonObject listed = places.Describe();
            (listed["dataFolder"]?.GetValue<string>()).Should().Be("/home/pat/Retro");
            (listed["dataFolders"]?.AsArray()).Should().HaveCount(2);
            (listed["libraries"]?[0]?["readOnly"]?.GetValue<bool>()).Should().BeTrue();

            variables[RetrocorePlaces.DataFolderVariable] = "/test/data";
            (places.Describe()["dataFolder"]?.GetValue<string>()).Should().Be("/test/data", "the variable wins");
            variables.Remove(RetrocorePlaces.DataFolderVariable);

            File.WriteAllText(places.LocationsFile, "not json");
            JsonObject broken = places.Describe();
            (broken["locationsError"]?.GetValue<string>()).Should().Contain("not JSON");
            (broken["dataFolder"]?.GetValue<string>()).Should().Be(places.DataFolder);
        }
        finally
        {
            if (Directory.Exists(root)) { Directory.Delete(root, recursive: true); }
        }
    }

    // Linux's places, with the given variables.
    private static RetrocorePlaces Linux(Dictionary<string, string>? variables = null) =>
        Places("/home/pat/.config", "/home/pat/.local/share", "/home/pat/Documents", "/home/pat", variables);

    // Places from the given folders, with the given variables and every folder there unless said otherwise.
    private static RetrocorePlaces Places(
        string roaming,
        string local,
        string documents,
        string profile,
        Dictionary<string, string>? variables = null,
        Func<string, bool>? exists = null)
    {
        return new(new PlaceFolders(
            roaming,
            local,
            documents,
            profile,
            name => variables?.GetValueOrDefault(name),
            exists ?? (_ => true)));
    }
}
