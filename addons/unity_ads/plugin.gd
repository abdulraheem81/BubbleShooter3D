@tool
extends EditorPlugin
## Packages the Unity Ads Android plugin (v2 format) into Android exports.
## Requires "Use Gradle Build" in the Android export preset.

const AAR_PATH := "unity_ads/bin/UnityAdsGodot-release.aar" # relative to res://addons/
const UNITY_ADS_SDK := "com.unity3d.ads:unity-ads:4.12.4"

var _export_plugin: AndroidExportPlugin

func _enter_tree() -> void:
	_export_plugin = AndroidExportPlugin.new()
	add_export_plugin(_export_plugin)

func _exit_tree() -> void:
	remove_export_plugin(_export_plugin)
	_export_plugin = null

class AndroidExportPlugin extends EditorExportPlugin:
	func _get_name() -> String:
		return "UnityAdsGodot"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if FileAccess.file_exists("res://addons/" + AAR_PATH):
			return PackedStringArray([AAR_PATH])
		push_warning("Unity Ads AAR not found at res://addons/%s - exporting without ads." % AAR_PATH)
		return PackedStringArray()

	func _get_android_dependencies(platform: EditorExportPlatform, debug: bool) -> PackedStringArray:
		if FileAccess.file_exists("res://addons/" + AAR_PATH):
			return PackedStringArray([UNITY_ADS_SDK])
		return PackedStringArray()
