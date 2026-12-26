extends RefCounted
class_name SaveStorageHelper

## 原子落盘、.bak 容灾恢复与 Android SAF content:// 外部文件读写助手（零 Autoload 静态引用）


static func ensure_parent_dir(path: String) -> bool:
	if path.begins_with("content://"):
		return true
	var dir_path := path.get_base_dir()
	if dir_path == "":
		return true
	var abs_dir := ProjectSettings.globalize_path(dir_path) if (dir_path.begins_with("user://") or dir_path.begins_with("res://")) else dir_path
	return DirAccess.make_dir_recursive_absolute(abs_dir) == OK


static func _abs_path(user_or_abs: String) -> String:
	if user_or_abs.begins_with("user://") or user_or_abs.begins_with("res://"):
		return ProjectSettings.globalize_path(user_or_abs)
	return user_or_abs


static func write_text_atomic(user_path: String, text: String, keep_backup: bool = true) -> bool:
	ensure_parent_dir(user_path)
	if keep_backup and FileAccess.file_exists(user_path):
		var prev_f := FileAccess.open(user_path, FileAccess.READ)
		if prev_f != null:
			var prev_txt := prev_f.get_as_text()
			prev_f.close()
			if prev_txt != "":
				var bak_f := FileAccess.open(user_path + ".bak", FileAccess.WRITE)
				if bak_f != null:
					bak_f.store_string(prev_txt)
					bak_f.flush()
					bak_f.close()
	var tmp_path := user_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK:
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(_abs_path(tmp_path))
		return false
	var abs_tmp := _abs_path(tmp_path)
	var abs_dst := _abs_path(user_path)
	if DirAccess.rename_absolute(abs_tmp, abs_dst) == OK:
		return true
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(abs_dst)
	if DirAccess.rename_absolute(abs_tmp, abs_dst) == OK:
		return true
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(abs_tmp)
	var direct := FileAccess.open(user_path, FileAccess.WRITE)
	if direct == null:
		return false
	direct.store_string(text)
	direct.flush()
	var derr := direct.get_error()
	direct.close()
	return derr == OK


static func read_text_with_backup(user_path: String, validator: Callable = Callable()) -> String:
	if FileAccess.file_exists(user_path):
		var f := FileAccess.open(user_path, FileAccess.READ)
		if f != null:
			var txt := f.get_as_text()
			f.close()
			if txt != "" and (not validator.is_valid() or bool(validator.call(txt))):
				return txt
	var bak_path := user_path + ".bak"
	if FileAccess.file_exists(bak_path):
		var bf := FileAccess.open(bak_path, FileAccess.READ)
		if bf != null:
			var bak_txt := bf.get_as_text()
			bf.close()
			if bak_txt != "" and (not validator.is_valid() or bool(validator.call(bak_txt))):
				write_text_atomic(user_path, bak_txt, false)
				return bak_txt
	return ""


static func remove_with_backup(user_path: String) -> void:
	for p: String in [user_path, user_path + ".bak", user_path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(_abs_path(p))


static func write_external_text(path_or_uri: String, text: String) -> Dictionary:
	if path_or_uri == "":
		return {"ok": false, "path": "", "error": "目标路径为空"}
	if not path_or_uri.begins_with("content://"):
		ensure_parent_dir(path_or_uri)
	var f := FileAccess.open(path_or_uri, FileAccess.WRITE)
	if f == null:
		return {"ok": false, "path": path_or_uri, "error": "无法写入目标文件 (err=%d)" % FileAccess.get_open_error()}
	f.store_string(text)
	f.flush()
	var err := f.get_error()
	f.close()
	if err != OK:
		return {"ok": false, "path": path_or_uri, "error": "写入文件失败 (err=%d)" % err}
	return {"ok": true, "path": path_or_uri, "error": ""}


static func read_external_text(path_or_uri: String) -> Dictionary:
	if path_or_uri == "":
		return {"ok": false, "text": "", "error": "文件路径为空"}
	var f := FileAccess.open(path_or_uri, FileAccess.READ)
	if f == null:
		return {"ok": false, "text": "", "error": "无法读取文件 (err=%d)" % FileAccess.get_open_error()}
	var txt := f.get_as_text()
	f.close()
	return {"ok": true, "text": txt, "error": ""}


static func get_fallback_export_dir() -> String:
	var dir_path := "user://save_exports"
	DirAccess.make_dir_recursive_absolute(_abs_path(dir_path))
	return dir_path
