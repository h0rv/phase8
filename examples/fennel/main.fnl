(var frames 0)

(global _init (fn [] (set frames 0)))
(global _update (fn []
                  (set frames (% (+ frames 1) 1800))))

(global _draw (fn []
                (print (math.floor (/ frames 30)))))

(values)
