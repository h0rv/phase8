(var x 8)
(var dx 2)

(global _init (fn [] (set (x dx) (values 8 2))))
(global _update
        (fn []
          (set x (+ x dx))
          (when (or (>= x 120) (<= x 8)) (set dx (- dx)))))

(global _draw (fn [] (cls 1) (circfill x 64 3 10)))
(values)
