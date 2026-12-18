import sys

import numpy as np

rows = open(sys.argv[1]).read().splitlines()
assert len(rows) == 65536
for tag, bits in [("float32", "uint32"), ("float64", "uint64")]:
    for mode in ("0", "1"):
        ref = None
        for width in ("1", "8"):
            data = np.array(
                [r.split()[3:] for r in rows if r.split()[:3] == [tag, width, mode]],
                dtype=bits,
            )
            assert len(data) == 8192
            if ref is None:
                ref = data[:, 0]
            assert np.array_equal(ref, data[:, 0])
            x, e, log_result, t = data.view(tag).T
            xx = x.astype("longdouble")
            with np.errstate(all="ignore"):
                errors = []
                for name, value, expected in [
                    ("exp", e, np.exp(xx)),
                    ("log", log_result, np.log(np.abs(xx))),
                    ("tanh", t, np.tanh(xx)),
                ]:
                    compared = expected.astype(tag)
                    diff = np.abs(
                        compared.view(bits).astype("longdouble")
                        - value.view(bits).astype("longdouble")
                    )
                    idx = int(np.argmax(diff))
                    errors.append(int(diff[idx]))
                    if errors[-1] > 8:
                        print(name, idx, x[idx], value[idx], compared[idx])
            print(tag, mode, width, errors)
