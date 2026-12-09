"""
Math 655: save the CNN's predictions on its test frames, for 04_cnn_compare.R.

Same steps as s3_eval_keras_cnn.py (load ota_frames.npz and the trained model,
predict x_test), but the predictions go to a CSV instead of a plot.

Output: math655/results/cnn_test_predictions.csv
  one row per test frame, in the order of x_test in ota_frames.npz
  columns: true (true class), cnn_pred (CNN's class)

Run from the repository folder (research/):  python math655/cnn_predict.py
"""

import os
import csv
import numpy as np

os.environ['TF_CPP_MIN_LOG_LEVEL'] = '2'          # hide TensorFlow INFO/WARNING logs
import tensorflow as tf

d = np.load('ota_frames.npz')
classes = [str(c) for c in d['classes']]
x_test, y_test = d['x_test'], d['y_test']

model = tf.keras.models.load_model('RealCaptured_Adam.keras')
y_pred = model.predict(x_test).argmax(axis=1)     # class number with the highest probability

os.makedirs('/Users/Public/Documents/research/math455/results', exist_ok=True)
with open('/Users/Public/Documents/research/math455/results/cnn_test_predictions.csv', 'w', newline='') as f:
    w = csv.writer(f)
    w.writerow(['true', 'cnn_pred'])
    w.writerows([(classes[t], classes[p]) for t, p in zip(y_test, y_pred)])

print(f'CNN test accuracy: {np.mean(y_pred == y_test):.3f}  ({len(y_test)} frames)')