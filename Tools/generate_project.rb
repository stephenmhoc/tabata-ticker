require "fileutils"
require "xcodeproj"

ROOT = File.expand_path("..", __dir__)
PROJECT_PATH = File.join(ROOT, "Tabata.xcodeproj")
APP_DISPLAY_NAME = "Tabata Ticker"
APPLE_TEAM_ID = "8G4H6268W7"
BUNDLE_ID = "com.merimerimeri.tabataticker"
WATCH_BUNDLE_ID = "#{BUNDLE_ID}.watchkitapp"
LIVE_ACTIVITY_BUNDLE_ID = "#{BUNDLE_ID}.liveactivity"
BETA_BUNDLE_ID = "#{BUNDLE_ID}.beta"
BETA_WATCH_BUNDLE_ID = "#{BETA_BUNDLE_ID}.watchkitapp"
BETA_LIVE_ACTIVITY_BUNDLE_ID = "#{BETA_BUNDLE_ID}.liveactivity"

# The resolved package versions live inside the project bundle, so they are carried across the
# regeneration below. Losing them would let a release build drift onto a different SDK version.
RESOLVED_PATH = File.join(PROJECT_PATH, "project.xcworkspace", "xcshareddata", "swiftpm", "Package.resolved")
resolved_packages = File.exist?(RESOLVED_PATH) ? File.read(RESOLVED_PATH) : nil

FileUtils.rm_rf(PROJECT_PATH)

project = Xcodeproj::Project.new(PROJECT_PATH)

ios_target = project.new_target(:application, "Tabata", :ios, "26.0")
watch_target = project.new_target(:application, "Tabata Watch App", :watchos, "26.0")
live_activity_target = project.new_target(:app_extension, "Tabata Live Activity", :ios, "26.0")
test_target = project.new_target(:unit_test_bundle, "TabataTests", :osx, "26.0")
ios_target.add_dependency(watch_target)
ios_target.add_dependency(live_activity_target)

project.add_build_configuration("Beta", :release)
[ios_target, watch_target, live_activity_target, test_target].each do |target|
  target.add_build_configuration("Beta", :release)
end

def add_sources(project, target, paths)
  paths.each do |path|
    ref = project.files.find { |file| file.path == path } || project.new_file(path)
    target.add_file_references([ref])
  end
end

def add_package_product(project, target, package, product_name)
  dependency = project.new(Xcodeproj::Project::Object::XCSwiftPackageProductDependency)
  dependency.product_name = product_name
  dependency.package = package
  target.package_product_dependencies << dependency

  build_file = project.new(Xcodeproj::Project::Object::PBXBuildFile)
  build_file.product_ref = dependency
  target.frameworks_build_phase.files << build_file
end

shared_sources = [
  "Shared/TabataCore.swift"
]

ios_sources = shared_sources + [
  "iOS/TabataApp.swift",
  "iOS/ContentView.swift",
  "iOS/WorkoutViewModel.swift",
  "iOS/PhoneConnectivity.swift",
  "iOS/PresetEditorView.swift",
  "iOS/SettingsView.swift",
  "iOS/TimerStyle.swift",
  "iOS/TabataAppShortcuts.swift",
  "iOS/TabataLiveActivityController.swift",
  "LiveActivity/TabataLiveActivityAttributes.swift",
  "LiveActivity/TabataLiveActivityIntents.swift"
]

watch_sources = shared_sources + [
  "Watch/TabataWatchApp.swift",
  "Watch/WatchContentView.swift",
  "Watch/WatchWorkoutViewModel.swift",
  "Watch/WatchConnectivity.swift"
]

live_activity_sources = [
  "LiveActivity/TabataLiveActivityAttributes.swift",
  "LiveActivity/TabataLiveActivityIntents.swift",
  "LiveActivity/TabataLiveActivityWidget.swift"
]

test_sources = [
  "Tests/TabataCoreTests.swift"
]

add_sources(project, ios_target, ios_sources)
add_sources(project, watch_target, watch_sources)
add_sources(project, live_activity_target, live_activity_sources)
add_sources(project, test_target, test_sources)

package_ref = project.new(Xcodeproj::Project::Object::XCLocalSwiftPackageReference)
package_ref.relative_path = "."
project.root_object.package_references << package_ref
add_package_product(project, test_target, package_ref, "TabataCore")

sentry_ref = project.new(Xcodeproj::Project::Object::XCRemoteSwiftPackageReference)
sentry_ref.repositoryURL = "https://github.com/getsentry/sentry-cocoa.git"
sentry_ref.requirement = { "kind" => "upToNextMajorVersion", "minimumVersion" => "9.23.0" }
project.root_object.package_references << sentry_ref
add_package_product(project, ios_target, sentry_ref, "Sentry")

