;; This probe never rewrites code. Skip comments, strings, and member names
;; before asking shrinko8 to resolve actual references and scopes.
(macro inventory []
  (local lines [])
  (each [ns path (pairs {:button "bindings/buttons.txt"
                         :screen "bindings/screen.txt"
                         :palette "bindings/palette.txt"})]
    (with-open [f (assert (io.open path))]
      (each [line (f:lines)] (table.insert lines (.. ns " " line "\n")))))
  (table.sort lines)
  (table.concat lines))

(fn scan [text]
  (var i 1)
  (var prev "")
  (var candidate false)
  (var includes false)

  (fn at-line-start? [pos]
    (var j (- pos 1))
    (while (and (> j 0) (string.match (text:sub j j) "[ \t]"))
      (set j (- j 1)))
    (or (= j 0) (string.match (text:sub j j) "[\r\n]")))

  (fn after-long [start]
    (let [eq (text:match "^%[(=*)%[" start)]
      (when eq
        (let [(_ stop) (text:find (.. "]" eq "]") (+ start 2 (length eq)) true)]
          (+ (or stop (length text)) 1)))))

  (while (and (not includes) (<= i (length text)))
    (let [c (text:sub i i)
          pair (text:sub i (+ i 1))]
      (if (c:match "%s") (set i (+ i 1)) (or (= pair "--") (= pair "//"))
          (set i
               (or (and (= pair "--") (after-long (+ i 2)))
                   (text:find "[\r\n]" (+ i 2)) (+ 1 (length text))))
          (or (= c "\"") (= c "'"))
          (do
            (set i (+ i 1))
            (while (and (<= i (length text)) (not= (text:sub i i) c))
              (set i (+ i (if (= (text:sub i i) "\\") 2 1))))
            (set i (+ i 1))
            (set prev :string)) (and (= c "[") (after-long i))
          (do
            (set i (after-long i))
            (set prev :string))
          (and (= c "#") (text:match "^#include[ \t]" i) (at-line-start? i))
          (set includes true)
          (let [(start stop) (text:find "^[%w_\030\031\128-\255]+" i)]
            (if start
                (do
                  (local word (text:sub i stop))
                  (when (and (or (= word :button) (= word :screen)
                                 (= word :palette))
                             (not= prev ".") (not= prev ":"))
                    (set candidate true))
                  (set i (+ stop 1))
                  (set prev :word))
                (do
                  (set prev (if (or (= pair "..") (= pair "::")) pair c))
                  (set i (+ i (length prev)))))))))
  (if includes "include\n"
      candidate (inventory)
      ""))

(fn probe [path]
  (local f (assert (io.open path :rb)))
  (local (text err) (f:read :a))
  (assert (f:close))
  (scan (assert text err)))

{: probe}
