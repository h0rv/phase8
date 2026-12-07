(var x nil)
(var dx nil)

(fn init []
  (set (x dx) (values 8 2)))

(fn update []
  (set x (+ x dx))
  (when (>= (math.abs (- x 64)) 56)
    (set dx (- dx))))

(fn draw []
  (cls 1)
  (circfill x 64 3 10))

(global _init init)
(global _update update)
(global _draw draw)
