extends RefCounted
class_name TestCase

## Minimal assertion helper shared by the headless test suites.

var checks := 0
var failures: Array[String] = []

func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  PASS: ", msg)
	else:
		failures.append(msg)
		print("  FAIL: ", msg)

func run() -> void:
	pass

# Suites that await frames/timers override this; sync suites inherit it.
func run_async(_tree: SceneTree) -> void:
	run()
