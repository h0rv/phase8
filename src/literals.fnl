;; Decode one complete string token from the lexer, never a Lua expression.
(fn decode [token ctx]
  (var source token.text)
  (when (and (not= (source:sub 1 1) "[") (source:find "\\" 1 true))
    ;; Lua 5.1 drops the backslash on unknown escapes. Keep modern escapes
    ;; intact so the host reader still validates their arguments.
    (set source (source:gsub "\\(.)"
                             (fn [c]
                               (if (c:match "^[abfnrtvzux%d\"'\\\r\n]$")
                                   (.. "\\" c)
                                   c)))))
  (local (f err) (load (.. "return " source) "=string literal" :t {}))
  (if f (f) (ctx.fail token err)))

(fn quoted [token ctx]
  (local s token.text)
  (if (or (s:find "[%z\1-\8\14-\31\127-\255]")
          (and (not= (s:sub 1 1) "[") (s:find "\\" 1 true)))
      (let [bytes (decode token ctx)
            escaped (bytes:gsub "[%z\1-\31\127-\255\"\\]"
                                (fn [c]
                                  (string.format "\\%03d" (string.byte c))))]
        (.. "\"" escaped "\""))
      s))

(fn number [token negative? ctx]
  (local s token.text)
  (local v (tonumber s))
  (local max (- 32768 (/ 1 65536)))
  ;; Compare before negating: Lua's minimum integer negates to itself.
  (when (if negative? (or (> v 32768) (< v (- max)))
            (or (> v max) (< v -32768)))
    (ctx.warn token
              "numeric literal overflows PICO-8's 16.16 fixed-point range"))
  (local hex? (s:match "^0[xX]"))
  (if (and hex? (not (s:find "[.pP]"))) s
      (and (not hex?) (not (s:find "[eE]")) (<= v 32768)) s
      ;; z8lua truncates hex fractions after four digits and rejects p/P.
      ;; Convert both float syntaxes from the same host Lua value.
      (let [short (tostring v)]
        (if (and (<= v 32768) (not (short:find "[eE]")) (= (tonumber short) v))
            (or (short:match "^(%d+)%.0$") short)
            (= v math.huge)
            "0"
            (let [scaled (math.floor (* (% v 65536) 65536))]
              (string.format "0x%04x.%04x" (math.floor (/ scaled 65536))
                             (% scaled 65536)))))))

(fn rewrite [token negative? ctx]
  (if (= token.kind :string) (quoted token ctx) (number token negative? ctx)))

{: rewrite : decode}
