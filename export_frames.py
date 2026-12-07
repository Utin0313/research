"""
Math 455/655: Export the CNN's frames (ota_frames.npz) for R.

The frames and their train/val/test split are exactly the ones the CNN used, so the in-class models and the CNN are tested on the same frames. 

Output: (math455/data/)

"""


import os 
import csv
import numpy as np

# Default parameters 
classes = ['16QAM', '8PSK', 'BPSK', 'GFSK', 'NOISE', 'QPSK']
out_dir = 'math455/data'
os.makedirs(out_dir, exist_ok=True)

# Export iq splits 
d = np.load('ota_frames.npz')


order = ['train', 'val', 'test']

iq, y, split = [], [], []

for i in order:
    iq.append(d[f'x_{i}'])          # iq = d['x_train'] 
    y.append(d[f'y_{i}'])           # y = d['y_train]
    split += [i] * len(d[f'y_{i}']) # split = ['train', 'train', ...]

iq =  np.concatenate(iq)  
y = np.concatenate(y)

frame_index = np.zeros(len(y), dtype = int)
for k in range(len(classes)): 
    idx = np.where(y == k)[0]
    frame_index[idx] = np.arange(1, len(idx) + 1)

iq.astype(np.float32).tofile(os.path.join(out_dir, 'frames.f32'))     # Convert complex32 to float32
with open(os.path.join(out_dir, 'labels.csv'), 'w', newline='') as f: # Create labels.csv file with write permission
    w = csv.writer(f)
    w.writerow(['split', 'class', 'frame_index'])                     # Create csv header 
    for s, k, i in zip(split, y, frame_index):                        # zip() pairs the elements from multiple iterables (e.g., lists, string)
        w.writerow([s, classes[k], i])                               # Insert the values to the csv header 

print(f'Saved {len(y)} frames to {out_dir}')








