from pathlib import Path
import unittest


class KeyboardLayoutTests(unittest.TestCase):
    def test_rows_share_stack_before_cross_row_constraint(self):
        # UIKit raises an exception if the two keys have no common ancestor.
        source = (Path(__file__).resolve().parents[1] / "Keyboard" / "KeyboardController.swift").read_text()
        layout = source.split("override func viewDidLoad()", 1)[1]
        width = layout.index("first.widthAnchor.constraint(equalTo: letterKeys[0].0.widthAnchor)")
        for row in ("row", "third"):
            self.assertLess(layout.index(f"stack.addArrangedSubview({row})"), width)
