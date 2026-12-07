"""
MATLAB synthetic frames (one .mat per frame, from s1_gen_sim_frames.m) -> sim_frames.npz
Same layout and class order as ota_frames.npz, plus snr_* arrays for accuracy-vs-SNR.
"""

import os
import re
import glob
import numpy as np
from scipy.io import loadmat


# -- Settings --
data_dir = r'C:\Users\Austin Trinh\AppData\Local\Temp\ModClassDataFiles_varSNR'
out_file = 'sim_frames.npz'

classes = ['16QAM', '8PSK', 'BPSK', 'GFSK', 'NOISE', 'QPSK']   # MUST match ota_frames.npz
rng = np.random.default_rng(12)


# -- Load every frame --
frames = {m: [] for m in classes}
snrs = {m: [] for m in classes}
pat = re.compile(r'frame(.+?)(\d{5})\.mat$')                 # frame16QAM00001.mat -> '16QAM'

files = sorted(glob.glob(os.path.join(data_dir, 'frame*.mat')))
print(f'{len(files)} files in {data_dir}')

for i, fname in enumerate(files):
    m = pat.match(os.path.basename(fname))
    if m is None:
        continue
    label = m.group(1).upper()                                 # 'Noise' -> 'NOISE'
    if label not in classes:
        continue

    d = loadmat(fname, variable_names=['frame', 'snr'])        # skip 'labels' (MATLAB categorical, scipy can't read it)
    frames[label].append(d['frame'].ravel())                   # (1024,) complex
    snrs[label].append(float(d['snr'].squeeze()))              # NaN for Noise

    if (i + 1) % 5000 == 0:
        print(f'  {i + 1}/{len(files)}')

counts = [len(frames[m]) for m in classes]
print('Frames per class:', dict(zip(classes, counts)))
if min(counts) == 0:
    raise RuntimeError('A class has 0 frames - check data_dir')


# -- Shuffle each class, then split 80/10/10 --
out = {f'{p}_{s}': [] for p in ('x', 'y', 'snr') for s in ('train', 'val', 'test')}
for k, m in enumerate(classes):
    f, s = np.array(frames[m]), np.array(snrs[m])
    p = rng.permutation(len(f))
    f, s = f[p], s[p]
    f = np.stack([f.real, f.imag], axis=-1).astype(np.float32)  # (N, 1024, 2): I, Q

    a, b = int(0.8 * len(f)), int(0.9 * len(f))
    for split, sl in [('train', slice(0, a)), ('val', slice(a, b)), ('test', slice(b, None))]:
        out[f'x_{split}'].append(f[sl])
        out[f'y_{split}'].append(np.full(len(f[sl]), k))
        out[f'snr_{split}'].append(s[sl])

np.savez(out_file, classes=classes, **{k: np.concatenate(v) for k, v in out.items()})
print('Saved to', out_file)
