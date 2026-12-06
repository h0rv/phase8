(fn [x dx]
  (local next-x (+ x dx))
  (if (or (< next-x 0) (> next-x 5)) (- dx) dx))
