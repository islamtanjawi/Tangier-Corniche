import copy, unittest
from prepare_asset import ROOT, inspect, animation_signature, verify

class IntegrityTests(unittest.TestCase):
    def setUp(self):
        self.source = inspect(ROOT/'asset_library/v72_source/road-worker.glb.source')
    def test_inventory(self):
        self.assertEqual(len(self.source['skins'][0]['joints']), 55)
        self.assertEqual([a[0] for a in animation_signature(self.source)], ['idle','look_around','walk','wave'])
    def test_missing_channel(self):
        changed = copy.deepcopy(self.source)
        changed['animations'][0]['channels'].pop()
        with self.assertRaisesRegex(ValueError, 'Animation names'):
            verify(self.source, changed)
    def test_missing_joint(self):
        changed = copy.deepcopy(self.source)
        changed['skins'][0]['joints'].pop()
        with self.assertRaisesRegex(ValueError, 'Skeleton joint'):
            verify(self.source, changed)
    def test_renamed_clip(self):
        changed = copy.deepcopy(self.source)
        changed['animations'][0]['name'] = 'changed'
        with self.assertRaisesRegex(ValueError, 'Animation names'):
            verify(self.source, changed)
    def test_compressed_original_rejected(self):
        with self.assertRaisesRegex(ValueError, 'Unsupported compression'):
            verify(self.source, self.source)

if __name__ == '__main__': unittest.main()
