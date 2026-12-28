extends RefCounted
## A file transaction stages and validates new data first. Keep the last good
## generation available throughout recovery, including interrupted writes.

static func read(path: String, validate: Callable) -> String:
	if path.is_empty():
		return ""
	for candidate in [path, path + ".staged", path + ".bak"]:
		var data := _contents(candidate)
		if not data.is_empty() and validate.call(data):
			return data
	return ""

static func write(path: String, data: String, validate: Callable) -> Error:
	if path.is_empty():
		return OK
	if not validate.call(data):
		return ERR_INVALID_DATA
	var destination := ProjectSettings.globalize_path(path)
	var folder := destination.get_base_dir()
	if not DirAccess.dir_exists_absolute(folder):
		var result := DirAccess.make_dir_recursive_absolute(folder)
		if result != OK:
			return result
	var staged := destination + ".staged"
	# A crash during rotation can leave only a staged file. Commit it before
	# reusing the staging path so an interrupted retry is also recoverable.
	if not FileAccess.file_exists(destination) and FileAccess.file_exists(staged):
		if validate.call(_contents(staged)):
			var recovery := DirAccess.rename_absolute(staged, destination)
			if recovery != OK:
				return recovery
	var stream := FileAccess.open(staged, FileAccess.WRITE)
	if stream == null:
		return FileAccess.get_open_error()
	stream.store_string(data)
	stream.flush()
	var error := stream.get_error()
	stream.close()
	if error != OK or _contents(staged) != data:
		return ERR_FILE_CANT_WRITE

	if FileAccess.file_exists(destination):
		var old := _contents(destination)
		if validate.call(old):
			error = DirAccess.rename_absolute(destination, destination + ".bak")
		else:
			# Preserve unrelated or damaged data without rotating out a good backup.
			var archive := destination + ".invalid-" + str(Time.get_unix_time_from_system())
			error = DirAccess.rename_absolute(destination, archive)
		if error != OK:
			return error
	error = DirAccess.rename_absolute(staged, destination)
	if error != OK and FileAccess.file_exists(destination + ".bak"):
		DirAccess.copy_absolute(destination + ".bak", destination)
	return error

static func _contents(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var stream := FileAccess.open(path, FileAccess.READ)
	if stream == null or stream.get_length() > 2 * 1024 * 1024:
		return ""
	return stream.get_as_text()
