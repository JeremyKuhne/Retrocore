// Copyright (c) 2025 Jeremy W Kuhne
// SPDX-License-Identifier: MIT
// See LICENSE file in the project root for full license information

using System.Text.Json.Nodes;
using Retrocore.Hosting;

namespace Retrocore.Debug.Language;

internal static partial class LanguageHost
{
    // A machine set up while it is off, for the Machine and Drives views with no debug session.
    static partial void ServeMachine(JsonRpcServer server)
    {
        server.OnRequest("retrocore/machine/describe", parameters => OffMachine.Describe(parameters ?? []));
        server.OnRequest("retrocore/machine/change", parameters => OffMachine.Change(parameters ?? []));
        server.OnRequest("retrocore/machine/blankKept", parameters => OffMachine.BlankKept(parameters ?? []));
        server.OnRequest("retrocore/machine/history", parameters => OffMachine.History(parameters ?? []));

        // The machine files: the data folders', the workspace's and the recent quick starts, with the ones starred.
        server.OnRequest("retrocore/machines/list", parameters => MachineLibrary.Current.List(parameters ?? []));
        server.OnRequest("retrocore/machines/create", parameters => MachineLibrary.Current.Create(parameters ?? []));
        server.OnRequest("retrocore/machines/update", parameters => MachineLibrary.Current.Update(parameters ?? []));
        server.OnRequest("retrocore/machines/keep", parameters => MachineLibrary.Current.Keep(parameters ?? []));
        server.OnRequest("retrocore/machines/used", parameters => MachineLibrary.Current.Used(parameters ?? []));
        server.OnRequest("retrocore/machines/star", parameters => MachineLibrary.Current.Star(parameters ?? []));

        // The libraries, and their images a drive takes and a machine runs, from each library's index.
        server.OnRequest("retrocore/libraries/list", parameters => MediaLibraries.List(parameters ?? []));
        server.OnRequest("retrocore/libraries/images", parameters => MediaLibraries.Images(parameters ?? []));

        // A machine's unsaved media copied beside its file, as its debug session ends.
        server.OnRequest("retrocore/machines/mirror", parameters => UnsavedMirror.Request(parameters ?? []));

        // The roaming settings, which own the media history's settings; the extension's Drives view writes them here.
        string settings = RetrocorePlaces.Current.Settings;
        server.OnRequest("retrocore/settings/get", (JsonObject? _) => (JsonNode?)SharedSettings.Describe(settings));
        server.OnRequest("retrocore/settings/set", parameters => SharedSettings.Set(settings, parameters ?? []));
    }
}
