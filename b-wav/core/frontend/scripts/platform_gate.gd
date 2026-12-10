class_name PlatformGate
extends Node

## Add as a child of any menu Control (a button, a settings row...) to only show
## that control on some platforms. Pick [member visible_on] in the Inspector.
##
## Testing the web layout from the editor: Debug > Customize Run Instances >
## Feature Tags, add "web_preview". The menus then act like a web export.

enum VisibleOn {
	ALWAYS,       ## shown everywhere
	DESKTOP_ONLY, ## hidden in web exports (e.g. Quit, which does nothing in a browser)
	WEB_ONLY,     ## hidden outside web exports
	NEVER,        ## hidden everywhere: for unfinished buttons, or to switch one off while testing
}

@export var visible_on := VisibleOn.ALWAYS


func _ready() -> void:
	var target := get_parent() as CanvasItem
	if target == null:
		push_warning("PlatformGate needs a CanvasItem parent: %s" % get_path())
		return
	target.visible = is_visible_on(visible_on)


## True in web exports, and in editor runs tagged "web_preview".
static func is_web() -> bool:
	return OS.has_feature("web") or OS.has_feature("web_preview")


static func is_visible_on(rule: VisibleOn) -> bool:
	match rule:
		VisibleOn.DESKTOP_ONLY: return not is_web()
		VisibleOn.WEB_ONLY: return is_web()
		VisibleOn.NEVER: return false
		_: return true
