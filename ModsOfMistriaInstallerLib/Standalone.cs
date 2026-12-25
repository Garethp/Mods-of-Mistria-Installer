// See https://aka.ms/new-console-template for more information

using System.Diagnostics;
using Garethp.ModsOfMistriaInstallerLib.Generator;
using Garethp.ModsOfMistriaInstallerLib.GmlMods;
using Garethp.ModsOfMistriaInstallerLib.Lang;
using Garethp.ModsOfMistriaInstallerLib.Tools;

namespace Garethp.ModsOfMistriaInstallerLib;

public static class Standalone
{
    public static void Run(GmlLayerOptions? gmlOptions = null,
        CompileGateMode gateMode = CompileGateMode.Auto)
    {
        var mistriaLocation = MistriaLocator.GetMistriaLocation();
        if (mistriaLocation == null)
        {
            Logger.Log(Resources.CoreMistriaNotFound);
            return;
        }
        
        var modsLocation = MistriaLocator.GetModsLocation(mistriaLocation);

        if (modsLocation is null || !Directory.Exists(modsLocation))
        {
            // On macOS the game location is inside an app bundle, where no mods folder goes.
            var expectedMods = MistriaLocator.IsInsideAppBundle(mistriaLocation)
                ? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "mistria-mods")
                : Path.Combine(mistriaLocation, "mods");

            Logger.Log(Resources.CoreCouldNotGuessModsAt, expectedMods);
            return;
        }

        Logger.Log(Resources.CoreGuessedMistriaAt, mistriaLocation);

        var totalTime = new Stopwatch();
        totalTime.Start();
        
        var installer = new ModInstaller(mistriaLocation, modsLocation,
            MistriaLocator.GetSavesLocation(mistriaLocation));

        var allMods = MistriaLocator.GetMods(mistriaLocation, modsLocation);
        //installer.ValidateMods(allMods);
        
        allMods = allMods
            .Where(mod =>
            {
                if (mod.GetValidation().Status == ValidationStatus.Invalid)
                {
                    Logger.Log(Resources.CoreSkippingModBecauseErrors, mod.GetId());
                    foreach (var error in mod.GetValidation().Errors)
                    {
                        Logger.Log($"  {error.Message}");
                    }
                    
                    return false;
                }

                if (mod.GetValidation().Status == ValidationStatus.Warning)
                {
                    Logger.Log(Resources.CoreModHasWarnings, mod.GetId());
                    foreach (var warning in mod.GetValidation().Warnings)
                    {
                        Logger.Log($"  {warning.Message}");
                    }
                }
                
                return true;
            })
            .ToList();
        
        var result = installer.InstallMods(allMods, (message, timeTaken) =>
        {
            Logger.Log(Resources.CoreInstalledInReporter, message, timeTaken);
        }, gmlOptions, gateMode);

        Logger.Log(result.Summary());
        foreach (var skipped in result.Skipped)
        {
            foreach (var reason in skipped.Reasons)
            {
                Logger.Log(Resources.CoreSkippedModReason, skipped.Id, reason);
            }
        }

        totalTime.Stop();
        Logger.Log(Resources.CoreModsInstalledInTime, totalTime);
    }

    public static void UnInstall()
    {
        var mistriaLocation = MistriaLocator.GetMistriaLocation();
        if (mistriaLocation == null)
        {
            Logger.Log(Resources.CoreMistriaNotFound);
            return;
        }
        
        var installer = new ModInstaller(mistriaLocation, "");
        installer.Uninstall();
    }
}