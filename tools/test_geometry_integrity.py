import copy, unittest
from prepare_asset import geometry_signature, verify

class GeometryTests(unittest.TestCase):
    def setUp(self):
        self.doc = {'accessors':[{'count':12},{'count':18}], 'meshes':[{'primitives':[{'attributes':{'POSITION':0,'NORMAL':0},'indices':1}]}], 'textures':[{}]}
    def test_identical(self): verify(self.doc,copy.deepcopy(self.doc))
    def test_vertices(self):
        d=copy.deepcopy(self.doc); d['accessors'][0]['count']=11
        with self.assertRaisesRegex(ValueError,'Geometry'): verify(self.doc,d)
    def test_normals(self):
        d=copy.deepcopy(self.doc); del d['meshes'][0]['primitives'][0]['attributes']['NORMAL']
        with self.assertRaisesRegex(ValueError,'Geometry'): verify(self.doc,d)
    def test_indices(self):
        d=copy.deepcopy(self.doc); d['accessors'][1]['count']=15
        with self.assertRaisesRegex(ValueError,'Geometry'): verify(self.doc,d)
    def test_textures(self):
        d=copy.deepcopy(self.doc); d['textures']=[]
        with self.assertRaisesRegex(ValueError,'Texture'): verify(self.doc,d)
