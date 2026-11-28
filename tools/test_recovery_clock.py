"""Reference math tests; not a Godot runtime test."""
import unittest

def advance(t, dt, fall, clear):
    n=max(0.0,t-dt)
    if fall and n<1.15 and not clear:
        n=min(t,max(n,1.15))
    return n

class Recovery(unittest.TestCase):
    def test_no_rewind(self):
        for i in range(381):
            t=i/100
            for hz in (30,60,120,144):
                for clear in (False,True):
                    n=advance(t,1/hz,True,clear)
                    self.assertTrue(0<=n<=t)
                    if not clear and t<1.15: self.assertEqual(n,t)
    def test_resume(self):
        for hz in (30,60,120,144):
            t=3.0
            for _ in range(hz*5): t=advance(t,1/hz,True,False)
            self.assertAlmostEqual(t,1.15)
            for _ in range(hz*2): t=advance(t,1/hz,True,True)
            self.assertEqual(t,0)
    def test_minor_contact(self):
        self.assertEqual(advance(.01,.02,False,False),0)
if __name__=='__main__': unittest.main()
