#!/usr/bin/env python3
"""Writes WhereWasI.xcodeproj without any extra tools.

The project points at folders, not single files (Xcode 16 "synchronized folders"), so new Swift files in
App/, Core/Sources/WhereCore/ or UITests/ are picked up with no change here. Packs/ is copied into the app
whole. Run from the repo root:  python3 tools/make_xcodeproj.py [--team TEAMID] [--bundle-id ID]
"""
import argparse
import hashlib
from pathlib import Path

NAME = "WhereWasI"


def oid(name):
    """Stable 24-character id, so the file only changes when the project really changes."""
    return hashlib.md5(name.encode()).hexdigest()[:24].upper()


def settings(pairs):
    lines = []
    for k, v in pairs.items():
        v = v if v.replace("_", "").replace(".", "").isalnum() else '"%s"' % v.replace('"', '\\"')
        lines.append("\t\t\t\t%s = %s;" % (k, v))
    return "\n".join(lines)


def config(cid, name, pairs):
    return "\t\t%s /* %s */ = {\n\t\t\tisa = XCBuildConfiguration;\n\t\t\tbuildSettings = {\n%s\n\t\t\t};\n\t\t\tname = %s;\n\t\t};" % (
        cid, name, settings(pairs), name)


def build(team, bundle_id):
    ids = {k: oid(k) for k in [
        "project", "main", "products", "app.group", "core.group", "uitests.group", "packs.ref", "app.product",
        "uitests.product", "app.target", "uitests.target", "app.sources", "app.frameworks", "app.resources",
        "uitests.sources", "uitests.frameworks", "uitests.resources", "packs.build", "proxy", "dependency",
        "proj.list", "proj.debug", "proj.release", "app.list", "app.debug", "app.release", "ui.list", "ui.debug",
        "ui.release"]}
    common = {
        "ALWAYS_SEARCH_USER_PATHS": "NO", "CLANG_ENABLE_MODULES": "YES", "ENABLE_STRICT_OBJC_MSGSEND": "YES",
        "IPHONEOS_DEPLOYMENT_TARGET": "26.0", "SDKROOT": "iphoneos", "SWIFT_VERSION": "5.0",
        "MTL_FAST_MATH": "YES", "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
    }
    proj_debug = dict(common, DEBUG_INFORMATION_FORMAT="dwarf", ENABLE_TESTABILITY="YES", ONLY_ACTIVE_ARCH="YES",
                      SWIFT_OPTIMIZATION_LEVEL="-Onone", SWIFT_ACTIVE_COMPILATION_CONDITIONS="DEBUG $(inherited)",
                      GCC_OPTIMIZATION_LEVEL="0")
    proj_release = dict(common, DEBUG_INFORMATION_FORMAT="dwarf-with-dsym", SWIFT_COMPILATION_MODE="wholemodule",
                        VALIDATE_PRODUCT="YES")
    app = {
        "CODE_SIGN_STYLE": "Automatic", "DEVELOPMENT_TEAM": team, "PRODUCT_BUNDLE_IDENTIFIER": bundle_id,
        "PRODUCT_NAME": "$(TARGET_NAME)", "CURRENT_PROJECT_VERSION": "1", "MARKETING_VERSION": "1.0",
        "GENERATE_INFOPLIST_FILE": "YES", "INFOPLIST_KEY_CFBundleDisplayName": "Where Was I",
        "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES",
        "INFOPLIST_KEY_UILaunchScreen_Generation": "YES",
        "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait",
        "INFOPLIST_KEY_UIFileSharingEnabled": "YES", "INFOPLIST_KEY_LSSupportsOpeningDocumentsInPlace": "YES",
        "INFOPLIST_KEY_NSSpeechRecognitionUsageDescription": "To turn your spoken questions and notes into text, on the phone.",
        "INFOPLIST_KEY_NSMicrophoneUsageDescription": "To hear questions and flag notes you say out loud.",
        "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @executable_path/Frameworks", "TARGETED_DEVICE_FAMILY": "1",
        "ENABLE_PREVIEWS": "YES", "SWIFT_EMIT_LOC_STRINGS": "YES", "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
    }
    ui = {
        "CODE_SIGN_STYLE": "Automatic", "DEVELOPMENT_TEAM": team, "PRODUCT_BUNDLE_IDENTIFIER": bundle_id + ".uitests",
        "PRODUCT_NAME": "$(TARGET_NAME)", "GENERATE_INFOPLIST_FILE": "YES", "TARGETED_DEVICE_FAMILY": "1",
        "TEST_TARGET_NAME": NAME, "CURRENT_PROJECT_VERSION": "1", "MARKETING_VERSION": "1.0",
    }
    i = ids
    o = []
    o.append("// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {\n\t};\n\tobjectVersion = 77;\n\tobjects = {\n")
    o.append("\t\t%s /* Packs in Resources */ = {isa = PBXBuildFile; fileRef = %s /* Packs */; };\n" % (i["packs.build"], i["packs.ref"]))
    o.append("\t\t%s = {isa = PBXContainerItemProxy; containerPortal = %s; proxyType = 1; remoteGlobalIDString = %s; remoteInfo = %s; };\n"
             % (i["proxy"], i["project"], i["app.target"], NAME))
    o.append("\t\t%s /* %s.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = %s.app; sourceTree = BUILT_PRODUCTS_DIR; };\n" % (i["app.product"], NAME, NAME))
    o.append("\t\t%s /* WhereUITests.xctest */ = {isa = PBXFileReference; explicitFileType = wrapper.cfbundle; includeInIndex = 0; path = WhereUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR; };\n" % i["uitests.product"])
    o.append("\t\t%s /* Packs */ = {isa = PBXFileReference; lastKnownFileType = folder; path = Packs; sourceTree = \"<group>\"; };\n" % i["packs.ref"])
    for key, path in (("app.group", "App"), ("core.group", "Core/Sources/WhereCore"), ("uitests.group", "UITests")):
        o.append("\t\t%s /* %s */ = {isa = PBXFileSystemSynchronizedRootGroup; path = %s; sourceTree = \"<group>\"; };\n" % (i[key], path, path))
    for key in ("app.frameworks", "uitests.frameworks"):
        o.append("\t\t%s = {isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };\n" % i[key])
    o.append("\t\t%s = {isa = PBXGroup; children = (%s, %s, %s, %s, %s); sourceTree = \"<group>\"; };\n" % (
        i["main"], i["app.group"], i["core.group"], i["uitests.group"], i["packs.ref"], i["products"]))
    o.append("\t\t%s /* Products */ = {isa = PBXGroup; children = (%s, %s); name = Products; sourceTree = \"<group>\"; };\n" % (
        i["products"], i["app.product"], i["uitests.product"]))
    o.append("""\t\t%s /* %s */ = {
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = %s;
\t\t\tbuildPhases = (%s, %s, %s);
\t\t\tbuildRules = ();
\t\t\tdependencies = ();
\t\t\tfileSystemSynchronizedGroups = (%s, %s);
\t\t\tname = %s;
\t\t\tproductName = %s;
\t\t\tproductReference = %s;
\t\t\tproductType = "com.apple.product-type.application";
\t\t};
""" % (i["app.target"], NAME, i["app.list"], i["app.sources"], i["app.frameworks"], i["app.resources"],
       i["app.group"], i["core.group"], NAME, NAME, i["app.product"]))
    o.append("""\t\t%s /* WhereUITests */ = {
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = %s;
\t\t\tbuildPhases = (%s, %s, %s);
\t\t\tbuildRules = ();
\t\t\tdependencies = (%s);
\t\t\tfileSystemSynchronizedGroups = (%s);
\t\t\tname = WhereUITests;
\t\t\tproductName = WhereUITests;
\t\t\tproductReference = %s;
\t\t\tproductType = "com.apple.product-type.bundle.ui-testing";
\t\t};
""" % (i["uitests.target"], i["ui.list"], i["uitests.sources"], i["uitests.frameworks"], i["uitests.resources"],
       i["dependency"], i["uitests.group"], i["uitests.product"]))
    o.append("""\t\t%s /* Project object */ = {
\t\t\tisa = PBXProject;
\t\t\tattributes = {
\t\t\t\tBuildIndependentTargetsInParallel = 1;
\t\t\t\tLastSwiftUpdateCheck = 2600;
\t\t\t\tLastUpgradeCheck = 2600;
\t\t\t\tTargetAttributes = {
\t\t\t\t\t%s = {CreatedOnToolsVersion = 26.0; };
\t\t\t\t\t%s = {CreatedOnToolsVersion = 26.0; TestTargetID = %s; };
\t\t\t\t};
\t\t\t};
\t\t\tbuildConfigurationList = %s;
\t\t\tdevelopmentRegion = en;
\t\t\thasScannedForEncodings = 0;
\t\t\tknownRegions = (en, Base);
\t\t\tmainGroup = %s;
\t\t\tminimizedProjectReferenceProxies = 1;
\t\t\tpreferredProjectObjectVersion = 77;
\t\t\tproductRefGroup = %s;
\t\t\tprojectDirPath = "";
\t\t\tprojectRoot = "";
\t\t\ttargets = (%s, %s);
\t\t};
""" % (i["project"], i["app.target"], i["uitests.target"], i["app.target"], i["proj.list"], i["main"], i["products"],
       i["app.target"], i["uitests.target"]))
    o.append("\t\t%s = {isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = (%s); runOnlyForDeploymentPostprocessing = 0; };\n" % (i["app.resources"], i["packs.build"]))
    o.append("\t\t%s = {isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };\n" % i["uitests.resources"])
    for key in ("app.sources", "uitests.sources"):
        o.append("\t\t%s = {isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; };\n" % i[key])
    o.append("\t\t%s = {isa = PBXTargetDependency; target = %s; targetProxy = %s; };\n" % (i["dependency"], i["app.target"], i["proxy"]))
    o.append(config(i["proj.debug"], "Debug", proj_debug) + "\n")
    o.append(config(i["proj.release"], "Release", proj_release) + "\n")
    o.append(config(i["app.debug"], "Debug", app) + "\n")
    o.append(config(i["app.release"], "Release", app) + "\n")
    o.append(config(i["ui.debug"], "Debug", ui) + "\n")
    o.append(config(i["ui.release"], "Release", ui) + "\n")
    for lst, d, r in (("proj.list", "proj.debug", "proj.release"), ("app.list", "app.debug", "app.release"),
                      ("ui.list", "ui.debug", "ui.release")):
        o.append("\t\t%s = {isa = XCConfigurationList; buildConfigurations = (%s, %s); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; };\n" % (
            i[lst], i[d], i[r]))
    o.append("\t};\n\trootObject = %s /* Project object */;\n}\n" % i["project"])
    return "".join(o), ids


