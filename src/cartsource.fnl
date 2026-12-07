(fn fail [file line msg]
  (error (string.format "%s:%d:1: error: %s" file line msg) 0))

(fn get-source [input file]
  (local ext (file:lower))
  (when (or (ext:match "%.png$") (= (input:sub 1 4) "\137PNG"))
    (fail file 1 "expected a text .p8 cartridge, not a PNG"))
  (when (input:find "\0" 1 true) (fail file 1 "expected text input"))
  (if (ext:match "%.lua$") (values input 1) (not (ext:match "%.p8$"))
      (fail file 1 "expected a .p8 cartridge or .lua source file")
      (let [text (if (= (input:sub 1 3) (string.char 239 187 191))
                     (input:sub 4)
                     input)]
        (var start nil)
        (var first-line nil)
        (var end-pos nil)
        (var pos 1)
        (var line 1)
        (while (and (not end-pos) (<= pos (length text)))
          (local nl (or (text:find "[\r\n]" pos) (+ (length text) 1)))
          (local body (text:sub pos (- nl 1)))
          (local next-pos (+ nl (if (= (text:sub nl (+ nl 1)) "\r\n") 2 1)))
          (when (and (= line 1) (not (body:match "^pico%-8 cartridge //")))
            (fail file line "missing PICO-8 text cartridge header"))
          (let [section (body:match "^__([%w_:.-]+)__[ \t]*$")]
            (when section
              (if start (set end-pos (- pos 1))
                  (= section :lua) (do
                                     (set start next-pos)
                                     (set first-line (+ line 1))))))
          (set pos next-pos)
          (set line (+ line 1)))
        (when (not start) (fail file 1 "cartridge has no __lua__ section"))
        (values (text:sub start end-pos) first-line))))

{: get-source}
