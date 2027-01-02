import os
import subprocess
import sys
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(ROOT, "tools"))
import gen_disenchant as gen  # noqa: E402

DATA = os.path.join(HERE, "data")


class Generator(unittest.TestCase):
    def setUp(self):
        self.loot = gen.read(os.path.join(DATA, "ItemDisenchantLoot.sample.csv"))
        self.results = gen.read(os.path.join(DATA, "DisenchantResults.csv"))
        self.brackets = gen.build(self.loot, self.results)

    def test_one_bracket_per_class_quality_and_levels(self):
        self.assertEqual(len(self.brackets), 3)
        first = self.brackets[0]
        self.assertEqual((first["class"], first["quality"], first["minLevel"], first["maxLevel"]), (2, 2, 5, 15))

    def test_results_most_likely_first(self):
        armour = [b for b in self.brackets if b["class"] == 4 and b["minLevel"] == 16][0]
        self.assertEqual([r["item"] for r in armour["results"]], [10940, 10939, 10978])

    def test_skill_comes_from_the_loot_bracket(self):
        armour = [b for b in self.brackets if b["class"] == 4 and b["minLevel"] == 16][0]
        self.assertEqual(armour["skill"], 25)

    def test_chances_over_100_are_refused(self):
        bad = self.results + [{"Class": "4", "Quality": "2", "MinLevel": "5", "MaxLevel": "15", "ItemID": "1",
                               "ChancePercent": "5", "MinQuantity": "1", "MaxQuantity": "1"}]
        with self.assertRaises(ValueError):
            gen.build(self.loot, bad)

    def test_renders_lua_that_loads(self):
        text = gen.render(self.brackets)
        self.assertIn("ns.DISENCHANT = {", text)
        out = subprocess.run(["luajit", "-e", "local ns = {}; local f = assert(loadstring(io.read('*a')));"
                              " f('GoingForASong', ns); print(#ns.DISENCHANT, ns.DISENCHANT[1].results[1].itemID)"],
                             input=text, capture_output=True, text=True, check=True)
        self.assertEqual(out.stdout.split(), ["3", "10938"])


if __name__ == "__main__":
    unittest.main()
