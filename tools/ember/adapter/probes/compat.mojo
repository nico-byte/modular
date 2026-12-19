from std.random import (
    get_rng_state,
    set_rng_state,
    seed,
    random_float64,
    randn_float64,
)
import ember_init


def main() raises:
    for s in range(32):
        seed(s)
        for _ in range(8):
            var a = get_rng_state()
            var b = ember_init.get_rng_state()
            if a != b:
                raise Error("layout mismatch")
            var u = random_float64()
            var g = randn_float64()
            ember_init.set_rng_state(a)
            if u != random_float64() or g != randn_float64():
                raise Error("Ember restore mismatch")
            set_rng_state(b)
            if u != random_float64() or g != randn_float64():
                raise Error("public restore mismatch")
            _ = random_float64()
    print("256 matched state and replay sequences")
