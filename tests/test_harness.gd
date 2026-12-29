class_name TestHarness
extends RefCounted

## Shared by every contract/render test script so failure-accumulation,
## reporting, and teardown behave identically instead of each file
## reimplementing its own (and drifting -- see the double-logged failures
## that field_kit_header_contract.gd once had).

## Records a failed check, deduping identical messages so a loop-driven
## assertion doesn't inflate the failure count with repeats of the same message.
static func check(failures: Array[String], condition: bool, message: String) -> void:
	if not condition and not failures.has(message):
		failures.append(message)

## Logs each recorded failure once and prints the pass/fail summary line.
## Returns the process exit code to pass straight to get_tree().quit(...).
static func report(label: String, failures: Array[String], success_message: String = "passed") -> int:
	for failure in failures:
		push_error(failure)
	if failures.is_empty():
		print(label, ": ", success_message)
	else:
		print(label, ": %d failure(s)" % failures.size())
	return 0 if failures.is_empty() else 1

static func stop_music() -> void:
	if AudioManager._music_player:
		AudioManager._music_player.stop()
		AudioManager._music_player.stream = null
	if AudioManager._signature_player:
		AudioManager._signature_player.stop()
		AudioManager._signature_player.stream = null
