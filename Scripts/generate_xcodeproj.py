#!/usr/bin/env python3
"""Generates Xcode/Still Here.xcodeproj from the sources in Sources/StillHere.

The SwiftPM package is the fast development loop; this project is what you open
to archive and upload to App Store Connect. Re-run it after adding a file:

    python3 Scripts/generate_xcodeproj.py

Everything it writes is derived from the tree, so the project is disposable —
never hand-edit it, change this script instead.
"""
import hashlib
import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROJECT_DIR = os.path.join(ROOT, "Xcode", "Still Here.xcodeproj")

BUNDLE_ID = "com.rajatharne.stillhere"
PRODUCT_NAME = "Still Here"
DEPLOYMENT_TARGET = "13.0"
MARKETING_VERSION = "1.0"
PROJECT_VERSION = "1"
SWIFT_VERSION = "5.0"

# Development-only screenshot tooling never reaches the shipping binary.
EXCLUDED_DIRS = {"Debug"}


def uid(*parts):
    """Stable 24-character hex identifiers so regenerating produces no diff."""
    digest = hashlib.sha1("::".join(parts).encode()).hexdigest().upper()
    return digest[:24]


def collect_sources():
    base = os.path.join(ROOT, "Sources", "StillHere")
    found = []
    for dirpath, dirnames, filenames in os.walk(base):
        dirnames[:] = [d for d in dirnames if d not in EXCLUDED_DIRS]
        for name in sorted(filenames):
            if name.endswith(".swift"):
                found.append(os.path.relpath(os.path.join(dirpath, name), ROOT))
    return sorted(found)


RESOURCES = ["App/Assets.xcassets"]


