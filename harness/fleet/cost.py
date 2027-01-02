# cost.py <tree> [nix]: what the names of a fleet, and one of its hosts, cost with 4 to 128 hosts, with 40 to 160 aspects, and with 4 to 128 policies (fleet.nix), by Nix's own
# counters. One graph answers for every host, and the aspects are merged once, so a further one costs the same however many there are, and no more
# than LIMIT. Run it inside a memory cap.
import json, os, subprocess, sys, tempfile
tree, nix = os.path.abspath(sys.argv[1]), (sys.argv + ['nix'])[2]
AXES = {'host': ('h', (4, 16, 64, 128)), 'aspect': ('a', (40, 80, 120, 160)), 'policy': ('p', (4, 16, 64, 128))}
# The third word: what reads an attribute, a policy that collects it from all hosts or each host at home, or that hosts accept what their users write; of a policy, what it says, or `aspect`, where it is listed. A further one: thunks, bytes. About a tenth above what was read on Nix; Lix allocates up to 15 in 100 more for the same
LIMIT = {('host', 'names', False): (61_000, 3_950_000), ('host', 'one', False): (63_000, 4_080_000), ('host', 'names', 'collect'): (64_000, 4_200_000),
         ('host', 'one', 'collect'): (92_500, 5_700_000), ('host', 'one', 'home'): (63_300, 4_150_000), ('host', 'names', 'accepts'): (61_000, 3_950_000), ('aspect', 'names', False): (3_300, 235_000),
         ('policy', 'names', 'include'): (15_300, 1_070_000), ('policy', 'names', 'bind'): (17_600, 1_210_000), ('policy', 'names', 'cut'): (29_000, 2_680_000), ('policy', 'names', 'aspect'): (16_300, 1_150_000),
         ('policy', 'names', 'cut-each'): (29_300, 2_730_000)}
# who excludes each another one is read where a list of all of them would show: its bytes may rise by six in a thousand
FAR = {'cut-each': ((64, 128, 256), 1.006)}
env = {k: v for k, v in os.environ.items() if k != 'NIX_PATH'}
def read(axis, mode, what, n):
    with tempfile.NamedTemporaryFile() as st:
        r = subprocess.run([nix, 'eval', '--impure', '--json', '--expr', f'import {tree}/harness/fleet/fleet.nix {{ den = "path:{tree}"; {AXES[axis][0]} = {n}; {f'says = "{what}";' if axis == 'policy' else f'{what} = true;' if what else ''} mode = "{mode}"; }}'],
                           env={**env, 'NIX_SHOW_STATS': '1', 'NIX_SHOW_STATS_PATH': st.name}, capture_output=True, text=True)
        if r.returncode: sys.exit(f'NOT MEASURED {mode} {n}: {r.stderr.strip()[-400:]}')
        s = json.load(open(st.name)); return s['nrThunks'], s['gc']['totalBytes']
more = 1.17 if 'Lix' in subprocess.run([nix, '--version'], capture_output=True, text=True, check=True).stdout else 1
bad = 0
for (axis, mode, which), limit in LIMIT.items():
    (at, close), got = FAR.get(which, (AXES[axis][1], 1.03)), []
    # a step that is over its limit ends the row: more hosts would only take longer to say so
    for n in at:
        got.append(read(axis, mode, which, n))
        if len(got) > 1 and got[-1][0] - got[-2][0] > limit[0] * (at[len(got) - 1] - at[len(got) - 2]): break
    for what, xs, most, grows in (('thunks', [g[0] for g in got], limit[0], 1.005), ('bytes', [g[1] for g in got], int(limit[1] * more), close)):
        steps = [(b - a) // (m - n) for a, b, n, m in zip(xs, xs[1:], at, at[1:])]
        ok = len(got) == len(at) and max(steps) <= most and steps[-1] <= steps[0] * grows
        bad |= not ok
        print('right' if ok else 'WRONG', mode, which or '', what, xs, f'a further {axis}', steps, 'at most', most)
sys.exit(bad)