asset_ref = project.new_file("Assets.xcassets")
legacy_icon_refs = Dir["Resources/*.png"].sort.map { |path| project.new_file(path) }
# Each bundle that reads UserDefaults declares why; only the phone reports diagnostics to Sentry.
ios_privacy_ref = project.new_file("iOS/PrivacyInfo.xcprivacy")
watch_privacy_ref = project.new_file("Watch/PrivacyInfo.xcprivacy")
ios_target.add_resources([asset_ref, ios_privacy_ref] + legacy_icon_refs)
watch_target.add_resources([asset_ref, watch_privacy_ref])

embed_watch_phase = ios_target.new_copy_files_build_phase("Embed Watch Content")
embed_watch_phase.symbol_dst_subfolder_spec = :products_directory
embed_watch_phase.dst_path = "$(CONTENTS_FOLDER_PATH)/Watch"
watch_build_file = project.new(Xcodeproj::Project::Object::PBXBuildFile)
watch_build_file.file_ref = watch_target.product_reference
watch_build_file.settings = { "ATTRIBUTES" => ["RemoveHeadersOnCopy"] }
embed_watch_phase.files << watch_build_file

embed_extension_phase = ios_target.new_copy_files_build_phase("Embed App Extensions")
embed_extension_phase.symbol_dst_subfolder_spec = :plug_ins
live_activity_build_file = project.new(Xcodeproj::Project::Object::PBXBuildFile)
live_activity_build_file.file_ref = live_activity_target.product_reference
live_activity_build_file.settings = { "ATTRIBUTES" => ["RemoveHeadersOnCopy"] }
embed_extension_phase.files << live_activity_build_file

def configure_common(target)
  target.build_configurations.each do |config|
    settings = config.build_settings
    settings["CODE_SIGN_STYLE"] = "Automatic"
    settings["DEVELOPMENT_TEAM"] = APPLE_TEAM_ID
    settings["GENERATE_INFOPLIST_FILE"] = "YES"
    settings["MARKETING_VERSION"] = "1.0"
    settings["CURRENT_PROJECT_VERSION"] = "1"
    settings["PRODUCT_NAME"] = "$(TARGET_NAME)"
    settings["SWIFT_VERSION"] = "6.0"
    settings.delete("ASSETCATALOG_COMPILER_APPICON_NAME")
    settings.delete("ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME")
  end
end

[ios_target, watch_target, live_activity_target, test_target].each { |target| configure_common(target) }

