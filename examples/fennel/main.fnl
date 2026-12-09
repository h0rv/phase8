(var x nil)
(var dx nil)

(fn _init []
  (set (x dx) (values 8 2)))

(fn _update []
  (set x (+ x dx))
  (when (>= (math.abs (- x 64)) 56)
    (set dx (- dx))))

(fn _draw []
  (cls 1)
  (circfill x 64 3 10))
