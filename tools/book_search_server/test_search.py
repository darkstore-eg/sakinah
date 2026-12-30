"""Smoke tests: python3 -m unittest test_search"""
import json
import unittest

import search


class NormalizeTests(unittest.TestCase):
    def test_strips_tashkeel_and_folds_letters(self):
        self.assertEqual(search.normalize('سَكِينَةٌ'), 'سكينه')
        self.assertEqual(search.normalize('إبراهيم'), 'ابراهيم')

    def test_dialect_map(self):
        terms = search.query_terms('الدهب في البيت')
        self.assertIn('ذهب', terms)
        self.assertNotIn('في', terms)

    def test_stopwords_removed(self):
        terms = search.query_terms('هل يجوز اصلي على الكرسي')
        for word in ('هل', 'علي', 'يجوز'):
            self.assertNotIn(word, terms)
        self.assertIn('الكرسي', terms)

    def test_chunking(self):
        chunks = search.chunk_text('ا' * 1300)
        self.assertEqual(len(chunks), 3)
        self.assertTrue(all(len(c) <= 600 for c in chunks))

    def test_snippet_is_verbatim(self):
        text = 'قال النبي صلى الله عليه وسلم في الزكاة كلام كثير'
        snip = search.make_snippet(text, ['زكاه'])
        self.assertIn(snip, text)


if __name__ == '__main__':
    unittest.main()