ios_target.build_configurations.each do |config|
  settings = config.build_settings
  # The Live Activity intents are compiled into both the app and the widget extension, but only the
  # app can act on them, so their bodies are gated on this condition.
  # $(inherited) keeps the project-level DEBUG condition, which this setting would otherwise replace.
  conditions = settings["SWIFT_ACTIVE_COMPILATION_CONDITIONS"].to_s.split(" ")
  settings["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = (conditions + ["$(inherited)", "TABATA_APP"]).uniq.join(" ")
  settings["GENERATE_INFOPLIST_FILE"] = "NO"
  settings["INFOPLIST_FILE"] = "iOS/Info.plist"
  settings["IPHONEOS_DEPLOYMENT_TARGET"] = "26.0"
  settings["PRODUCT_BUNDLE_IDENTIFIER"] = config.name == "Beta" ? BETA_BUNDLE_ID : BUNDLE_ID
  settings["SDKROOT"] = config.name == "Debug" ? "iphonesimulator" : "iphoneos"
  settings["SUPPORTED_PLATFORMS"] = config.name == "Debug" ? "iphonesimulator" : "iphoneos"
  settings["TARGETED_DEVICE_FAMILY"] = "1,2"
  if config.name != "Debug"
    settings["ASSETCATALOG_COMPILER_APPICON_NAME"] = config.name == "Beta" ? "AppIconBeta" : "AppIcon"
    settings["CODE_SIGN_STYLE"] = "Manual"
    settings["CODE_SIGN_IDENTITY"] = "Apple Distribution"
    settings["PROVISIONING_PROFILE_SPECIFIER"] = "$(IOS_PROFILE_NAME)"
  end
  settings["IOS_APP_ICON_PHONE_NAME"] = config.name == "Beta" ? "AppIconBeta60x60" : "AppIcon60x60"
  settings["IOS_APP_ICON_IPAD_NAME"] = config.name == "Beta" ? "AppIconBeta76x76" : "AppIcon76x76"
  settings["IOS_APP_ICON_IPAD_PRO_NAME"] = config.name == "Beta" ? "AppIconBeta83.5x83.5" : "AppIcon83.5x83.5"
  settings["INFOPLIST_KEY_CFBundleDisplayName"] = APP_DISPLAY_NAME
  settings["SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD"] = "NO"
  settings["SUPPORTS_XR_DESIGNED_FOR_IPHONE_IPAD"] = "NO"
end

watch_target.build_configurations.each do |config|
  settings = config.build_settings
  if config.name != "Debug"
    settings["ASSETCATALOG_COMPILER_APPICON_NAME"] = config.name == "Beta" ? "AppIconBeta" : "AppIcon"
    settings["CODE_SIGN_STYLE"] = "Manual"
    settings["CODE_SIGN_IDENTITY"] = "Apple Distribution"
    settings["PROVISIONING_PROFILE_SPECIFIER"] = "$(WATCH_PROFILE_NAME)"
  end
  settings["PRODUCT_BUNDLE_IDENTIFIER"] = config.name == "Beta" ? BETA_WATCH_BUNDLE_ID : WATCH_BUNDLE_ID
  settings["WATCHOS_DEPLOYMENT_TARGET"] = "26.0"
  settings["SDKROOT"] = config.name == "Debug" ? "watchsimulator" : "watchos"
  settings["SKIP_INSTALL"] = "YES"
  settings["SUPPORTED_PLATFORMS"] = config.name == "Debug" ? "watchsimulator" : "watchos"
  settings["TARGETED_DEVICE_FAMILY"] = "4"
  settings["GENERATE_INFOPLIST_FILE"] = "NO"
  settings["INFOPLIST_FILE"] = "Watch/Info.plist"
  settings["INFOPLIST_KEY_CFBundleDisplayName"] = APP_DISPLAY_NAME
  settings["INFOPLIST_KEY_WKCompanionAppBundleIdentifier"] = config.name == "Beta" ? BETA_BUNDLE_ID : BUNDLE_ID
  settings["SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD"] = "NO"
end

live_activity_target.build_configurations.each do |config|
  settings = config.build_settings
  settings["APPLICATION_EXTENSION_API_ONLY"] = "YES"
  settings["GENERATE_INFOPLIST_FILE"] = "NO"
  settings["INFOPLIST_FILE"] = "LiveActivity/Info.plist"
  settings["PRODUCT_BUNDLE_IDENTIFIER"] = config.name == "Beta" ? BETA_LIVE_ACTIVITY_BUNDLE_ID : LIVE_ACTIVITY_BUNDLE_ID
  settings["IPHONEOS_DEPLOYMENT_TARGET"] = "26.0"
  settings["SDKROOT"] = config.name == "Debug" ? "iphonesimulator" : "iphoneos"
  settings["SKIP_INSTALL"] = "YES"
  settings["SUPPORTED_PLATFORMS"] = config.name == "Debug" ? "iphonesimulator" : "iphoneos"
  settings["TARGETED_DEVICE_FAMILY"] = "1,2"
  if config.name != "Debug"
    settings["CODE_SIGN_STYLE"] = "Manual"
    settings["CODE_SIGN_IDENTITY"] = "Apple Distribution"
    settings["PROVISIONING_PROFILE_SPECIFIER"] = "$(LIVE_ACTIVITY_PROFILE_NAME)"
  end
end

test_target.build_configurations.each do |config|
  settings = config.build_settings
  settings["PRODUCT_BUNDLE_IDENTIFIER"] = config.name == "Beta" ? "#{BETA_BUNDLE_ID}.tests" : "#{BUNDLE_ID}.tests"
  settings["MACOSX_DEPLOYMENT_TARGET"] = "26.0"
  settings["SDKROOT"] = "macosx"
  settings["TEST_HOST"] = ""
end

project.save

if resolved_packages
  FileUtils.mkdir_p(File.dirname(RESOLVED_PATH))
  File.write(RESOLVED_PATH, resolved_packages)
end

ios_scheme = Xcodeproj::XCScheme.new
ios_scheme.add_build_target(ios_target)
ios_scheme.set_launch_target(ios_target)
ios_scheme.save_as(PROJECT_PATH, "Tabata", true)

beta_scheme = Xcodeproj::XCScheme.new
beta_scheme.add_build_target(ios_target)
beta_scheme.set_launch_target(ios_target)
beta_scheme.save_as(PROJECT_PATH, "Tabata Beta", true)
beta_scheme_path = File.join(PROJECT_PATH, "xcshareddata", "xcschemes", "Tabata Beta.xcscheme")
beta_scheme_xml = File.read(beta_scheme_path)
beta_scheme_xml.gsub!(
  "<ArchiveAction\n      buildConfiguration = \"Release\"",
  "<ArchiveAction\n      buildConfiguration = \"Beta\""
)
File.write(beta_scheme_path, beta_scheme_xml)

watch_scheme = Xcodeproj::XCScheme.new
watch_scheme.add_build_target(watch_target)
watch_scheme.set_launch_target(watch_target)
watch_scheme.save_as(PROJECT_PATH, "Tabata Watch App", true)

test_scheme = Xcodeproj::XCScheme.new
test_scheme.add_build_target(test_target)
test_scheme.add_test_target(test_target)
test_scheme.save_as(PROJECT_PATH, "TabataTests", true)
