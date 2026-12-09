;; Lua 5.1-5.5 tokens. The parser recognizes `global` in declaration
;; position; it remains a name for compatibility with earlier Lua versions.
(local keywords {})
(each [word (string.gmatch "and break do else elseif end false for function goto if in local nil not or repeat return then true until while"
                           "%S+")]
  (tset keywords word true))

;; Recognize += for diagnostics only; it is not a Lua assignment operator.
(local pairs-of-symbols {"+=" true
                         ".." true
                         "==" true
                         "~=" true
                         "<=" true
                         ">=" true
                         "//" true
                         "<<" true
                         ">>" true
                         "::" true})

(fn lex [source file]
  (local tokens [])
  (var pos 1)
  (var line 1)
  (var col 1)

  (fn peek [] (string.sub source pos pos))

  (fn at? [pattern] (string.match (peek) pattern))

  (fn skip [n] (set pos (+ pos n)) (set col (+ col n)))

  ;; Lua counts both CRLF and LFCR as a single newline.

  (fn advance []
    (local c (peek))
    (skip 1)
    (when (or (= c "\r") (= c "\n"))
      (when (= (peek) (if (= c "\n") "\r" "\n"))
        (skip 1))
      (set line (+ line 1))
      (set col 1)))

  (fn fail [l c msg]
    (error (string.format "%s:%d:%d: error: %s" file l c msg) 0))

  (fn bracket-size []
    (local (first last) (string.find source "^%[=*%[" pos))
    (and first (+ 1 (- last first))))

  (fn long-body [size what]
    (local l line)
    (local c col)
    (local close (.. "]" (string.rep "=" (- size 2)) "]"))
    (local finish (string.find source close (+ pos size) true))
    (when (not finish) (fail l c (.. "unfinished long " what)))
    (skip size)
    (while (< pos finish) (advance))
    (skip size))

  (fn quoted []
    (local delimiter (peek))
    (local l line)
    (local c col)
    (skip 1)
    (while (not= (peek) delimiter)
      (if (or (> pos (length source)) (at? "[\r\n]"))
          (fail l c "unfinished string")
          (= (peek) "\\")
          (do
            (skip 1)
            (if (= (peek) "z")
                (do
                  (skip 1)
                  (while (at? "%s") (advance)))
                (at? "%d")
                (let [digits (string.match source "^%d%d?%d?" pos)]
                  (when (> (tonumber digits) 255)
                    (fail line (- col 1) "decimal escape exceeds 255"))
                  (skip (length digits)))
                (<= pos (length source))
                (advance)))
          (advance)))
    (skip 1))

  (fn numeral []
    (local l line)
    (local c col)
    (local hex? (string.find source "^0[xX]" pos))
    (local digit (if hex? "%x" "%d"))
    (when hex? (skip 2))
    (local start pos)
    (while (at? digit) (skip 1))
    (local integral (- pos start))
    (when (= (peek) ".") (skip 1))
    (local fraction pos)
    (while (at? digit) (skip 1))

    (fn malformed [] (fail l c "malformed number"))

    (when (and (= integral 0) (= fraction pos)) (malformed))
    (when (at? (if hex? "[pP]" "[eE]"))
      (skip 1)
      (when (at? "[+-]") (skip 1))
      (when (not (at? "%d")) (malformed))
      (while (at? "%d") (skip 1)))
    (when (at? "[%w_.]") (malformed)))

  ;; File loaders ignore a UTF-8 BOM and an interpreter directive.
  (when (= (string.sub source 1 3) (string.char 239 187 191)) (set pos 4))
  (when (= (string.sub source pos (+ pos 1)) "#!")
    (while (and (<= pos (length source)) (not (at? "[\r\n]")))
      (skip 1)))
  (while (<= pos (length source))
    (local start pos)
    (local l line)
    (local c col)
    (local ch (peek))
    (local pair (string.sub source pos (+ pos 1)))

    (fn emit [kind]
      (table.insert tokens {: kind
                            :text (string.sub source start (- pos 1))
                            : file
                            :line l
                            :col c
                            :end_line line
                            :end_col col}))

    (if (at? "%s") (advance) (= pair "--")
        (do
          (skip 2)
          (local size (bracket-size))
          (if size (long-body size "comment")
              (while (and (<= pos (length source)) (not (at? "[\r\n]")))
                (skip 1)))) (at? "[%a_]")
        (do
          (while (at? "[%w_]") (skip 1))
          (emit (if (. keywords (string.sub source start (- pos 1))) :keyword
                    :name))) (or (at? "%d") (string.match pair "^%.%d"))
        (do
          (numeral)
          (emit :number)) (or (= ch "\"") (= ch "'"))
        (do
          (quoted)
          (emit :string)) (= ch "[")
        (let [size (bracket-size)]
          (if size (do
                     (long-body size "string")
                     (emit :string)) (= pair "[=")
              (fail l c "invalid long string delimiter")
              (do
                (skip 1)
                (emit :symbol))))
        (= (string.sub source pos (+ pos 2)) "...")
        (do
          (skip 3)
          (emit :symbol)) (. pairs-of-symbols pair)
        (do
          (skip 2)
          (emit :symbol))
        (string.find "+-*/%^#&~|<>=(){}];:,." ch 1 true)
        (do
          (skip 1)
          (emit :symbol))
        (fail l c (.. "unexpected character " (string.format "%q" ch)))))
  (table.insert tokens {:kind :eof :text "" : file : line : col})
  tokens)

{: lex}
