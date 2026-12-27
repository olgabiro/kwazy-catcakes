extends SceneTree

## Headless test runner: godot --headless --path . --script res://tests/run_tests.gd

const SUITES := [
	"res://tests/test_match_detector.gd",
	"res://tests/test_grid.gd",
	"res://tests/test_match_resolver.gd",
	"res://tests/test_board.gd",
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var total_checks := 0
	var total_failures := 0
	for path in SUITES:
		print("=== ", path, " ===")
		var suite: TestCase = (load(path) as GDScript).new()
		await suite.run_async(self)
		total_checks += suite.checks
		total_failures += suite.failures.size()
		print("  %d checks, %d failures" % [suite.checks, suite.failures.size()])
	print("RESULT: %d checks, %d failures" % [total_checks, total_failures])
	quit(1 if total_failures > 0 else 0)
