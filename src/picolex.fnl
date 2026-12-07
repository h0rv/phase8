;; PICO-8 source positions always refer to the original bytes, not token.text.
;; start..stop is inclusive (empty at EOF); end_line/end_col point past the token.
(local keywords {})
(each [word (string.gmatch "and break do else elseif end false for function goto if in local nil not or repeat return then true until while"
                           "%S+")]
  (tset keywords word true))

(local symbols {"!=" "~=" "^^" "~" "\\" "//"})
(each [op (string.gmatch "+ - * / % ^ # & ~ | < > = ( ) { } [ ] ; : , . ? .. ... :: == ~= <= >= << >> += -= *= /= %= ^= &= |= ^^= \\= <<= >>= ..="
                         "%S+")]
  (tset symbols op op))

;; See the PICO-8 manual, Lua Syntax Primer and Bitwise Operations, and
;; z8lua's lua_strany2number: wrap the integer field, truncate the fraction.
(fn fixed [base whole fraction]
  (var n 0)
  (for [i 1 (length whole)]
    (set n (% (+ (* n base) (tonumber (whole:sub i i) base)) 65536)))
  (when (>= n 32768) (set n (- n 65536)))
  (var value n)
  (var place 1)
  (for [i 1 (math.min (length fraction) (if (= base 16) 4 16))]
    (set place (/ place base))
    (set value (+ value (* (tonumber (fraction:sub i i) base) place))))
  ;; Every 16.16 value has an exact decimal spelling with <=16 places.
  (if (= value (math.floor value)) (string.format "%d" value)
      (string.match (string.format "%.16f" value) "^(.-[1-9])0*$")))

(fn lex [source file ?first-line]
  (local tokens [])
  (local edits [])
  (var pos 1)
  (var line (or ?first-line 1))
  (var col 1)
  (var occupied-line nil)

  (fn peek [] (source:sub pos pos))

  (fn at? [pattern] (string.match (peek) pattern))

  (fn skip [n] (set pos (+ pos n)) (set col (+ col n)))

  (fn take [pattern]
    (let [s (source:match pattern pos)]
      (when s (skip (length s)))
      s))

  (fn advance []
    (let [c (peek)]
      (skip 1)
      (when (or (= c "\n") (= c "\r"))
        (when (= (peek) (if (= c "\n") "\r" "\n"))
          (skip 1))
        (set line (+ line 1))
        (set col 1))))

  (fn fail [l c msg]
    (error (string.format "%s:%d:%d: error: %s" file l c msg) 0))

  (fn long-body [opener what]
    (let [close (.. "]" (opener:sub 2 -2) "]")
          finish (source:find close (+ pos (length opener)) true)]
      (when (not finish) (fail line col (.. "unfinished long " what)))
      (while (< pos finish) (advance))
      (skip (length close))))

  (fn quoted [delimiter l c]
    (skip 1)
    (while (not= (peek) delimiter)
      (let [ch (peek)]
        (if (or (= ch "") (= ch "\r") (= ch "\n"))
            (fail l c "unfinished string")
            (= ch "\\")
            (let [el line
                  ec col]
              (skip 1)
              (if (take "^[abfnrtv\"'\\]") nil (take "^x%x%x") nil (take "^z")
                  (while (at? "%s") (advance)) (at? "%d")
                  (when (> (tonumber (take "^%d%d?%d?")) 255)
                    (fail el ec "decimal escape exceeds 255"))
                  (at? "[\r\n]") (advance) (= (peek) "")
                  (fail l c "unfinished string")
                  (fail el ec (.. "unsupported or invalid string escape \\"
                                  (peek)))))
            (advance))))
    (skip 1))

  (fn numeral [l c]
    (let [prefix (take "^0[xXbB]")
          base (if (not prefix) 10
                   (= (prefix:lower) "0x") 16
                   2)
          digits (if (= base 16) "^%x+"
                     (= base 2) "^[01]+"
                     "^%d+")
          whole (or (take digits) "")
          fraction (or (and (take "^%.") (take digits)) "")]
      (when (or (and (= whole "") (= fraction "")) (at? "[%d.]")
                (source:match "^[eEpP][+-]?%d" pos))
        (fail l c "malformed or unsupported number"))
      (and prefix (fixed base whole fraction))))

  (while (<= pos (length source))
    (local start pos)
    (local l line)
    (local c col)
    (local ch (peek))
    (local pair (source:sub pos (+ pos 1)))
    (local triple (source:sub pos (+ pos 2)))

    (fn emit [kind ?text]
      (table.insert tokens {: kind
                            :text (or ?text (source:sub start (- pos 1)))
                            : file
                            : start
                            :stop (- pos 1)
                            :line l
                            :col c
                            :end_line line
                            :end_col col}))

    (if (ch:match "%s") (advance)
        (and (= ch "#") (not= occupied-line line)
             (= (string.lower (source:sub pos (+ pos 7))) "#include")
             (source:match "^[ \t]" (+ pos 8)))
        (fail l c "unsupported #include directive; supply the expanded source")
        (or (= pair "--") (= pair "//"))
        (do
          (skip 2)
          (let [opener (and (= pair "--") (source:match "^%[=*%[" pos))]
            (if opener (long-body opener "comment")
                (let [rest (or (take "^[^\r\n]+") "")]
                  (when (= pair "//")
                    (table.insert edits
                                  {:first start
                                   :last (- pos 1)
                                   ;; x-//comment must not turn the minus into part of the comment.
                                   :text (.. (if (= (source:sub (- start 1)
                                                                (- start 1))
                                                    "-")
                                                 " -- "
                                                 "-- ")
                                             rest)}))))))
        (ch:match "[%a_]")
        (let [word (take "^[%w_]+")]
          (emit (if (. keywords word) :keyword :name) word))
        (or (ch:match "%d") (pair:match "^%.%d")) (emit :number (numeral l c))
        (or (= ch "\"") (= ch "'"))
        (do
          (quoted ch l c)
          (emit :string))
        (and (= ch "[") (or (= pair "[[") (= pair "[=")))
        (let [opener (source:match "^%[=*%[" pos)]
          (when (not opener) (fail l c "invalid long string delimiter"))
          (long-body opener "string")
          (emit :string))
        (or (= triple ">>>") (= triple "<<>") (= triple ">><"))
        (fail l c (.. "unsupported operator " triple))
        (let [op (if (. symbols triple) triple
                     (. symbols pair) pair
                     ch)
              text (. symbols op)]
          (when (not text)
            (fail l c (.. "unsupported symbol " (string.format "%q" ch))))
          (skip (length op))
          (emit :symbol text)))
    (when (not (ch:match "%s")) (set occupied-line line)))
  (table.insert tokens {:kind :eof
                        :text ""
                        : file
                        :start pos
                        :stop (- pos 1)
                        : line
                        : col
                        :end_line line
                        :end_col col})
  (values tokens edits))

{: lex}
