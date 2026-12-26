"""Offline checks for the bait key rebuild. Vectors come from Bait on Sepolia and test/BaitKey.t.sol."""
import unittest

import verify_key as v


class VerifyKey(unittest.TestCase):
    def test_keccak_known_answers(self):
        self.assertEqual(v.keccak256(b"").hex(), "c5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470")
        # One byte short of a block, and exactly one block: the two padding edges.
        self.assertEqual(v.keccak256(b"a" * 135).hex(), "34367dc248bbd832f4e3e69dfaac2f92638bd0bbd18f2912ba4ef454919cf446")
        self.assertEqual(v.keccak256(b"a" * 136).hex(), "a6c4d403279fe3e0af03729caada8374b5ca54d8065329a3ebcaeb4b60aa386e")

    def test_matches_the_contract_deployed_on_sepolia(self):
        counter, x, y = v.derive(bytes.fromhex("00000000000000000001e2d05eb100966637c4a255694a9fdc953add01c88d72"))
        self.assertEqual(counter, 1)
        self.assertEqual(x, 0x436D9AEF458512FD96A5528224996717412C463C0F67E5F1763CA479BDD54000)
        self.assertEqual(y, 0xCAB9D57F36A5C651D3F19D0340389853BF3231B28CA0FC18CC8A05B2D891C47E)

    def test_matches_the_solidity_vector(self):
        counter, x, _ = v.derive((1).to_bytes(32, "big"))
        self.assertEqual((counter, x), (4, 0x670528A2E09CF6E81A29B1B19A8E29CEE9B8B5F6A7088B8CD45F4D49B6EBAB30))


if __name__ == "__main__":
    unittest.main()