def main():
    sources = collect_sources()
    files = sources + RESOURCES

    file_refs, build_files, group_children = [], [], {}
    source_phase_files, resource_phase_files = [], []

    for path in files:
        ref = uid("ref", path)
        bf = uid("bf", path)
        name = os.path.basename(path)
        is_resource = path in RESOURCES
        ftype = ("folder.assetcatalog" if is_resource else "sourcecode.swift")
        file_refs.append(
            f'\t\t{ref} /* {name} */ = {{isa = PBXFileReference; '
            f'lastKnownFileType = {ftype}; name = "{name}"; '
            f'path = "../{path}"; sourceTree = "<group>"; }};'
        )
        build_files.append(
            f'\t\t{bf} /* {name} */ = {{isa = PBXBuildFile; '
            f'fileRef = {ref} /* {name} */; }};'
        )
        (resource_phase_files if is_resource else source_phase_files).append(
            f'\t\t\t\t{bf} /* {name} */,'
        )
        group = "Resources" if is_resource else os.path.dirname(path).split(os.sep)[-1]
        group_children.setdefault(group, []).append((ref, name))

    # Supporting files that are referenced but not compiled.
    support = {
        "Info-Xcode.plist": "App/Info-Xcode.plist",
        "StillHere.entitlements": "App/StillHere.entitlements",
        "StillHere-DeveloperID.entitlements": "App/StillHere-DeveloperID.entitlements",
    }
    for name, path in support.items():
        ref = uid("ref", path)
        file_refs.append(
            f'\t\t{ref} /* {name} */ = {{isa = PBXFileReference; '
            f'lastKnownFileType = text.plist.xml; name = "{name}"; '
            f'path = "../{path}"; sourceTree = "<group>"; }};'
        )
        group_children.setdefault("Supporting Files", []).append((ref, name))

    product_ref = uid("product")
    file_refs.append(
        f'\t\t{product_ref} /* {PRODUCT_NAME}.app */ = {{isa = PBXFileReference; '
        f'explicitFileType = wrapper.application; includeInIndex = 0; '
        f'path = "{PRODUCT_NAME}.app"; sourceTree = BUILT_PRODUCTS_DIR; }};'
    )

    # ---- Groups -------------------------------------------------------------
    group_defs = []
    subgroup_refs = []
    for group in sorted(group_children):
        gref = uid("group", group)
        subgroup_refs.append(f'\t\t\t\t{gref} /* {group} */,')
        children = "\n".join(
            f'\t\t\t\t{ref} /* {name} */,' for ref, name in sorted(group_children[group], key=lambda x: x[1])
        )
        group_defs.append(
            f'\t\t{gref} /* {group} */ = {{\n'
            f'\t\t\tisa = PBXGroup;\n'
            f'\t\t\tchildren = (\n{children}\n\t\t\t);\n'
            f'\t\t\tname = "{group}";\n'
            f'\t\t\tsourceTree = "<group>";\n'
            f'\t\t}};'
        )

    products_group = uid("group", "Products")
    group_defs.append(
        f'\t\t{products_group} /* Products */ = {{\n'
        f'\t\t\tisa = PBXGroup;\n'
        f'\t\t\tchildren = (\n\t\t\t\t{product_ref} /* {PRODUCT_NAME}.app */,\n\t\t\t);\n'
        f'\t\t\tname = Products;\n'
        f'\t\t\tsourceTree = "<group>";\n'
        f'\t\t}};'
    )

    root_group = uid("group", "root")
    group_defs.append(
        f'\t\t{root_group} = {{\n'
        f'\t\t\tisa = PBXGroup;\n'
        f'\t\t\tchildren = (\n'
        + "\n".join(subgroup_refs) + "\n"
        f'\t\t\t\t{products_group} /* Products */,\n'
        f'\t\t\t);\n'
        f'\t\t\tsourceTree = "<group>";\n'
        f'\t\t}};'
    )

    ids = {
        "project": uid("project"),
        "target": uid("target"),
        "sources_phase": uid("phase", "sources"),
        "resources_phase": uid("phase", "resources"),
        "frameworks_phase": uid("phase", "frameworks"),
        "project_config_list": uid("cfglist", "project"),
        "target_config_list": uid("cfglist", "target"),
        "project_debug": uid("cfg", "project", "debug"),
        "project_release": uid("cfg", "project", "release"),
        "target_debug": uid("cfg", "target", "debug"),
        "target_release": uid("cfg", "target", "release"),
    }

    shared_project_settings = f"""
				ALWAYS_SEARCH_USER_PATHS = NO;
				ARCHS = "$(ARCHS_STANDARD)";
				CLANG_ENABLE_OBJC_ARC = YES;
				COPY_PHASE_STRIP = NO;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				GCC_NO_COMMON_BLOCKS = YES;
				MACOSX_DEPLOYMENT_TARGET = {DEPLOYMENT_TARGET};
				SDKROOT = macosx;
				SWIFT_VERSION = {SWIFT_VERSION};
				CLANG_WARN_DOCUMENTATION_COMMENTS = YES;
				CLANG_WARN_UNREACHABLE_CODE = YES;
				GCC_WARN_UNDECLARED_SELECTOR = YES;
				SWIFT_STRICT_CONCURRENCY = minimal;
"""

    shared_target_settings = f"""
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CODE_SIGN_ENTITLEMENTS = "../App/StillHere.entitlements";
				CODE_SIGN_STYLE = Automatic;
				COMBINE_HIDPI_IMAGES = YES;
				CURRENT_PROJECT_VERSION = {PROJECT_VERSION};
				ENABLE_HARDENED_RUNTIME = YES;
				INFOPLIST_FILE = "../App/Info-Xcode.plist";
				INSTALL_PATH = "$(LOCAL_APPS_DIR)";
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/../Frameworks",
				);
				MARKETING_VERSION = {MARKETING_VERSION};
				PRODUCT_BUNDLE_IDENTIFIER = {BUNDLE_ID};
				PRODUCT_NAME = "{PRODUCT_NAME}";
				SWIFT_EMIT_LOC_STRINGS = YES;
"""

    pbxproj = f"""// !$*UTF8*$!
{{
	archiveVersion = 1;
	classes = {{
	}};
	objectVersion = 56;
	objects = {{

/* Begin PBXBuildFile section */
{chr(10).join(sorted(build_files))}
/* End PBXBuildFile section */

/* Begin PBXFileReference section */
{chr(10).join(sorted(file_refs))}
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		{ids['frameworks_phase']} /* Frameworks */ = {{
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
{chr(10).join(group_defs)}
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		{ids['target']} /* {PRODUCT_NAME} */ = {{
			isa = PBXNativeTarget;
			buildConfigurationList = {ids['target_config_list']};
			buildPhases = (
				{ids['sources_phase']} /* Sources */,
				{ids['frameworks_phase']} /* Frameworks */,
				{ids['resources_phase']} /* Resources */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = "{PRODUCT_NAME}";
			productName = "{PRODUCT_NAME}";
			productReference = {product_ref} /* {PRODUCT_NAME}.app */;
			productType = "com.apple.product-type.application";
		}};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		{ids['project']} /* Project object */ = {{
			isa = PBXProject;
			attributes = {{
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1600;
				LastUpgradeCheck = 1600;
				TargetAttributes = {{
					{ids['target']} = {{
						CreatedOnToolsVersion = 16.0;
					}};
				}};
			}};
			buildConfigurationList = {ids['project_config_list']};
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = {root_group};
			productRefGroup = {products_group} /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				{ids['target']} /* {PRODUCT_NAME} */,
			);
		}};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		{ids['resources_phase']} /* Resources */ = {{
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{chr(10).join(sorted(resource_phase_files))}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		{ids['sources_phase']} /* Sources */ = {{
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
{chr(10).join(sorted(source_phase_files))}
			);
			runOnlyForDeploymentPostprocessing = 0;
		}};
/* End PBXSourcesBuildPhase section */

/* Begin XCBuildConfiguration section */
		{ids['project_debug']} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{{shared_project_settings}				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_TESTABILITY = YES;
				GCC_OPTIMIZATION_LEVEL = 0;
				GCC_PREPROCESSOR_DEFINITIONS = (
					"DEBUG=1",
					"$(inherited)",
				);
				MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;
				ONLY_ACTIVE_ARCH = YES;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = "DEBUG $(inherited)";
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
			}};
			name = Debug;
		}};
		{ids['project_release']} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{{shared_project_settings}				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				ENABLE_NS_ASSERTIONS = NO;
				MTL_ENABLE_DEBUG_INFO = NO;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_OPTIMIZATION_LEVEL = "-O";
			}};
			name = Release;
		}};
		{ids['target_debug']} /* Debug */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{{shared_target_settings}			}};
			name = Debug;
		}};
		{ids['target_release']} /* Release */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{{shared_target_settings}			}};
			name = Release;
		}};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		{ids['project_config_list']} = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{ids['project_debug']} /* Debug */,
				{ids['project_release']} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
		{ids['target_config_list']} = {{
			isa = XCConfigurationList;
			buildConfigurations = (
				{ids['target_debug']} /* Debug */,
				{ids['target_release']} /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		}};
/* End XCConfigurationList section */
	}};
	rootObject = {ids['project']} /* Project object */;
}}
"""

    shutil.rmtree(PROJECT_DIR, ignore_errors=True)
    os.makedirs(os.path.join(PROJECT_DIR, "project.xcworkspace", "xcshareddata"), exist_ok=True)
    with open(os.path.join(PROJECT_DIR, "project.pbxproj"), "w") as handle:
        handle.write(pbxproj)

    with open(os.path.join(PROJECT_DIR, "project.xcworkspace", "contents.xcworkspacedata"), "w") as handle:
        handle.write(
            '<?xml version="1.0" encoding="UTF-8"?>\n'
            '<Workspace version = "1.0">\n'
            '   <FileRef location = "self:">\n'
            '   </FileRef>\n'
            '</Workspace>\n'
        )

    # A shared scheme, so the project opens ready to Run and Archive.
    schemes_dir = os.path.join(PROJECT_DIR, "xcshareddata", "xcschemes")
    os.makedirs(schemes_dir, exist_ok=True)
    scheme = f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion = "1600" version = "1.7">
   <BuildAction parallelizeBuildables = "YES" buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry buildForTesting = "YES" buildForRunning = "YES" buildForProfiling = "YES" buildForArchiving = "YES" buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{ids['target']}"
               BuildableName = "{PRODUCT_NAME}.app"
               BlueprintName = "{PRODUCT_NAME}"
               ReferencedContainer = "container:{PRODUCT_NAME}.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
      </Testables>
   </TestAction>
   <LaunchAction buildConfiguration = "Debug" selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle = "0" useCustomWorkingDirectory = "NO" ignoresPersistentStateOnLaunch = "NO" debugDocumentVersioning = "YES" debugServiceExtension = "internal" allowLocationSimulation = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{ids['target']}"
            BuildableName = "{PRODUCT_NAME}.app"
            BlueprintName = "{PRODUCT_NAME}"
            ReferencedContainer = "container:{PRODUCT_NAME}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction buildConfiguration = "Release" shouldUseLaunchSchemeArgsEnv = "YES" savedToolIdentifier = "" useCustomWorkingDirectory = "NO" debugDocumentVersioning = "YES">
      <BuildableProductRunnable runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{ids['target']}"
            BuildableName = "{PRODUCT_NAME}.app"
            BlueprintName = "{PRODUCT_NAME}"
            ReferencedContainer = "container:{PRODUCT_NAME}.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction buildConfiguration = "Release" revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
'''
    with open(os.path.join(schemes_dir, f"{PRODUCT_NAME}.xcscheme"), "w") as handle:
        handle.write(scheme)

    print(f"Wrote {PROJECT_DIR}")
    print(f"  {len(sources)} source files, {len(RESOURCES)} resource(s)")


if __name__ == "__main__":
    main()
