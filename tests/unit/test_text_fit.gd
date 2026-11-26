extends TestCase

func test_fits_28x3() -> void:
	eq(TextFit.check("a".repeat(28) + "\\n" + "b".repeat(28) + "\\n" + "c".repeat(28)).size(), 0)

func test_29_chars_fails() -> void:
	eq(TextFit.check("a".repeat(29)).size(), 1)

func test_4_lines_fails() -> void:
	eq(TextFit.check("a\nb\nc\nd").size(), 1)

func test_hero_counts_5() -> void:
	eq(TextFit.display_len("{HERO}"), 5)
	eq(TextFit.check("{HERO}" + "a".repeat(23)).size(), 0)
	eq(TextFit.check("{HERO}" + "a".repeat(24)).size(), 1)

func test_box_split() -> void:
	eq(TextFit.check("a\nb\nc{BOX}d\ne\nf").size(), 0)

func test_speaker_max_12() -> void:
	eq(TextFit.check("hi", "a".repeat(13)).size(), 1)
