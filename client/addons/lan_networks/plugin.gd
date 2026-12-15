@tool
extends EditorPlugin

var android_export: EditorExportPlugin


func _enter_tree() -> void:
	android_export = LanNetworkExport.new()
	add_export_plugin(android_export)


func _exit_tree() -> void:
	remove_export_plugin(android_export)


class LanNetworkExport extends EditorExportPlugin:
	func _get_name() -> String:
		return "LanNetworks"

	func _supports_platform(platform: EditorExportPlatform) -> bool:
		return platform is EditorExportPlatformAndroid

	func _get_android_libraries(_platform: EditorExportPlatform, _debug: bool) -> PackedStringArray:
		return PackedStringArray(["lan_networks/lan-networks.aar"])
