(var x nil)
(var dx nil)

;; Use global for callbacks: PICO-8 has no _G table.
(global _init (fn [] (set (x dx) (values 8 2))))

(global _update (fn []
                  (set x (+ x dx))
                  (when (>= (math.abs (- x 64)) 56)
                    (set dx (- dx)))))

(global _draw (fn [] (cls 1) (circfill x 64 3 10)))

;; Return no values from the cart. Phase8 removes the empty return.
(values)