SCHEME = """<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "2600" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{app}" BuildableName = "{name}.app" BlueprintName = "{name}" ReferencedContainer = "container:{name}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
         <TestableReference skipped = "NO">
            <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{ui}" BuildableName = "WhereUITests.xctest" BlueprintName = "WhereUITests" ReferencedContainer = "container:{name}.xcodeproj">
            </BuildableReference>
         </TestableReference>
      </Testables>
   </TestAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference BuildableIdentifier = "primary" BlueprintIdentifier = "{app}" BuildableName = "{name}.app" BlueprintName = "{name}" ReferencedContainer = "container:{name}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--team", default="")
    parser.add_argument("--bundle-id", default="com.screenersbear.wherewasi")
    args = parser.parse_args()
    text, ids = build(args.team, args.bundle_id)
    proj = Path(NAME + ".xcodeproj")
    (proj / "xcshareddata" / "xcschemes").mkdir(parents=True, exist_ok=True)
    (proj / "project.pbxproj").write_text(text)
    scheme = SCHEME.replace("{app}", ids["app.target"]).replace("{ui}", ids["uitests.target"]).replace("{name}", NAME)
    (proj / "xcshareddata" / "xcschemes" / (NAME + ".xcscheme")).write_text(scheme)
    print("Wrote %s" % proj)


if __name__ == "__main__":
    main()
