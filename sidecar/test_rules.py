"""Tests for the model-free answers. Run with `python3 test_rules.py`."""

import rules

push = " ! [rejected]        main -> main (fetch first)"
assert rules.answer(push)["title"] == "Your push to main was rejected"

sheet = "Cell F2\nFormula: =VLOOKUP(B2, Prices!A:B, 3, FALSE) * D2\nValue: #REF!"
assert rules.answer(sheet)["steps"][0] == "In F2, change the column number from 3 to 2"

assert rules.answer(sheet.replace(", 3,", ", 2,")) is None  # column is in range
assert rules.answer(sheet.replace("#REF!", "42")) is None  # nothing is broken
assert rules.answer("$ git push\nEverything up-to-date") is None
print("all passed")
