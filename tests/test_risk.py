import unittest
from src.risk import classify_transaction

class TestRiskClassification(unittest.TestCase):
    def test_standard(self):
        self.assertEqual(classify_transaction(100), 'STANDARD_REVIEW')
    def test_high_value(self):
        self.assertEqual(classify_transaction(20000), 'REVIEW_REQUIRED')
    def test_negative(self):
        with self.assertRaises(ValueError):
            classify_transaction(-5)
    def test_type(self):
        with self.assertRaises(TypeError):
            classify_transaction('not-a-number')

if __name__ == '__main__':
    unittest.main()
